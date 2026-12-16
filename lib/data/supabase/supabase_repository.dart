import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, FunctionException, PostgresChangeEvent, PostgrestException, RealtimeChannel, SupabaseClient;

import 'package:production_tracker/config/supabase_config.dart';
import 'package:production_tracker/data/engine/calculation_engine.dart';
import 'package:production_tracker/data/engine/engine_data.dart';
import 'package:production_tracker/data/offline/local_store.dart';
import 'package:production_tracker/data/offline/upload_queue.dart';
import 'package:production_tracker/data/repository.dart';
import 'package:production_tracker/domain/calculations.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/ids.dart';
import 'package:production_tracker/domain/periods.dart';
import 'package:production_tracker/models/job.dart';
import 'package:production_tracker/models/log_entry.dart';
import 'package:production_tracker/models/person.dart';
import 'package:production_tracker/models/product.dart';
import 'package:production_tracker/models/summaries.dart';

/// The real repository: data lives in Supabase (Postgres).
///
/// How it works:
/// 1. After sign-in it downloads everything the user is ALLOWED to see
///    (row-level security decides: a worker gets only their own entries,
///    plus colleagues' totals per job from team_production()). That is the
///    "snapshot".
/// 2. READS: the snapshot is handed to the same [CalculationEngine] the demo
///    version uses, so every screen gets exactly the same answers, from the
///    same tested Dart code.
/// 3. WRITES: the engine checks the rules on the phone first (quick, clear
///    errors, nothing sent if a rule is broken). Then the change is sent to
///    Supabase, where the triggers check the same rules again - the server
///    has the last word (and sets the pay rate and the time).
/// 4. FRESH DATA, one rule: whenever data changes - your own save, or
///    Supabase Realtime saying someone else changed something (e.g. a worker
///    logged units while the admin looks at the dashboard) - or you pull to
///    refresh, a new snapshot is downloaded and every screen redraws.
///
/// OFFLINE - logging works without a connection:
/// 5. Logging, filling a week and undo go through the [uploads] queue: the
///    new entries are saved in a file on the phone FIRST, shown at once as
///    "not synced yet", then uploaded - right away when online, otherwise
///    later (before every download, and every 30 seconds while any wait).
/// 6. A worker's last snapshot is also saved on the phone, so the app opens
///    and shows their jobs and earnings without a connection.
/// Admin actions (jobs, products, people, corrections) still need a
/// connection: they change things for everyone.
///
/// A possible next step: move the calculations into SQL views, so the phone
/// downloads only the answers - useful once the log has many thousands of rows.
class SupabaseRepository extends ChangeNotifier implements Repository {
  SupabaseRepository(this._db, {LocalStore? store}) : _store = store ?? MemoryStore();

  final SupabaseClient _db;
  final LocalStore _store;

  /// Entries saved on the phone, waiting to be uploaded (Profile shows it).
  late final UploadQueue uploads = UploadQueue(store: _store, send: _sendEntries, alreadyUploaded: _uploadedIds);

  CalculationEngine? _engine; // the phone's copy of the data, with the calculations
  Future<void>? _downloading; // the download in progress (only ever one)
  bool _changedAgain = false; // changed again during that download: download once more
  RealtimeChannel? _live;
  Timer? _liveDebounce;
  Timer? _retry; // tries the upload queue again while anything waits
  Future<void> _snapshotSaving = Future<void>.value();

  String? get _userId => _db.auth.currentUser?.id;

  // =====================================================================
  // Sign in / out
  // =====================================================================

  /// Usernames are turned into hidden login emails; the PIN is the password.
  static String loginEmail(String username) =>
      '${username.trim().toLowerCase()}@${SupabaseConfig.loginEmailDomain}';

  @override
  Future<Person?> signIn(String username, String pin) async {
    try {
      await _db.auth.signInWithPassword(email: loginEmail(username), password: pin.trim());
    } on AuthException {
      return null; // wrong username or PIN, or a deactivated (banned) login
    } catch (error) {
      throw _translate(error);
    }
    return _afterSignIn();
  }

