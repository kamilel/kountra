/// Business rules that an action can break. The repository throws a
/// [RuleException]; the screen turns the [RuleViolation] into a message
/// in the user's language (see AppStrings.violation).
enum RuleViolation {
  // logging
  invalidQuantity,
  quantityTooLarge,
  jobClosed,
  notAssigned,
  notYourEntry,
  tooOldToChange,
  alreadyCorrected,
  workDateInFuture,
  workDateBeforeJobStart,
  payrollClosed,
  payrollMonthNotOver,
  nothingToFill,
  // forms
  nameRequired,
  nameTooLong,
  nameTaken,
  datesRequired,
  deadlineBeforeStart,
  noProducts,
  productRequired,
  duplicateProduct,
  targetInvalid,
  targetBelowProduced,
  productInUse,
  noWorkers,
  usernameInvalid,
  usernameTaken,
  pinInvalid,
  rateInvalid,
  cannotChangeSelf,
  // general
  notFound,
  noConnection,
  unknown,
}

class RuleException implements Exception {
  const RuleException(this.violation);

  final RuleViolation violation;

  @override
  String toString() => 'RuleException($violation)';
}
