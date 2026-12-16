import 'package:production_tracker/l10n/app_strings.dart';
import 'package:production_tracker/l10n/plural.dart';

/// Texts for offline logging (Profile > Sync), in English and Lithuanian.
/// An extension of AppStrings, used like every other text.
extension SyncStrings on AppStrings {
  /// "3 entries waiting to upload" / "3 įrašai laukia išsiuntimo".
  String waitingToUpload(int n) => isLithuanian
      ? '${number(n)} ${ltPlural(n, one: 'įrašas laukia', few: 'įrašai laukia', many: 'įrašų laukia')} išsiuntimo'
      : '${number(n)} ${enPlural(n, one: 'entry', other: 'entries')} waiting to upload';

  String get uploadsWhenOnline => isLithuanian
      ? 'Bus išsiųsta, kai atsiras ryšys. Bakstelėkite, kad bandytumėte dabar.'
      : 'Sent automatically when online. Tap to try now.';

  String get uploading => isLithuanian ? 'Siunčiama…' : 'Uploading…';

  /// "2 entries were not saved" (refused by the server).
  String notSaved(int n) => isLithuanian
      ? '${number(n)} ${ltPlural(n, one: 'įrašas neišsaugotas', few: 'įrašai neišsaugoti', many: 'įrašų neišsaugota')}'
      : '${number(n)} ${enPlural(n, one: 'entry was', other: 'entries were')} not saved';

  String get tapForDetails => isLithuanian ? 'Bakstelėkite, kad pamatytumėte kodėl' : 'Tap to see why';

  String get notSavedTitle => isLithuanian ? 'Neišsaugoti įrašai' : 'Entries not saved';

  String get notSavedExplain => isLithuanian
      ? 'Šie įrašai buvo padaryti be ryšio, bet serveris jų nepriėmė. Jei darbas tikrai atliktas, kreipkitės į administratorių.'
      : 'These were logged without a connection, but the server did not accept them. If the work was done, ask your administrator.';

  /// "50 units · Napkin · Mon 14 Dec".
  String uploadSummary(int units, String products, DateTime day) =>
      [this.units(units), if (products.isNotEmpty) products, shortDate(day)].join(' · ');

  String get understood => isLithuanian ? 'Supratau' : 'Got it';

  String get signOutPendingTitle => isLithuanian ? 'Ne viskas išsiųsta' : 'Not everything is uploaded';

  String signOutPending(int n) => isLithuanian
      ? '${waitingToUpload(n)}. Jie liks šiame telefone ir bus išsiųsti, kai vėl prisijungsite čia.'
      : '${waitingToUpload(n)}. They stay on this phone and are sent the next time you sign in here.';
}
