import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/domain/entry_rules.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/periods.dart';
import 'package:production_tracker/models/log_entry.dart';

LogEntry e(String id, int qty, DateTime when, {String worker = 'w1', String? reverses, String? editedFrom}) =>
    LogEntry(
      id: id,
      jobId: 'j1',
      productId: 'p1',
      workerId: worker,
      quantity: qty,
      rateCents: 10,
      loggedAt: when.toUtc(),
      synced: true,
      reversesId: reverses,
      editedFromId: editedFrom,
    );

void main() {
  group('quantity rules', () {
    test('valid and invalid quantities', () {
      expect(validateQuantity(1), isNull);
      expect(validateQuantity(maxUnitsPerEntry), isNull);
      expect(validateQuantity(null), RuleViolation.invalidQuantity);
      expect(validateQuantity(0), RuleViolation.invalidQuantity);
      expect(validateQuantity(-3), RuleViolation.invalidQuantity);
      expect(validateQuantity(maxUnitsPerEntry + 1), RuleViolation.quantityTooLarge);
    });
  });

  group('corrections and undo', () {
    final now = DateTime(2026, 10, 14, 15, 0);

    test('undone and corrected originals are hidden, reversals too', () {
      final t = DateTime(2026, 10, 14, 9);
      final entries = [
        e('a', 10, t),
        e('b', 5, t),
        e('rev-b', -5, t, reverses: 'b'), // b was undone
        e('c', 8, t),
        e('rev-c', -8, t, reverses: 'c'), // c was corrected...
        e('c2', 6, t, editedFrom: 'c'), // ...into c2
      ];
      expect(visibleEntries(entries).map((x) => x.id), ['a', 'c2']);
    });

    test('undo: only own entries, only right after logging, only once', () {
      final justNow = e('a', 10, now.subtract(const Duration(seconds: 20)));
      final tooOld = e('old', 10, now.subtract(undoAcceptedFor + const Duration(seconds: 1)));
      final someoneElse = e('x', 3, now.subtract(const Duration(seconds: 5)), worker: 'w2');
      final reversed = <String>{};

      expect(checkCanUndo(entry: justNow, workerId: 'w1', reversed: reversed, now: now), isNull);
      expect(checkCanUndo(entry: tooOld, workerId: 'w1', reversed: reversed, now: now), RuleViolation.tooOldToChange);
      expect(
        checkCanUndo(entry: someoneElse, workerId: 'w1', reversed: reversed, now: now),
        RuleViolation.notYourEntry,
      );
      expect(checkCanUndo(entry: justNow, workerId: 'w1', reversed: {'a'}, now: now), RuleViolation.alreadyCorrected);
    });
  });

  group('periods', () {
    final wednesday = DateTime(2026, 10, 14, 15); // a Wednesday

    test('this week starts on Monday', () {
      final r = rangeForPreset(PeriodPreset.thisWeek, wednesday);
      expect(r.start, DateTime(2026, 10, 12));
      expect(r.endExclusive, DateTime(2026, 10, 19));
      expect(r.days.length, 7);
    });

    test('this month and last month, including across a year boundary', () {
      expect(rangeForPreset(PeriodPreset.thisMonth, wednesday), DateRange(DateTime(2026, 10, 1), DateTime(2026, 11, 1)));
      expect(
        rangeForPreset(PeriodPreset.lastMonth, DateTime(2027, 1, 5)),
        DateRange(DateTime(2026, 12, 1), DateTime(2027, 1, 1)),
      );
    });

    test('today contains only today', () {
      final r = rangeForPreset(PeriodPreset.today, wednesday);
      expect(r.contains(DateTime(2026, 10, 14, 0, 0)), isTrue);
      expect(r.contains(DateTime(2026, 10, 14, 23, 59)), isTrue);
      expect(r.contains(DateTime(2026, 10, 15)), isFalse);
      expect(r.lastDay, DateTime(2026, 10, 14));
    });

    test('a month with a daylight-saving change still has every day once', () {
      final october = DateRange(DateTime(2026, 10, 1), DateTime(2026, 11, 1));
      expect(october.days.length, 31);
      expect(october.days.toSet().length, 31);
    });
  });
}