  /// Still signed in from last time. Without a connection, the person and
  /// their data come from the copy saved on the phone.
  @override
  Future<Person?> restoreSession() async {
    if (_db.auth.currentSession == null) return null;
    try {
      return await _afterSignIn(offlineOk: true);
    } catch (_) {
      return null; // no connection and nothing saved: show the login screen
    }
  }

  /// Loads the signed-in person's profile; only active people may continue.
  Future<Person?> _afterSignIn({bool offlineOk = false}) async {
    final id = _userId;
    if (id == null) return null;
    _forget();
    await uploads.open(id);
    final saved = await _loadSnapshot(id);

    Person? person;
    try {
      final row = await _guard(() => _db.from('profiles').select().eq('id', id).maybeSingle())
          .timeout(const Duration(seconds: 6));
      person = row == null ? null : _person(row);
    } catch (error) {
      final savedMe = saved == null ? null : _rows(saved['profiles']).where((p) => p['id'] == id).map(_person).firstOrNull;
      if (!offlineOk || savedMe == null) throw _translate(error);
      person = savedMe; // no connection: carry on with the saved copy
    }
    if (person == null || !person.active) {
      uploads.close();
      await _db.auth.signOut();
      return null;
    }

    if (saved != null) _engine = _build(saved); // screens open at once; the download replaces it
    _listen();
    _retry ??= Timer.periodic(const Duration(seconds: 30), (_) {
      if (uploads.pending.isNotEmpty) _reload().ignore();
    });
    _reload().ignore(); // start downloading now; screens wait for it if there's no saved copy
    return person;
  }

  @override
  Future<void> signOut() async {
    final id = _userId;
    _forget();
    _retry?.cancel();
    _retry = null;
    // Entries not uploaded yet stay in their file: they're sent the next
    // time this person signs in on this phone.
    uploads.close();
    final live = _live;
    _live = null;
    try {
      if (live != null) await _db.removeChannel(live);
      await _db.auth.signOut();
    } catch (_) {
      // Offline: the login is still forgotten on the phone.
    }
    // The saved copy of their data is removed (someone else may use the
    // phone) - after any save still in progress, so it can't come back.
    if (id != null) {
      _snapshotSaving = _snapshotSaving.then((_) async {
        try {
          await _store.delete('snapshot_$id');
        } catch (_) {
          // Not deleted: it is only ever read again by this same person.
        }
      });
      await _snapshotSaving;
    }
  }

  /// Drops the copy (signing in or out). A download still running for the
  /// previous person is thrown away when it ends (see [_downloadUntilCurrent]).
  void _forget() {
    _engine = null;
    _changedAgain = false;
  }

  // =====================================================================
  // Live updates
  // =====================================================================

