import 'package:flutter_test/flutter_test.dart';

import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/validation.dart';
import 'package:production_tracker/models/job.dart';

JobDraft draft({
  String name = 'Order',
  DateTime? start,
  DateTime? deadline,
  List<JobItem> items = const [JobItem(productId: 'p1', target: 100)],
  List<String> workers = const ['w1'],
}) =>
    JobDraft(
      name: name,
      startDate: start ?? DateTime(2026, 10, 1),
      deadline: deadline ?? DateTime(2026, 10, 31),
      items: items,
      workerIds: workers,
    );

void main() {
  test('euro input to cents', () {
    expect(parseEuroToCents('0,12'), 12);
    expect(parseEuroToCents('0.12'), 12);
    expect(parseEuroToCents('12'), 1200);
    expect(parseEuroToCents('1,5'), 150);
    expect(parseEuroToCents(' 2.05 € '), 205);
    expect(parseEuroToCents('0.125'), isNull); // no fractions of a cent
    expect(parseEuroToCents('abc'), isNull);
    expect(parseEuroToCents(''), isNull);
    expect(centsToInput(205), '2.05');
  });

  test('rates, names, usernames, PINs', () {
    expect(validateRate(12), isNull);
    expect(validateRate(0), RuleViolation.rateInvalid);
    expect(validateRate(null), RuleViolation.rateInvalid);
    expect(validateName('  '), RuleViolation.nameRequired);
    expect(validateName('x' * (maxNameLength + 1)), RuleViolation.nameTooLong);
    expect(validateUsername('jonas'), isNull);
    expect(validateUsername('jo'), RuleViolation.usernameInvalid);
    expect(validateUsername('jonas petraitis'), RuleViolation.usernameInvalid);
    expect(validateUsername('.jonas'), RuleViolation.usernameInvalid); // must start with a letter or digit
    expect(validateUsername('a' * 30), isNull);
    expect(validateUsername('a' * 31), RuleViolation.usernameInvalid);
    expect(validatePin('123456'), isNull);
    expect(validatePin('1234'), RuleViolation.pinInvalid);
    expect(validatePin('12a456'), RuleViolation.pinInvalid);
  });

  group('job drafts', () {
    test('a correct draft passes', () => expect(validateJobDraft(draft()), isNull));

    test('every rule', () {
      expect(validateJobDraft(draft(name: '')), RuleViolation.nameRequired);
      expect(
        validateJobDraft(draft(start: DateTime(2026, 10, 10), deadline: DateTime(2026, 10, 9))),
        RuleViolation.deadlineBeforeStart,
      );
      expect(validateJobDraft(draft(items: const [])), RuleViolation.noProducts);
      expect(
        validateJobDraft(draft(items: const [JobItem(productId: 'p1', target: 1), JobItem(productId: 'p1', target: 2)])),
        RuleViolation.duplicateProduct,
      );
      expect(validateJobDraft(draft(items: const [JobItem(productId: 'p1', target: 0)])), RuleViolation.targetInvalid);
      expect(validateJobDraft(draft(workers: const [])), RuleViolation.noWorkers);
    });

    test('editing: targets not below produced, used products not removed', () {
      expect(
        validateJobDraft(draft(), producedByProduct: const {'p1': 150}),
        RuleViolation.targetBelowProduced,
      );
      expect(
        validateJobDraft(draft(), producedByProduct: const {'p1': 10, 'p2': 5}),
        RuleViolation.productInUse,
      );
      expect(validateJobDraft(draft(), producedByProduct: const {'p1': 100}), isNull);
    });
  });
}
