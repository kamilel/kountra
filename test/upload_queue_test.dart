import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/data/offline/local_store.dart';
import 'package:production_tracker/data/offline/upload_queue.dart';
import 'package:production_tracker/domain/errors.dart';

/// A pretend server: remembers inserted entry IDs, and can be "offline" or
/// refuse with a rule.
class FakeServer {
  final saved = <String>[];
  final calls = <List<String>>[];
  bool offline = false;
  final refuse = <String, RuleViolation>{}; // first entry id -> the rule it breaks
  bool unclearError = false;
  bool answerLost = false; // saves, but the phone never hears back

  Future<void> send(List<Map<String, dynamic>> rows) async {
    final ids = [for (final r in rows) r['id'] as String];
    calls.add(ids);
    if (offline) throw const RuleException(RuleViolation.noConnection);
    if (unclearError) throw const RuleException(RuleViolation.unknown);
    final rule = refuse[ids.first];
    if (rule != null) throw RuleException(rule);
    if (saved.contains(ids.first)) throw const RuleException(RuleViolation.alreadyCorrected); // like the trigger
    saved.addAll(ids);
    if (answerLost) throw TimeoutException('no answer');
  }

  Future<Set<String>> already(List<String> ids) async {
    if (offline) throw const RuleException(RuleViolation.noConnection);
    return ids.where(saved.contains).toSet();
  }
}

PendingUpload upload(String id, {int entries = 1}) => PendingUpload(
      id: id,
      rows: [
        for (var i = 0; i < entries; i++) {'id': '$id-e$i', 'quantity': 10},
      ],
      queuedAt: DateTime(2026, 12, 15, 9),
      units: 10 * entries,
      products: 'Napkin',
      firstDay: DateTime(2026, 12, 15),
    );

void main() {
  late MemoryStore store;
  late FakeServer server;
  late UploadQueue queue;

  UploadQueue newQueue() => UploadQueue(store: store, send: server.send, alreadyUploaded: server.already);

  setUp(() async {
    store = MemoryStore();
    server = FakeServer();
    queue = newQueue();
    await queue.open('u-jonas');
  });

  test('saved on the phone first; offline it waits, nothing is lost', () async {
    server.offline = true;
    await queue.add(upload('a', entries: 2));
    expect(store.files['queue_u-jonas'], contains('a-e0')); // in the file before any sending
    await queue.upload();
    expect(queue.pendingEntries, 2);
    expect(server.saved, isEmpty);

    // The app is closed and opened again: the queue is still there.
    final reopened = newQueue();
    await reopened.open('u-jonas');
    expect(reopened.pending.single.id, 'a');

    server.offline = false;
    await reopened.upload();
    expect(reopened.pending, isEmpty);
    expect(server.saved, ['a-e0', 'a-e1']);
  });

  test('uploads oldest first, one action = one request', () async {
    server.offline = true;
    await queue.add(upload('log'));
    await queue.add(upload('fill', entries: 3));
    await queue.add(upload('undo'));
    await queue.upload();
    server.calls.clear();

    server.offline = false;
    await queue.upload();
    expect(server.calls, [
      ['log-e0'],
      ['fill-e0', 'fill-e1', 'fill-e2'],
      ['undo-e0'],
    ]);
    expect(queue.pending, isEmpty);
  });

  test('a rule refusal drops that action and keeps it to tell the worker; the rest continue', () async {
    server.offline = true;
    await queue.add(upload('closed-month'));
    await queue.add(upload('fine'));
    server.offline = false;
    server.refuse['closed-month-e0'] = RuleViolation.payrollClosed;
    await queue.upload();

    expect(queue.pending, isEmpty);
    expect(server.saved, ['fine-e0']);
    expect(queue.rejected.map((r) => (r.upload.id, r.violation)), [('closed-month', RuleViolation.payrollClosed)]);
    expect(queue.rejectionOf('closed-month'), isNotNull);
    expect(queue.rejectionOf('fine'), isNull);

    await queue.dismissRejected();
    expect(queue.rejected, isEmpty);
  });

  test('an unclear server error never drops anything', () async {
    server.unclearError = true;
    await queue.add(upload('a'));
    await queue.upload();
    expect(queue.pending.single.id, 'a');
    expect(queue.rejected, isEmpty);
  });

  test('the upload got through but the answer was lost: sent again, recognised, not duplicated', () async {
    server.answerLost = true;
    await queue.add(upload('a'));
    await queue.upload(); // saved on the server, but the phone thinks it failed
    expect(queue.pending.single.id, 'a');

    server.answerLost = false;
    await queue.upload(); // the server refuses the repeat; the check finds it there
    expect(queue.pending, isEmpty);
    expect(queue.rejected, isEmpty);
    expect(server.saved, ['a-e0']); // once
  });

  test('each person has their own queue', () async {
    server.offline = true;
    await queue.add(upload('jonas-work'));
    queue.close();
    await queue.open('u-rasa');
    expect(queue.pending, isEmpty);
    queue.close();
    await queue.open('u-jonas');
    expect(queue.pending.single.id, 'jonas-work');
  });

  test('one upload at a time; actions added meanwhile are picked up', () async {
    await queue.add(upload('a'));
    final first = queue.upload();
    await queue.add(upload('b'));
    final second = queue.upload(); // joins the running upload
    await Future.wait([first, second]);
    expect(server.calls, [
      ['a-e0'],
      ['b-e0'],
    ]);
    expect(queue.pending, isEmpty);
  });
}