  void _listen() {
    if (_live != null) return;
    _live = _db
        .channel('production-tracker')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          callback: (_) {
            // One save can change many rows (a fill = up to 5 days x products):
            // wait for the burst to end, then reload once.
            _liveDebounce?.cancel();
            _liveDebounce = Timer(const Duration(milliseconds: 400), () => _reload().ignore());
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    _liveDebounce?.cancel();
    _retry?.cancel();
    final live = _live;
    if (live != null) _db.removeChannel(live);
    uploads.dispose();
    super.dispose();
  }

  // =====================================================================
  // The snapshot
  // =====================================================================

  // How the copy stays fresh - ONE rule:
  //   whenever data changes (your own save, or Realtime says someone else
  //   changed something) or you pull to refresh, download a new copy,
  //   one download at a time, then tell every screen to redraw.
  //   (First, anything waiting in the upload queue is sent.)
  // Screens themselves only ever read the copy.

  /// The phone's copy; downloads it first if there is none yet.
  Future<CalculationEngine> _snapshot() async {
    final copy = _engine;
    if (copy != null) return copy;
    await _reload();
    final fresh = _engine;
    if (fresh == null) throw const RuleException(RuleViolation.notYourEntry); // signed out meanwhile
    return fresh;
  }

  /// Pull-to-refresh. Without a connection, the copy on the phone stays.
  @override
  Future<void> refresh() async {
    try {
      await _reload();
    } catch (_) {
      if (_engine == null) rethrow;
      notifyListeners();
    }
  }

  /// Downloads a new copy, then tells every screen to redraw.
  /// If a download is already running, it doesn't start a second one at the
  /// same time: it asks the running one to go round once more, so the newest
  /// change is never missed and an older download can't overwrite a newer one.
  Future<void> _reload() {
    final running = _downloading;
    if (running != null) {
      _changedAgain = true;
      return running;
    }
    final download = _downloadUntilCurrent();
    _downloading = download;
    return download;
  }

  Future<void> _downloadUntilCurrent() async {
    final user = _userId;
    try {
      do {
        _changedAgain = false;
        await uploads.upload(); // send what's waiting first, so the new copy includes it
        final raw = await _download();
        if (_userId != user || user == null) return; // signed out meanwhile: this data isn't theirs to see
        _engine = _build(raw);
        if (!_isAdminIn(raw, user)) _saveSnapshot(user, raw);
      } while (_changedAgain);
    } finally {
      _downloading = null;
    }
    notifyListeners();
  }

  /// Everything the user may see, as plain rows (JSON), so the same rows can
  /// be saved on the phone and turned into an engine again later.
  Future<Map<String, dynamic>> _download() async {
    final me = _userId;
    if (me == null) throw const RuleException(RuleViolation.notYourEntry);

    final tables = await _guard(() => Future.wait([
          _all('profiles', orderBy: 'id'),
          _all('products', orderBy: 'id'),
          _all('rate_changes', orderBy: 'product_id'),
          _all('jobs', orderBy: 'id'),
          _all('job_items', orderBy: 'job_id'),
          _all('job_workers', orderBy: 'job_id'),
          _all('entries', orderBy: 'id'),
          _all('settings', orderBy: 'id'),
        ]));
    final raw = <String, dynamic>{
      'profiles': tables[0],
      'products': tables[1],
      'rate_changes': tables[2],
      'jobs': tables[3],
      'job_items': tables[4],
      'job_workers': tables[5],
      'entries': tables[6],
      'settings': tables[7],
    };
    if (!_isAdminIn(raw, me)) {
      // A worker can't read other people's entries or profiles. Two small
      // functions give what the screens still need (05_app_functions.sql).
      raw['team'] = await _guard(() => _db.rpc('team_production'));
      raw['authors'] = await _guard(() => _db.rpc('entry_author_names'));
    }
    return raw;
  }

  static bool _isAdminIn(Map<String, dynamic> raw, String me) =>
      _rows(raw['profiles']).any((p) => p['id'] == me && p['role'] == 'admin');

  /// A list of rows from a download or from the saved JSON.
  static List<Map<String, dynamic>> _rows(Object? list) =>
      [for (final r in (list as List<dynamic>?) ?? const <dynamic>[]) Map<String, dynamic>.from(r as Map)];

  /// Rows -> the engine. Entries still waiting in the upload queue are added
  /// (marked "not synced yet"): the server doesn't have them yet.
  CalculationEngine _build(Map<String, dynamic> raw) {
    final people = _rows(raw['profiles']).map(_person).toList();
    final entries = _rows(raw['entries']).map(_entry).toList();
    final known = {for (final e in entries) e.id};
    for (final upload in uploads.pending) {
      for (final row in upload.rows) {
        if (!known.contains(row['id'])) entries.add(_entry(row, synced: false));
      }
    }

    final teamUnits = <String, Map<String, int>>{};
    for (final row in _rows(raw['team'])) {
      // Colleagues' work, as one total per job and product (no names, no
      // pay): used only for the job's progress (EngineData.teamUnits).
      teamUnits.putIfAbsent(row['job_id'] as String, () => {})[row['product_id'] as String] =
          (row['units'] as num).toInt();
    }
    for (final row in _rows(raw['authors'])) {
      if (people.any((p) => p.id == row['id'])) continue;
      // Only admins may log for someone else (02_rules.sql), so these are admins.
      people.add(Person(
        id: row['id'] as String,
        fullName: row['full_name'] as String,
        username: '',
        role: Role.admin,
        phone: '',
      ));
    }

    final products = _rows(raw['products'])
        .map((r) => Product(
              id: r['id'] as String,
              name: r['name'] as String,
              rateCents: r['rate_cents'] as int,
              archived: r['archived'] as bool,
            ))
        .toList();
    final productNames = {for (final p in products) p.id: p.name};

    final rateHistory = <String, List<RateChange>>{};
    for (final r in _rows(raw['rate_changes'])) {
      rateHistory
          .putIfAbsent(r['product_id'] as String, () => [])
          .add(RateChange(rateCents: r['rate_cents'] as int, from: _date(r['valid_from'])!));
    }
    for (final history in rateHistory.values) {
      history.sort((a, b) => a.from.compareTo(b.from)); // oldest first
    }

    final itemsByJob = <String, List<JobItem>>{};
    for (final r in _rows(raw['job_items'])) {
      itemsByJob
          .putIfAbsent(r['job_id'] as String, () => [])
          .add(JobItem(productId: r['product_id'] as String, target: r['target'] as int));
    }
    final workersByJob = <String, List<String>>{};
    for (final r in _rows(raw['job_workers'])) {
      workersByJob.putIfAbsent(r['job_id'] as String, () => []).add(r['worker_id'] as String);
    }
    final jobs = [
      for (final r in _rows(raw['jobs']))
        Job(
          id: r['id'] as String,
          name: r['name'] as String,
          startDate: _date(r['start_date'])!,
          deadline: _date(r['deadline'])!,
          status: r['status'] == 'closed' ? JobStatus.closed : JobStatus.open,
          closedAt: _date(r['closed_at']),
          // Same order every time (the database has no order of its own).
          items: (itemsByJob[r['id']] ?? <JobItem>[])
            ..sort((a, b) => (productNames[a.productId] ?? '').compareTo(productNames[b.productId] ?? '')),
          workerIds: workersByJob[r['id']] ?? <String>[],
        ),
    ];

    final settings = _rows(raw['settings']);
    return CalculationEngine(EngineData(
      people: people,
      products: products,
      rateHistory: rateHistory,
      jobs: jobs,
      entries: entries,
      teamUnits: teamUnits,
      payrollClosedThrough: settings.isEmpty ? null : _date(settings.first['payroll_closed_through']),
    ));
  }

  /// Supabase returns at most 1000 rows per request: fetch page by page.
  Future<List<Map<String, dynamic>>> _all(String table, {required String orderBy}) async {
    const page = 1000;
    final rows = <Map<String, dynamic>>[];
    for (var from = 0;; from += page) {
      final chunk = await _db.from(table).select().order(orderBy, ascending: true).range(from, from + page - 1);
      rows.addAll(chunk);
      if (chunk.length < page) return rows;
    }
  }

  // ---------------- the copy saved on the phone (workers) ----------------

  void _saveSnapshot(String user, Map<String, dynamic> raw) {
    final text = jsonEncode(raw);
    // One save at a time; a failed save only means a slower start offline.
    _snapshotSaving = _snapshotSaving.then((_) async {
      try {
        await _store.write('snapshot_$user', text);
      } catch (error) {
        debugPrint('Could not save the offline copy: $error');
      }
    });
  }

  Future<Map<String, dynamic>?> _loadSnapshot(String user) async {
    final text = await _store.read('snapshot_$user');
    if (text == null) return null;
    try {
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      return null; // damaged: ignore it, the download replaces it
    }
  }

  // ---------------- rows -> app objects ----------------

  static Person _person(Map<String, dynamic> r) => Person(
        id: r['id'] as String,
        fullName: r['full_name'] as String,
        username: r['username'] as String,
        role: r['role'] == 'admin' ? Role.admin : Role.worker,
        phone: (r['phone'] as String?) ?? '',
        active: r['active'] as bool,
      );

  static LogEntry _entry(Map<String, dynamic> r, {bool synced = true}) => LogEntry(
        id: r['id'] as String,
        jobId: r['job_id'] as String,
        productId: r['product_id'] as String,
        workerId: r['worker_id'] as String,
        quantity: r['quantity'] as int,
        rateCents: r['rate_cents'] as int,
        loggedAt: DateTime.parse(r['logged_at'] as String).toUtc(),
        workDate: _date(r['work_date']),
        createdBy: r['created_by'] as String?,
        reversesId: r['reverses_id'] as String?,
        editedFromId: r['edited_from_id'] as String?,
        batchId: r['batch_id'] as String?,
        synced: synced,
      );

  /// '2026-11-24' -> a local calendar date (midnight), like the rest of the app.
  static DateTime? _date(Object? value) {
    if (value == null) return null;
    final parts = (value as String).split('-').map(int.parse).toList();
    return DateTime(parts[0], parts[1], parts[2]);
  }

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Map<String, dynamic> _entryRow(LogEntry e) => {
        'id': e.id,
        'job_id': e.jobId,
        'product_id': e.productId,
        'worker_id': e.workerId,
        'quantity': e.quantity,
        'rate_cents': e.rateCents, // ignored: the server sets the rate
        'work_date': _day(e.workDate),
        'logged_at': e.loggedAt.toUtc().toIso8601String(), // ignored: the server sets the time
        'created_by': e.createdBy, // ignored: the server knows who is signed in
        'reverses_id': e.reversesId,
        'edited_from_id': e.editedFromId,
        'batch_id': e.batchId,
      };

  // =====================================================================
  // Errors
  // =====================================================================

  /// Runs a server call and turns its failures into the app's rule errors.
  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } catch (error) {
      throw _translate(error);
    }
  }

  /// The database and the Edge Function report broken rules by their
  /// RuleViolation name (e.g. 'payrollClosed'), so the app shows its own
  /// translated message. Anything else becomes a general error.
  static RuleException _translate(Object error) {
    if (error is RuleException) return error;
    String? name;
    if (error is PostgrestException) {
      name = error.message;
      // Row security said no (e.g. a worker trying to change a product).
      if (error.code == '42501') name = RuleViolation.notYourEntry.name;
      // A unique name is already used (products, jobs).
      if (error.code == '23505') name = RuleViolation.nameTaken.name;
    } else if (error is FunctionException) {
      final details = error.details;
      name = details is Map ? details['error'] as String? : null;
    } else if (error is AuthException) {
      name = RuleViolation.notYourEntry.name;
    } else {
      // Not an answer from Supabase at all: the request never got through.
      debugPrint('Supabase request failed: $error');
      return const RuleException(RuleViolation.noConnection);
    }
    for (final v in RuleViolation.values) {
      if (v.name == name) return RuleException(v);
    }
    debugPrint('Supabase error not mapped to a rule: $error');
    return const RuleException(RuleViolation.unknown);
  }

  // =====================================================================
  // Writes: check on the phone -> send -> reload
  // =====================================================================

  /// [local] runs the change on the engine first: it checks every rule and
  /// creates the new log entries exactly as the demo would (IDs made on the
  /// phone). [remote] then sends them; [added] = the entries [local] created.
  /// Whatever happens, a new copy is downloaded afterwards, so the phone
  /// never keeps a change the server refused. (Needs a connection.)
  Future<T> _write<T>(
    Future<T> Function(CalculationEngine engine) local,
    Future<T> Function(T result, List<LogEntry> added) remote,
  ) async {
    final engine = await _snapshot();
    final before = engine.data.entries.length;
    final result = await local(engine); // a broken rule stops here, nothing is sent
    final added = engine.data.entries.sublist(before);
    try {
      return await _guard(() => remote(result, added));
    } catch (_) {
      _engine = null; // not saved: forget the change made on the phone's copy
      rethrow;
    } finally {
      // Data changed (or a save failed): the one rule - download a new copy.
      try {
        await _reload();
      } catch (_) {
        notifyListeners(); // offline: screens reload and show the error + Retry
      }
    }
  }

  /// Writes that only ADD log entries (log, fill, undo) - these work offline:
  /// 1. [local] checks the rules on the phone and creates the entries;
  /// 2. they are saved in the upload queue (a file) and shown at once,
  ///    marked "not synced yet";
  /// 3. then sent. Online this takes a moment, and if the server refuses
  ///    (a rule changed meanwhile), the action fails with that rule, as
  ///    before. Offline the entries simply wait in the queue.
  Future<T> _writeEntries<T>(Future<T> Function(CalculationEngine engine) local) async {
    final engine = await _snapshot();
    final before = engine.data.entries.length;
    final result = await local(engine); // a broken rule stops here, nothing is saved
    final added = engine.data.entries.sublist(before);
    if (added.isEmpty) return result;

    for (var i = 0; i < added.length; i++) {
      engine.data.entries[before + i] = _pendingCopy(added[i]);
    }
    final upload = _uploadFor(engine, added);
    await uploads.add(upload);
    notifyListeners(); // the screens show the new entries right away

    // Try to send it now. Bad signal: stop waiting after a few seconds (the
    // upload carries on in the background, or later).
    await uploads.upload().timeout(const Duration(seconds: 8), onTimeout: () {});
    final refused = uploads.rejectionOf(upload.id);
    if (refused != null) {
      await uploads.dismiss(upload.id); // the worker is told right here instead
      _engine = null;
      try {
        await _reload();
      } catch (_) {
        notifyListeners();
      }
      throw RuleException(refused.violation);
    }
    _reload().ignore(); // a fresh copy (server rate, colleagues' work); offline it just fails
    return result;
  }

  static LogEntry _pendingCopy(LogEntry e) => LogEntry(
        id: e.id,
        jobId: e.jobId,
        productId: e.productId,
        workerId: e.workerId,
        quantity: e.quantity,
        rateCents: e.rateCents,
        loggedAt: e.loggedAt,
        workDate: e.workDate,
        createdBy: e.createdBy,
        reversesId: e.reversesId,
        editedFromId: e.editedFromId,
        batchId: e.batchId,
        synced: false,
      );

  PendingUpload _uploadFor(CalculationEngine engine, List<LogEntry> added) {
    final names = {for (final p in engine.data.products) p.id: p.name};
    final days = added.map((e) => e.workDate).toList()..sort();
    return PendingUpload(
      id: newId(),
      rows: [for (final e in added) _entryRow(e)],
      queuedAt: DateTime.now(),
      units: sumUnits(added),
      products: {for (final e in added) names[e.productId] ?? ''}.where((n) => n.isNotEmpty).join(', '),
      firstDay: days.first,
    );
  }

  /// The upload queue's way to send: ONE request = one database statement,
  /// so an action's entries are saved completely or not at all.
  Future<void> _sendEntries(List<Map<String, dynamic>> rows) =>
      _guard(() => _db.from('entries').insert(rows)).timeout(const Duration(seconds: 15));

  /// The upload queue's check after a refusal: did an earlier upload get
  /// through after all (only the answer was lost)?
  Future<Set<String>> _uploadedIds(List<String> ids) async {
    final rows = await _guard(() => _db.from('entries').select('id').inFilter('id', ids))
        .timeout(const Duration(seconds: 15));
    return {for (final r in rows) r['id'] as String};
  }

  /// Sends new log entries in ONE request = one database statement, so a
  /// correction is saved completely or not at all.
  Future<void> _insertEntries(List<LogEntry> added) async {
    if (added.isEmpty) return;
    await _db.from('entries').insert(added.map(_entryRow).toList());
  }

  Future<R> _read<R>(Future<R> Function(CalculationEngine engine) answer) async => answer(await _snapshot());

  // ---------------- worker ----------------

  @override
  Future<WorkerHomeData> workerHome(String workerId) => _read((e) => e.workerHome(workerId));

  @override
  Future<JobsData> workerJobs(String workerId) => _read((e) => e.workerJobs(workerId));

  @override
  Future<WorkerJobDetail?> workerJobDetail({required String jobId, required String workerId, int entryLimit = 20}) =>
      _read((e) => e.workerJobDetail(jobId: jobId, workerId: workerId, entryLimit: entryLimit));

  @override
  Future<LogEntry> logUnits({
    required String jobId,
    required String productId,
    required String workerId,
    required int quantity,
    DateTime? workDate,
    String? createdBy,
  }) =>
      _writeEntries((e) => e.logUnits(
            jobId: jobId,
            productId: productId,
            workerId: workerId,
            quantity: quantity,
            workDate: workDate,
            createdBy: createdBy ?? _userId,
          ));

  @override
  Future<WeekFillData> weekFillPlan({
    required String jobId,
    required String workerId,
    required String actingUserId,
    required DateTime sourceWeek,
    required DateTime targetWeek,
  }) =>
      _read((e) => e.weekFillPlan(
            jobId: jobId,
            workerId: workerId,
            actingUserId: actingUserId,
            sourceWeek: sourceWeek,
            targetWeek: targetWeek,
          ));

  @override
  Future<String> fillFromWeek({
    required String jobId,
    required String workerId,
    required String actingUserId,
    required DateTime sourceWeek,
    required List<DateTime> targetDays,
  }) =>
      _writeEntries((e) => e.fillFromWeek(
            jobId: jobId,
            workerId: workerId,
            actingUserId: actingUserId,
            sourceWeek: sourceWeek,
            targetDays: targetDays,
          ));

  @override
  Future<void> undoBatch({required String batchId, required String actingUserId}) =>
      _writeEntries((e) => e.undoBatch(batchId: batchId, actingUserId: actingUserId));

  @override
  Future<void> undoEntry({required String entryId, required String workerId}) =>
      _writeEntries((e) => e.undoEntry(entryId: entryId, workerId: workerId));

  @override
  Future<EarningsData> workerEarnings({required String workerId, required DateRange period, String? jobId}) =>
      _read((e) => e.workerEarnings(workerId: workerId, period: period, jobId: jobId));

  // ---------------- admin: dashboard and jobs ----------------

  @override
  Future<AdminDashboardData> adminDashboard({required DateRange period, String? jobId}) =>
      _read((e) => e.adminDashboard(period: period, jobId: jobId));

  @override
  Future<JobsData> adminJobs() => _read((e) => e.adminJobs());

  @override
  Future<AdminJobDetail?> adminJobDetail({required String jobId, int entryLimit = 20}) =>
      _read((e) => e.adminJobDetail(jobId: jobId, entryLimit: entryLimit));

  @override
  Future<JobFormData> jobFormData({String? jobId}) => _read((e) => e.jobFormData(jobId: jobId));

  /// Job, products and workers are saved by ONE database function (save_job),
  /// so a half-saved job can't happen.
  Future<String> _saveJob(String? jobId, JobDraft draft) async {
    final id = await _db.rpc('save_job', params: {
      'p_id': jobId,
      'p_name': draft.name.trim(),
      'p_start': _day(draft.startDate),
      'p_deadline': _day(draft.deadline),
      'p_items': [
        for (final item in draft.items) {'product_id': item.productId, 'target': item.target},
      ],
      'p_workers': draft.workerIds,
    });
    return id as String;
  }

  @override
  Future<String> createJob(JobDraft draft) => _write(
        (e) => e.createJob(draft),
        (_, added) => _saveJob(null, draft), // the server's ID, not the phone's
      );

  @override
  Future<void> updateJob(String jobId, JobDraft draft) => _write(
        (e) => e.updateJob(jobId, draft),
        (_, added) => _saveJob(jobId, draft),
      );

  @override
  Future<void> setJobOpen(String jobId, {required bool open}) => _write(
        (e) => e.setJobOpen(jobId, open: open),
        (_, added) => _db.from('jobs').update({'status': open ? 'open' : 'closed'}).eq('id', jobId),
      );

  @override
  Future<void> correctEntry({required String entryId, required int newQuantity}) => _write(
        (e) => e.correctEntry(entryId: entryId, newQuantity: newQuantity),
        (_, added) => _insertEntries(added), // reversal + corrected entry, together
      );

  // ---------------- admin: payroll ----------------

  @override
  Future<DateTime?> payrollClosedThrough() => _read((e) => e.payrollClosedThrough());

  @override
  Future<void> closeNextPayrollMonth() => _write(
        (e) => e.closeNextPayrollMonth(),
        (_, added) => _db.rpc('close_next_payroll_month'),
      );

  // ---------------- admin: products ----------------

  @override
  Future<List<ProductRow>> adminProducts() => _read((e) => e.adminProducts());

  @override
  Future<ProductDetail?> productDetail(String productId) => _read((e) => e.productDetail(productId));

  @override
  Future<String> createProduct({required String name, required int rateCents}) => _write(
        (e) => e.createProduct(name: name, rateCents: rateCents),
        (id, _) async {
          // The rate history row is added by a trigger (02_rules.sql).
          await _db.from('products').insert({'id': id, 'name': name.trim(), 'rate_cents': rateCents});
          return id;
        },
      );

  @override
  Future<void> updateProduct(String productId, {required String name, required int rateCents}) => _write(
        (e) => e.updateProduct(productId, name: name, rateCents: rateCents),
        (_, added) => _db.from('products').update({'name': name.trim(), 'rate_cents': rateCents}).eq('id', productId),
      );

  @override
  Future<void> setProductArchived(String productId, {required bool archived}) => _write(
        (e) => e.setProductArchived(productId, archived: archived),
        (_, added) => _db.from('products').update({'archived': archived}).eq('id', productId),
      );

  // ---------------- admin: people ----------------

  @override
  Future<List<WorkerRow>> adminWorkers() => _read((e) => e.adminWorkers());

  @override
  Future<WorkerAdminDetail?> workerAdminDetail(String personId) => _read((e) => e.workerAdminDetail(personId));

  /// Logins (username, PIN, active) can only be changed with the server's
  /// secret key, so they go through the admin-users Edge Function.
  Future<Map<String, dynamic>> _adminUsers(Map<String, dynamic> body) async {
    final response = await _db.functions.invoke('admin-users', body: body);
    final data = response.data;
    return data is Map<String, dynamic> ? data : const {};
  }

  @override
  Future<String> createPerson(PersonDraft draft) => _write(
        (e) => e.createPerson(draft),
        (_, added) async {
          final answer = await _adminUsers({
            'action': 'create',
            'username': draft.username.trim().toLowerCase(),
            'fullName': draft.fullName.trim(),
            'pin': draft.pin?.trim() ?? '',
            'role': draft.role.name,
            'phone': draft.phone.trim(),
          });
          return answer['id'] as String; // the login's ID, made by the server
        },
      );

  @override
  Future<void> updatePerson(String personId, PersonDraft draft, {required String actingAdminId}) async {
    final old = (await _snapshot()).data.people.where((p) => p.id == personId).firstOrNull;
    final username = draft.username.trim().toLowerCase();
    final pin = draft.pin?.trim() ?? '';
    await _write(
      (e) => e.updatePerson(personId, draft, actingAdminId: actingAdminId),
      (_, added) async {
        if (old != null && old.username != username) {
          await _adminUsers({'action': 'set_username', 'userId': personId, 'username': username});
        }
        if (pin.isNotEmpty) {
          await _adminUsers({'action': 'set_pin', 'userId': personId, 'pin': pin});
        }
        await _db.from('profiles').update({
          'full_name': draft.fullName.trim(),
          'phone': draft.phone.trim(),
          'role': draft.role.name,
        }).eq('id', personId);
      },
    );
  }

  @override
  Future<void> setPersonActive(String personId, {required bool active, required String actingAdminId}) => _write(
        (e) => e.setPersonActive(personId, active: active, actingAdminId: actingAdminId),
        (_, added) => _adminUsers({'action': 'set_active', 'userId': personId, 'active': active}),
      );
}
