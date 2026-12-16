import 'package:production_tracker/domain/payroll.dart';
import 'package:production_tracker/l10n/app_strings.dart';

/// Texts for the payroll export, in English and Lithuanian.
/// Kept next to AppStrings as an extension, so screens still use
/// `AppStrings.of(context).exportPayroll` like every other text.
extension PayrollStrings on AppStrings {
  static const _enMonths = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  // Nominative ("spalis"), as in a month heading - not the genitive of dates.
  static const _ltMonths = [
    'sausis', 'vasaris', 'kovas', 'balandis', 'gegužė', 'birželis', //
    'liepa', 'rugpjūtis', 'rugsėjis', 'spalis', 'lapkritis', 'gruodis',
  ];

  String get exportPayroll => isLithuanian ? 'Eksportuoti atlyginimus' : 'Export payroll';

  String get exportPayrollTitle => isLithuanian ? 'Kurio mėnesio atlyginimus?' : 'Which month?';

  String get exportPayrollNote => isLithuanian
      ? 'Galima eksportuoti tik uždarytus mėnesius. Sumos apskaičiuojamos duomenų bazėje.'
      : 'Only closed months can be exported. The totals are calculated by the database.';

  String get payrollNothingLogged =>
      isLithuanian ? 'Tą mėnesį darbų neužregistruota.' : 'No work was logged in that month.';

  /// "October 2026" / "2026 m. spalis".
  String monthYear(DateTime month) => isLithuanian
      ? '${month.year} m. ${_ltMonths[month.month - 1]}'
      : '${_enMonths[month.month - 1]} ${month.year}';

  /// Under the newest month in the month list.
  String get latestClosed => isLithuanian ? 'Paskutinis uždarytas' : 'Last closed month';

  /// Subject line when sharing by e-mail.
  String payrollSubject(DateTime month) =>
      isLithuanian ? 'Atlyginimai – ${monthYear(month)}' : 'Payroll – ${monthYear(month)}';

  PayrollCsvLabels get payrollCsvLabels => isLithuanian
      ? const PayrollCsvLabels(
          worker: 'Darbuotojas',
          product: 'Gaminys',
          rate: 'Įkainis (EUR)',
          units: 'Vienetai',
          amount: 'Suma (EUR)',
          workerTotal: 'Iš viso darbuotojui',
          grandTotal: 'Iš viso',
        )
      : const PayrollCsvLabels(
          worker: 'Worker',
          product: 'Product',
          rate: 'Rate (EUR)',
          units: 'Units',
          amount: 'Amount (EUR)',
          workerTotal: 'Worker total',
          grandTotal: 'Total',
        );
}
