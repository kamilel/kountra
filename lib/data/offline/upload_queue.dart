import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:production_tracker/data/offline/local_store.dart';
import 'package:production_tracker/domain/errors.dart';

/// One saved action waiting to be uploaded: the log entries ONE action
/// created (a log, a week fill, an undo), sent later in ONE request, so it
/// is saved completely or not at all - exactly as if it had been online.
class PendingUpload {
  PendingUpload({
    required this.id,
    required this.rows,
    required this.queuedAt,
    required this.units,
    required this.products,
    required this.firstDay,
  });

  factory PendingUpload.fromJson(Map<String, dynamic> json) => PendingUpload(
        id: json['id'] as String,
        rows: [for (final r in json['rows'] as List<dynamic>) Map<String, dynamic>.from(r as Map)],
        queuedAt: DateTime.parse(json['queuedAt'] as String),
        units: json['units'] as int,
        products: json['products'] as String,
        firstDay: DateTime.parse(json['firstDay'] as String),
      );

  final String id;

  /// The entries, exactly as they will be inserted into the `entries` table.
  /// Their IDs were made on the phone, so a repeated upload is recognised.
  final List<Map<String, dynamic>> rows;
  final DateTime queuedAt;

  // A short description, for telling the worker if the server refuses it:
  // "50 units · Napkin · 14 Dec".
  final int units;
  final String products;
  final DateTime firstDay;

  List<String> get entryIds => [for (final r in rows) r['id'] as String];

  Map<String, dynamic> toJson() => {
        'id': id,
        'rows': rows,
        'queuedAt': queuedAt.toIso8601String(),
        'units': units,
        'products': products,
        'firstDay': firstDay.toIso8601String(),
      };
}

/// An upload the server refused because it breaks a rule - e.g. the admin
/// closed the job or the payroll month while the phone was offline. The
/// entries were NOT saved; the worker is told why (Profile > Sync).
class RejectedUpload {
  const RejectedUpload(this.upload, this.violation);

  factory RejectedUpload.fromJson(Map<String, dynamic> json) => RejectedUpload(
        PendingUpload.fromJson(Map<String, dynamic>.from(json['upload'] as Map)),
        RuleViolation.values.firstWhere((v) => v.name == json['violation'], orElse: () => RuleViolation.unknown),
      );

  final PendingUpload upload;
  final RuleViolation violation;

  Map<String, dynamic> toJson() => {'upload': upload.toJson(), 'violation': violation.name};
}

enum _Result { uploaded, tryLater, refused }

/// The offline queue: entries are saved on the phone FIRST, then uploaded
/// in the order they were made, whenever there is a connection.
///
/// - Saved in a file ([LocalStore]) before anything is sent, so closing the
///   app or losing signal never loses work.
/// - One upload at a time, oldest first (an undo must follow the entry it undoes).
/// - No connection (or an unclear server error): stop, keep everything, try later.
/// - The server refuses because of a rule: that action is dropped and kept
///   in [rejected] so the worker can be told. Before dropping, it checks
///   whether the entries are in fact already there (the upload got through
///   last time, only the answer was lost) - then it simply counts as done.
///
/// One queue per signed-in person ([open]); it is a ChangeNotifier, so the
/// sync status in Profile updates by itself.
class UploadQueue extends ChangeNotifier {
  UploadQueue({required this._store, required this.send, required this.alreadyUploaded});

  final LocalStore _store;

  /// Inserts the rows in one request. Throws RuleException on failure
  /// (RuleViolation.noConnection when the server couldn't be reached).
  final Future<void> Function(List<Map<String, dynamic>> rows) send;

  /// Which of these entry IDs the server already has.
  final Future<Set<String>> Function(List<String> entryIds) alreadyUploaded;

  String? _key;
  List<PendingUpload> _pending = [];
  List<RejectedUpload> _rejected = [];
  Future<void>? _uploading;
  Future<void> _saving = Future<void>.value();

  List<PendingUpload> get pending => List.unmodifiable(_pending);
  List<RejectedUpload> get rejected => List.unmodifiable(_rejected);

  /// Number of log entries still on the phone only.
  int get pendingEntries => _pending.fold<int>(0, (n, u) => n + u.rows.length);

