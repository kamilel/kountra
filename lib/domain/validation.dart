import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/models/job.dart';

/// Longest allowed job, product or person name.
const maxNameLength = 60;

/// Largest target quantity for one product in a job.
const maxTarget = 1000000;

RuleViolation? validateName(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return RuleViolation.nameRequired;
  if (trimmed.length > maxNameLength) return RuleViolation.nameTooLong;
  return null;
}

/// 3-30 characters: lowercase letters, digits, dot, underscore, dash;
/// starts with a letter or digit. (Same rule as the database and the
/// admin-users function - it becomes the login email's first part.)
RuleViolation? validateUsername(String username) =>
    RegExp(r'^[a-z0-9][a-z0-9._-]{2,29}$').hasMatch(username.trim().toLowerCase()) ? null : RuleViolation.usernameInvalid;

/// Exactly 6 digits (it is the login password, and Supabase needs at least 6).
RuleViolation? validatePin(String pin) => RegExp(r'^\d{6}$').hasMatch(pin.trim()) ? null : RuleViolation.pinInvalid;

/// "0.12", "0,12", "12", "1,5" -> cents (12, 12, 1200, 150). Null if not a valid amount.
int? parseEuroToCents(String input) {
  final cleaned = input.replaceAll('€', '').replaceAll(' ', '').replaceAll(',', '.').trim();
  final match = RegExp(r'^(\d{1,4})(?:\.(\d{1,2}))?$').firstMatch(cleaned);
  if (match == null) return null;
  final euros = int.parse(match.group(1)!);
  final cents = int.parse((match.group(2) ?? '0').padRight(2, '0'));
  return euros * 100 + cents;
}

/// Cents -> "0.12" (for pre-filling a form field).
String centsToInput(int cents) => '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';

/// A pay rate must be between 0.01 € and 1000 €.
RuleViolation? validateRate(int? cents) =>
    cents == null || cents <= 0 || cents > 100000 ? RuleViolation.rateInvalid : null;

/// Checks a job before it is created or saved.
/// [producedByProduct] is what was already produced (editing): targets may not go
/// below it, and products that have entries may not be removed.
RuleViolation? validateJobDraft(JobDraft draft, {Map<String, int> producedByProduct = const {}}) {
  final nameError = validateName(draft.name);
  if (nameError != null) return nameError;
  if (draft.deadline.isBefore(draft.startDate)) return RuleViolation.deadlineBeforeStart;
  if (draft.items.isEmpty) return RuleViolation.noProducts;

  final productIds = draft.items.map((i) => i.productId).toSet();
  if (productIds.length != draft.items.length) return RuleViolation.duplicateProduct;

  for (final item in draft.items) {
    if (item.target <= 0 || item.target > maxTarget) return RuleViolation.targetInvalid;
    if (item.target < (producedByProduct[item.productId] ?? 0)) return RuleViolation.targetBelowProduced;
  }
  for (final produced in producedByProduct.entries) {
    if (produced.value > 0 && !productIds.contains(produced.key)) return RuleViolation.productInUse;
  }
  if (draft.workerIds.isEmpty) return RuleViolation.noWorkers;
  return null;
}