  bool get isUploading => _uploading != null;

  bool isPending(String uploadId) => _pending.any((u) => u.id == uploadId);

  RejectedUpload? rejectionOf(String uploadId) {
    for (final r in _rejected) {
      if (r.upload.id == uploadId) return r;
    }
    return null;
  }

  /// Loads the saved queue of [userId] (after signing in).
  Future<void> open(String userId) async {
    final key = 'queue_$userId';
    if (_key == key) return;
    _key = key;
    _pending = [];
    _rejected = [];
    final saved = await _store.read(key);
    if (saved != null && _key == key) {
      try {
        final json = jsonDecode(saved) as Map<String, dynamic>;
        _pending = [for (final u in json['pending'] as List<dynamic>) PendingUpload.fromJson(Map<String, dynamic>.from(u as Map))];
        _rejected = [for (final r in json['rejected'] as List<dynamic>) RejectedUpload.fromJson(Map<String, dynamic>.from(r as Map))];
      } catch (error) {
        debugPrint('Saved upload queue could not be read: $error');
      }
    }
    notifyListeners();
  }

  /// Signing out: forget it in memory. The file stays, so the entries are
  /// uploaded the next time this person signs in on this phone.
  void close() {
    _key = null;
    _pending = [];
    _rejected = [];
    notifyListeners();
  }

  /// Saves an action to the queue (and to the file) before anything is sent.
  Future<void> add(PendingUpload upload) async {
    _pending.add(upload);
    notifyListeners();
    await _save();
  }

  /// The worker has read the "not saved" messages.
  Future<void> dismissRejected() async {
    _rejected = [];
    notifyListeners();
    await _save();
  }

  /// Removes one "not saved" message (the worker was already told on the spot).
  Future<void> dismiss(String uploadId) async {
    _rejected.removeWhere((r) => r.upload.id == uploadId);
    notifyListeners();
    await _save();
  }

  /// Uploads everything waiting, oldest first. Stops at the first connection
  /// problem. Never throws. If an upload is already running, waits for it
  /// (it also picks up actions added meanwhile).
  Future<void> upload() {
    final running = _uploading;
    if (running != null) return running;
    if (_pending.isEmpty || _key == null) return Future<void>.value();
    final run = _uploadAll();
    _uploading = run;
    notifyListeners();
    return run.whenComplete(() {
      _uploading = null;
      notifyListeners();
    });
  }

  Future<void> _uploadAll() async {
    final key = _key;
    while (_pending.isNotEmpty && _key == key) {
      final next = _pending.first;
      final (result, violation) = await _uploadOne(next);
      if (_key != key) return; // signed out meanwhile: the file keeps it
      if (result == _Result.tryLater) return;
      _pending.remove(next);
      if (result == _Result.refused) _rejected.add(RejectedUpload(next, violation!));
      notifyListeners();
      await _save();
    }
  }

  Future<(_Result, RuleViolation?)> _uploadOne(PendingUpload upload) async {
    try {
      await send(upload.rows);
      return (_Result.uploaded, null);
    } on RuleException catch (error) {
      final violation = error.violation;
      // Only a clear "this breaks a rule" drops an action. No connection, or
      // an error we don't understand (e.g. the server is restarting): later.
      if (violation == RuleViolation.noConnection || violation == RuleViolation.unknown) {
        return (_Result.tryLater, null);
      }
      try {
        final there = await alreadyUploaded(upload.entryIds);
        if (there.containsAll(upload.entryIds)) return (_Result.uploaded, null);
      } catch (_) {
        return (_Result.tryLater, null);
      }
      return (_Result.refused, violation);
    } catch (_) {
      return (_Result.tryLater, null); // e.g. a timeout
    }
  }

  /// Saves both lists. Saves run one after another, never overlapping.
  Future<void> _save() {
    final key = _key;
    if (key == null) return _saving;
    final text = jsonEncode({
      'pending': [for (final u in _pending) u.toJson()],
      'rejected': [for (final r in _rejected) r.toJson()],
    });
    return _saving = _saving.then((_) async {
      try {
        await _store.write(key, text);
      } catch (error) {
        debugPrint('Upload queue could not be saved: $error');
      }
    });
  }
}
