import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:production_tracker/domain/entry_rules.dart';
import 'package:production_tracker/domain/errors.dart';
import 'package:production_tracker/domain/forecast.dart';
import 'package:production_tracker/domain/periods.dart';
import 'package:production_tracker/domain/validation.dart';
import 'package:production_tracker/domain/week_fill.dart';
import 'package:production_tracker/l10n/plural.dart';
import 'package:production_tracker/models/person.dart';

/// Every piece of text shown in the app, in English and Lithuanian.
///
/// Screens never contain text directly. They use `AppStrings.of(context).something`.
/// To add a text: add a key to BOTH tables at the bottom, then add a getter.
/// (test/strings_test.dart fails if a key is missing from either table.)
///
/// Data typed by admins (job names, product names) is NOT translated -
/// it comes from the database as entered.
class AppStrings {
  AppStrings(this.locale);

  final Locale locale;

  static const supportedLocales = <Locale>[Locale('en'), Locale('lt')];
  static const LocalizationsDelegate<AppStrings> delegate = _AppStringsDelegate();

  static AppStrings of(BuildContext context) {
    final strings = Localizations.of<AppStrings>(context, AppStrings);
    assert(strings != null, 'AppStrings.delegate is missing from localizationsDelegates.');
    return strings!;
  }

  bool get isLithuanian => locale.languageCode == 'lt';

  String _t(String key) {
    final table = _values[locale.languageCode] ?? _values['en']!;
    return table[key] ?? _values['en']![key] ?? key;
  }

  /// All keys of a language table (used by the tests).
  static Set<String> keysOf(String languageCode) => _values[languageCode]!.keys.toSet();

  // ---------------- General ----------------
  String get appTitle => _t('appTitle');
  String get retry => _t('retry');
  String get loadError => _t('loadError');
  String get language => _t('language');
  String get cancel => _t('cancel');
  String get ok => _t('ok');
  String get save => _t('save');
  String get saved => _t('saved');
  String get edit => _t('edit');
  String get delete => _t('delete');
  String get remove => _t('remove');
  String get thisMonth => _t('thisMonth');
  String get allTime => _t('allTime');
  String get notFound => _t('errNotFound');

  // ---------------- Sign in ----------------
  String get signInSubtitle => _t('signInSubtitle');
  String get username => _t('username');
  String get pin => _t('pin');
  String get signIn => _t('signIn');
  String get invalidLogin => _t('invalidLogin');

  // ---------------- Tabs ----------------
  String get tabHome => _t('tabHome');
  String get tabJobs => _t('tabJobs');
  String get tabEarnings => _t('tabEarnings');
  String get tabProfile => _t('tabProfile');
  String get tabWorkers => _t('tabWorkers');

  // ---------------- Worker home ----------------
  String get earnedToday => _t('earnedToday');

  /// The worker home card's title for the chosen day of this week:
  /// "Earned today" / "Earned yesterday" / "Earned on Monday".
  String earnedOn(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(day.year, day.month, day.day);
    if (d == today) return earnedToday;
    if (d == DateTime(today.year, today.month, today.day - 1)) return _t('earnedYesterday');
    return isLithuanian
        ? 'Uždirbta ${_ltWeekdaysOn[d.weekday - 1]}'
        : 'Earned on ${_enWeekdays[d.weekday - 1]}';
  }

  // "on Monday" in Lithuanian (galininkas): pirmadienį ...
  static const _ltWeekdaysOn = [
    'pirmadienį',
    'antradienį',
    'trečiadienį',
    'ketvirtadienį',
    'penktadienį',
    'šeštadienį',
    'sekmadienį',
  ];
  String get earnedThisMonth => _t('earnedThisMonth');
  String get openJobs => _t('openJobs');
  String get unitsToday => _t('unitsToday');
  String get recentJobs => _t('recentJobs');
  String get noRecentJobs => _t('noRecentJobs');

  // ---------------- Jobs ----------------
  String get currentJobs => _t('currentJobs');
  String get previousJobs => _t('previousJobs');
  String get noJobs => _t('noJobs');
  String get deadline => _t('deadline');
  String get startDate => _t('startDate');
  String get jobNotFound => _t('jobNotFound');
  String get searchJobs => _t('searchJobs');
  String get noMatches => _t('noMatches');
  String get switchJob => _t('switchJob');
  String get dayToday => _t('dayToday');
  String get dayYesterday => _t('dayYesterday');
  String get dayOther => _t('dayOther');
  String get fillFromWeek => _t('fillFromWeek');
  String get fillThisWeek => _t('fillThisWeek');
  String get fillPreviousWeek => _t('fillPreviousWeek');
  String get fillFrom => _t('fillFrom');
  String get fillInto => _t('fillInto');
  String get blockFuture => _t('blockFuture');
  String get blockBeforeStart => _t('blockBeforeStart');
  String get blockPayroll => _t('blockPayroll');
  String get blockLogged => _t('blockLogged');
  String get blockNothing => _t('blockNothing');
  String get payroll => _t('payroll');
  String get payrollNoneClosed => _t('payrollNoneClosed');
  String get logForWorker => _t('logForWorker');
  String get errFutureDate => _t('errFutureDate');
  String get errBeforeStart => _t('errBeforeStart');
  String get errPayrollClosed => _t('errPayrollClosed');
  String get errMonthNotOver => _t('errMonthNotOver');
  String get errNothingToFill => _t('errNothingToFill');
  String get unitsSuffix => _t('unitsSuffix');
  String get switchProduct => _t('switchProduct');
  String get switchWorker => _t('switchWorker');

  // ---------------- Worker job screen ----------------
  String get logUnitsTitle => _t('logUnitsTitle');
  String get product => _t('product');
  String get quantity => _t('quantity');
  String get logButton => _t('logButton');
  String get undo => _t('undo');
  String get entryUndone => _t('entryUndone');
  String get jobClosedNote => _t('jobClosedNote');
  String get earnedOnJobToday => _t('earnedOnJobToday');
  String get earnedOnJobTotal => _t('earnedOnJobTotal');
  String get progress => _t('progress');
  String get you => _t('you');
  String get recentEntries => _t('recentEntries');
  String get noEntries => _t('noEntries');
  String get showMore => _t('showMore');
  String get edited => _t('edited');
  String get synced => _t('synced');
  String get notSynced => _t('notSynced');
  String get correctionsNote => _t('correctionsNote');

  // ---------------- Earnings ----------------
  String get period => _t('period');
  String get job => _t('job');
  String get allJobs => _t('allJobs');

  /// Short form for the job filter pill ("Visi" fits next to the period).
  String get allJobsShort => _t('allJobsShort');
  String get totalEarned => _t('totalEarned');
  String get unitsProduced => _t('unitsProduced');
  String get byProduct => _t('byProduct');
  String get byJob => _t('byJob');
  String get byDay => _t('byDay');
  String get noEntriesInPeriod => _t('noEntriesInPeriod');

  // ---------------- Profile ----------------
  String get account => _t('account');
  String get phone => _t('phone');
  String get sync => _t('sync');
  String get allSynced => _t('allSynced');
  String get signOut => _t('signOut');
  String get roleWorker => _t('roleWorker');
  String get roleAdmin => _t('roleAdmin');
  String get howPay => _t('howPay');
  String get howPayText => _t('howPayText');

  // ---------------- Admin home ----------------
  String get payout => _t('payout');
  String get jobsAtRisk => _t('jobsAtRisk');
  String get payoutPerDay => _t('payoutPerDay');
  String get perDay => _t('perDay');
  String get cumulative => _t('cumulative');
  String get orderStatus => _t('orderStatus');
  String get orderStatusNote => _t('orderStatusNote');
  String get noOpenJobs => _t('noOpenJobs');
  String get needsAttention => _t('needsAttention');
  String get nothingNeedsAttention => _t('nothingNeedsAttention');
  String get expectedFinish => _t('expectedFinish');
  String get nextDeadline => _t('nextDeadline');
  String get currentStatus => _t('currentStatus');
  String get openShort => _t('openShort');
  String get outputByWorker => _t('outputByWorker');
  String get paceDropTooltip => _t('paceDropTooltip');
  String get rate => _t('rate');

  // ---------------- Admin jobs & products ----------------
  String get products => _t('products');
  String get newJob => _t('newJob');
  String get newProduct => _t('newProduct');
  String get searchProducts => _t('searchProducts');
  String get openSection => _t('openSection');
  String get closedSection => _t('closedSection');
  String get activeSection => _t('activeSection');
  String get archivedSection => _t('archivedSection');
  String get inactiveSection => _t('inactiveSection');
  String get forecast => _t('forecast');
  String get currentPace => _t('currentPace');
  String get neededPace => _t('neededPace');
  String get forecastExplain => _t('forecastExplain');
  String get progressChart => _t('progressChart');
  String get actual => _t('actual');
  String get projected => _t('projected');
  String get target => _t('target');
  String get totalPayout => _t('totalPayout');
  String get totalUnits => _t('totalUnits');
  String get allEntries => _t('allEntries');
  String get editJob => _t('editJob');
  String get closeJob => _t('closeJob');
  String get reopenJob => _t('reopenJob');
  String get closeJobConfirm => _t('closeJobConfirm');
  String get reopenJobConfirm => _t('reopenJobConfirm');
  String get correctEntry => _t('correctEntry');
  String get removeEntry => _t('removeEntry');
  String get entryCorrected => _t('entryCorrected');
  String get correctionHint => _t('correctionHint');
  String get name => _t('name');
  String get productsAndTargets => _t('productsAndTargets');
  String get targetQuantity => _t('targetQuantity');
  String get addProduct => _t('addProduct');
  String get assignedWorkers => _t('assignedWorkers');
  String get createJob => _t('createJob');
  String get saveChanges => _t('saveChanges');
  String get rateEuro => _t('rateEuro');
  String get rateChangeNote => _t('rateChangeNote');
  String get createProduct => _t('createProduct');
  String get editProduct => _t('editProduct');
  String get archive => _t('archive');
  String get unarchive => _t('unarchive');
  String get archivedLabel => _t('archivedLabel');
  String get archiveConfirm => _t('archiveConfirm');
  String get rateHistory => _t('rateHistory');
  String get jobsWithProduct => _t('jobsWithProduct');
  String get unitsThisMonth => _t('unitsThisMonth');
  String get paidThisMonth => _t('paidThisMonth');
  String get unitsAllTime => _t('unitsAllTime');
  String get paidAllTime => _t('paidAllTime');
  String get currentRate => _t('currentRate');
  String get noProducts => _t('noProductsYet');

  // ---------------- Admin workers ----------------
  String get newWorker => _t('newWorker');
  String get searchWorkers => _t('searchWorkers');
  String get fullName => _t('fullName');
  String get role => _t('role');
  String get pinNew => _t('pinNew');
  String get pinKeep => _t('pinKeep');
  String get createWorker => _t('createWorker');
  String get editWorker => _t('editWorker');
  String get deactivate => _t('deactivate');
  String get activate => _t('activate');
  String get inactiveLabel => _t('inactiveLabel');
  String get deactivateConfirm => _t('deactivateConfirm');
  String get pace => _t('pace');
  String get paceRecent => _t('paceRecent');
  String get paceUsual => _t('paceUsual');
  String get paceNotEnough => _t('paceNotEnough');
  String get paceOk => _t('paceOk');
  String get paceExplain => _t('paceExplain');
  String get assignedJobs => _t('assignedJobs');
  String get phoneOptional => _t('phoneOptional');

  // ---------------- Texts with values ----------------

  static const _enWeekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const _ltWeekdays = [
    'Pirmadienis', 'Antradienis', 'Trečiadienis', 'Ketvirtadienis', 'Penktadienis', 'Šeštadienis', 'Sekmadienis', //
  ];
  static const _enInitials = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _ltInitials = ['P', 'A', 'T', 'K', 'P', 'Š', 'S'];
  static const _enMonths = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  // Lithuanian dates use the genitive month: "spalio 11 d."
  static const _ltMonths = [
    'sausio', 'vasario', 'kovo', 'balandžio', 'gegužės', 'birželio', //
    'liepos', 'rugpjūčio', 'rugsėjo', 'spalio', 'lapkričio', 'gruodžio',
  ];

  /// "M", "T", ... / "P", "A", ... for the week strip and mini charts.
  String weekdayInitial(DateTime d) => (isLithuanian ? _ltInitials : _enInitials)[d.weekday - 1];

  /// "Sunday, 11 October" / "Sekmadienis, spalio 11 d."
  String longDate(DateTime d) => isLithuanian
      ? '${_ltWeekdays[d.weekday - 1]}, ${_ltMonths[d.month - 1]} ${d.day} d.'
      : '${_enWeekdays[d.weekday - 1]}, ${d.day} ${_enMonths[d.month - 1]}';

  String unitsProducedCount(int n) => isLithuanian ? 'Pagaminta: ${units(n)}' : '${units(n)} produced';

  /// "697 units · 51% of the job" - a worker's share of a job's output value.
  String unitsAndShare(int count, double share) => isLithuanian
      ? '${units(count)} · ${percent(share)} užsakymo'
      : '${units(count)} · ${percent(share)} of the job';

  String hello(String name) => isLithuanian ? 'Sveiki, $name!' : 'Hello, $name!';

  /// Whole numbers with thousands separators: "1,234" / "1 234".
  String number(int n) {
    final grouped = _groupThousands(n.abs(), isLithuanian ? ' ' : ',');
    return n < 0 ? '-$grouped' : grouped;
  }

  String units(int n) => isLithuanian
      ? '${number(n)} ${ltPlural(n, one: 'vienetas', few: 'vienetai', many: 'vienetų')}'
      : '${number(n)} ${enPlural(n, one: 'unit', other: 'units')}';

  String percent(double fraction) {
    final p = (fraction * 100).round();
    return isLithuanian ? '$p\u00A0%' : '$p%';
  }

  String percentDone(double progress) {
    final p = (progress * 100).round();
    return isLithuanian ? 'Atlikta $p %' : '$p% done';
  }

  /// "20 days left", "Due today", "3 days overdue".
  String daysLeft(int days) {
    if (isLithuanian) {
      String ltDays(int n) => ltPlural(n, one: 'diena', few: 'dienos', many: 'dienų');
      if (days == 0) return 'Terminas šiandien';
      if (days > 0) return 'Liko $days ${ltDays(days)}';
      return 'Vėluoja ${-days} ${ltDays(-days)}';
    }
    String enDays(int n) => enPlural(n, one: 'day', other: 'days');
    if (days == 0) return 'Due today';
    if (days > 0) return '$days ${enDays(days)} left';
    return '${-days} ${enDays(-days)} overdue';
  }

  String workingDaysLeft(int n) => isLithuanian
      ? 'Iki termino liko ${number(n)} ${ltPlural(n, one: 'darbo diena', few: 'darbo dienos', many: 'darbo dienų')}'
      : '${number(n)} working ${enPlural(n, one: 'day', other: 'days')} until the deadline';

  String openJobCount(int n) => isLithuanian
      ? '${number(n)} ${ltPlural(n, one: 'aktyvus užsakymas', few: 'aktyvūs užsakymai', many: 'aktyvių užsakymų')}'
      : '${number(n)} open ${enPlural(n, one: 'job', other: 'jobs')}';

  String closedOn(DateTime date) => isLithuanian ? 'Baigtas ${this.date(date)}' : 'Closed ${this.date(date)}';

  String since(DateTime date) => isLithuanian ? 'nuo ${this.date(date)}' : 'from ${this.date(date)}';

  String perUnit(int rateCents) => isLithuanian ? '${money(rateCents)} / vnt.' : '${money(rateCents)} / unit';

  String perWorkingDay(double cents) =>
      isLithuanian ? '${money(cents.round())} / d. d.' : '${money(cents.round())} / day';

  String producedOfTarget(int produced, int target) => '${number(produced)} / ${number(target)}';

  String overTarget(int n) => isLithuanian ? '+${number(n)} virš plano' : '+${number(n)} over target';

  String producedSoFar(int n) => isLithuanian ? 'Jau pagaminta: ${number(n)}' : 'Already produced: ${number(n)}';

  String loggedMessage(int quantity, String productName, int amountCents) => isLithuanian
      ? 'Užregistruota: ${number(quantity)} × $productName (+${money(amountCents)})'
      : 'Logged ${number(quantity)} × $productName (+${money(amountCents)})';

  String removeEntryConfirm(int quantity, String productName, String? workerName) {
    final who = workerName == null ? '' : ' ($workerName)';
    return isLithuanian
        ? 'Pašalinti įrašą „${number(quantity)} × $productName“$who? Bus pridėta korekcija, istorija išliks.'
        : 'Remove "${number(quantity)} × $productName"$who? A correction is added; the history is kept.';
  }

  String nameCounter(int length) => '$length / $maxNameLength';

  String paceDropAlert(String name, double fraction) {
    final p = (fraction * 100).round();
    return isLithuanian
        ? '$name: per paskutines 5 darbo dienas pagaminta $p % mažiau nei įprastai.'
        : '$name: output $p% below usual over the last 5 working days.';
  }

  String overTargetAlert(String job, String product, int over) => isLithuanian
      ? '$job – $product: ${number(over)} virš plano.'
      : '$job – $product: ${number(over)} over target.';

  String roleLabel(Role role) => role == Role.worker ? roleWorker : roleAdmin;

  String forecastStatus(ForecastStatus status) => switch (status) {
        ForecastStatus.onTrack => _t('statusOnTrack'),
        ForecastStatus.atRisk => _t('statusAtRisk'),
        ForecastStatus.done => _t('statusDone'),
        ForecastStatus.noData => _t('statusNoData'),
      };

  String periodLabel(PeriodPreset preset) => switch (preset) {
        PeriodPreset.today => _t('periodToday'),
        PeriodPreset.thisWeek => _t('periodThisWeek'),
        PeriodPreset.thisMonth => _t('periodThisMonth'),
        PeriodPreset.lastMonth => _t('periodLastMonth'),
        PeriodPreset.custom => _t('periodCustom'),
      };

  String rangeLabel(DateRange range) => '${date(range.start)} – ${date(range.lastDay)}';

  /// The message for a broken business rule.
  String violation(RuleViolation v) => switch (v) {
        RuleViolation.invalidQuantity => _t('errInvalidQuantity'),
        RuleViolation.quantityTooLarge => isLithuanian
            ? 'Daugiausia ${number(maxUnitsPerEntry)} vienetų viename įraše.'
            : 'At most ${number(maxUnitsPerEntry)} units per entry.',
        RuleViolation.jobClosed => _t('errJobClosed'),
        RuleViolation.notAssigned => _t('errNotAssigned'),
        RuleViolation.notYourEntry => _t('errNotYourEntry'),
        RuleViolation.tooOldToChange => _t('errTooOld'),
        RuleViolation.alreadyCorrected => _t('errAlreadyCorrected'),
        RuleViolation.workDateInFuture => _t('errFutureDate'),
        RuleViolation.workDateBeforeJobStart => _t('errBeforeStart'),
        RuleViolation.payrollClosed => _t('errPayrollClosed'),
        RuleViolation.payrollMonthNotOver => _t('errMonthNotOver'),
        RuleViolation.nothingToFill => _t('errNothingToFill'),
        RuleViolation.nameRequired => _t('errNameRequired'),
        RuleViolation.nameTooLong => isLithuanian
            ? 'Pavadinimas per ilgas (daugiausia $maxNameLength simbolių).'
            : 'Too long (at most $maxNameLength characters).',
        RuleViolation.nameTaken => _t('errNameTaken'),
        RuleViolation.datesRequired => _t('errDatesRequired'),
        RuleViolation.deadlineBeforeStart => _t('errDeadlineBeforeStart'),
        RuleViolation.noProducts => _t('errNoProducts'),
        RuleViolation.productRequired => _t('errProductRequired'),
        RuleViolation.duplicateProduct => _t('errDuplicateProduct'),
        RuleViolation.targetInvalid => _t('errTargetInvalid'),
        RuleViolation.targetBelowProduced => _t('errTargetBelowProduced'),
        RuleViolation.productInUse => _t('errProductInUse'),
        RuleViolation.noWorkers => _t('errNoWorkers'),
        RuleViolation.usernameInvalid => _t('errUsernameInvalid'),
        RuleViolation.usernameTaken => _t('errUsernameTaken'),
        RuleViolation.pinInvalid => _t('errPinInvalid'),
        RuleViolation.rateInvalid => _t('errRateInvalid'),
        RuleViolation.cannotChangeSelf => _t('errCannotChangeSelf'),
        RuleViolation.notFound => _t('errNotFound'),
        RuleViolation.noConnection => _t('errNoConnection'),
        RuleViolation.unknown => _t('errUnknown'),
      };

  static const _ltWeekdaysShort = ['Pr', 'An', 'Tr', 'Kt', 'Pn', 'Št', 'Sk'];

  /// "Today" / "Yesterday" / "Mon 16 Nov" - the day an entry is logged for.
  String dayLabel(DateTime day) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(day.year, day.month, day.day);
    if (d == today) return dayToday;
    if (d == DateTime(today.year, today.month, today.day - 1)) return dayYesterday;
    return shortDate(d);
  }

  /// "Mon 16 Nov" / "lapkričio 16 d., Pr".
  String shortDate(DateTime d) => isLithuanian
      ? '${_ltMonths[d.month - 1]} ${d.day} d., ${_ltWeekdaysShort[d.weekday - 1]}'
      : '${_enWeekdays[d.weekday - 1].substring(0, 3)} ${d.day} ${_enMonths[d.month - 1].substring(0, 3)}';

  /// A Monday-Sunday week: "16–22 Nov" / "lapkričio 16–22 d.".
  String weekRange(DateTime monday) {
    final sunday = DateTime(monday.year, monday.month, monday.day + 6);
    final sameMonth = monday.month == sunday.month;
    if (isLithuanian) {
      return sameMonth
          ? '${_ltMonths[monday.month - 1]} ${monday.day}–${sunday.day} d.'
          : '${_ltMonths[monday.month - 1]} ${monday.day} d. – ${_ltMonths[sunday.month - 1]} ${sunday.day} d.';
    }
    String m(DateTime d) => _enMonths[d.month - 1].substring(0, 3);
    return sameMonth ? '${monday.day}–${sunday.day} ${m(sunday)}' : '${monday.day} ${m(monday)} – ${sunday.day} ${m(sunday)}';
  }

  /// Button: "Fill 3 days" / "Užpildyti 3 dienas".
  String fillDays(int n) => isLithuanian
      ? 'Užpildyti ${number(n)} ${ltPlural(n, one: 'dieną', few: 'dienas', many: 'dienų')}'
      : 'Fill ${number(n)} ${enPlural(n, one: 'day', other: 'days')}';

  /// Banner after filling: "Filled 3 days" / "Užpildyta dienų: 3".
  String filledDays(int n) =>
      isLithuanian ? 'Užpildyta dienų: ${number(n)}' : 'Filled ${number(n)} ${enPlural(n, one: 'day', other: 'days')}';

  /// Entry details when typed in later: "logged 2026-11-20".
  String loggedOn(DateTime utc) => isLithuanian ? 'įvesta ${date(utc.toLocal())}' : 'logged ${date(utc.toLocal())}';

  /// Entry details when an admin logged it for the worker: "by Ona S.".
  String enteredBy(String name) => isLithuanian ? 'įvedė $name' : 'by $name';

  /// Worker card: "Last logged: 6 days ago".
  String lastLogged(DateTime? day) {
    if (day == null) return isLithuanian ? 'Dar neregistravo' : 'Never logged';
    final now = DateTime.now();
    final n = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
    if (n <= 0) return isLithuanian ? 'Paskutinis įrašas: šiandien' : 'Last logged: today';
    return isLithuanian
        ? 'Paskutinis įrašas prieš ${number(n)} ${ltPlural(n, one: 'dieną', few: 'dienas', many: 'dienų')}'
        : 'Last logged: ${number(n)} ${enPlural(n, one: 'day', other: 'days')} ago';
  }

  /// Payroll card: "Closed through 2026-10-31".
  String closedThrough(DateTime d) => isLithuanian ? 'Uždaryta iki ${date(d)} imtinai' : 'Closed through ${date(d)}';

  /// "Close October" / "Uždaryti spalio mėn.".
  String closeMonth(DateTime anyDayInMonth) => isLithuanian
      ? 'Uždaryti ${_ltMonths[anyDayInMonth.month - 1]} mėn.'
      : 'Close ${_enMonths[anyDayInMonth.month - 1]}';

  String closeMonthConfirm(DateTime anyDayInMonth) => isLithuanian
      ? 'Darbuotojai nebegalės registruoti ar pildyti darbų už ${_ltMonths[anyDayInMonth.month - 1]} mėn. Administratoriai galės.'
      : 'Workers will no longer be able to log or fill work for ${_enMonths[anyDayInMonth.month - 1]}. Admins still can.';

  /// Why a day in "fill from a week" can't be filled.
  String fillBlock(FillBlock block) => switch (block) {
        FillBlock.none => '',
        FillBlock.future => blockFuture,
        FillBlock.beforeJobStart => blockBeforeStart,
        FillBlock.payrollClosed => blockPayroll,
        FillBlock.alreadyLogged => blockLogged,
        FillBlock.nothingToCopy => blockNothing,
      };

  /// Time of an entry: "14:05" today, otherwise "2026-10-09 14:05". Input in UTC.
  String entryTime(DateTime utc) {
    final t = utc.toLocal();
    final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final now = DateTime.now();
    final today = t.year == now.year && t.month == now.month && t.day == now.day;
    return today ? hm : '${date(t)} $hm';
  }

  /// Dates as 2026-10-31 (standard in Lithuania, unambiguous in English).
  String date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Money from whole cents: English "€1,234.50", Lithuanian "1 234,50 €".
  String money(int cents) {
    final negative = cents < 0;
    final abs = cents.abs();
    final whole = _groupThousands(abs ~/ 100, isLithuanian ? ' ' : ',');
    final fraction = (abs % 100).toString().padLeft(2, '0');
    final sign = negative ? '-' : '';
    return isLithuanian ? '$sign$whole,$fraction €' : '$sign€$whole.$fraction';
  }

  static String _groupThousands(int value, String separator) {
    final digits = value.toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(separator);
      out.write(digits[i]);
    }
    return out.toString();
  }

  // ---------------- The tables ----------------

  static const Map<String, Map<String, String>> _values = {
    'en': {
      'appTitle': 'Kountra',
      'retry': 'Try again',
      'loadError': 'Could not load data.',
      'language': 'Language',
      'cancel': 'Cancel',
      'ok': 'OK',
      'save': 'Save',
      'saved': 'Saved.',
      'edit': 'Edit',
      'delete': 'Delete',
      'remove': 'Remove',
      'thisMonth': 'This month',
      'allTime': 'All time',
      'signInSubtitle': 'Production and earnings tracking',
      'username': 'Username',
      'pin': 'PIN code',
      'signIn': 'Sign in',
      'invalidLogin': 'Wrong username or PIN code.',
      'tabHome': 'Home',
      'tabJobs': 'Jobs',
      'tabEarnings': 'Earnings',
      'tabProfile': 'Profile',
      'tabWorkers': 'Workers',
      'earnedToday': 'Earned today',
      'earnedYesterday': 'Earned yesterday',
      'earnedThisMonth': 'This month',
      'openJobs': 'Open jobs',
      'unitsToday': 'Units today',
      'recentJobs': 'Recent jobs',
      'noRecentJobs': "You haven't logged any work yet.",
      'currentJobs': 'Current jobs',
      'previousJobs': 'Previous jobs',
      'noJobs': 'No jobs.',
      'deadline': 'Deadline',
      'startDate': 'Start date',
      'jobNotFound': 'Job not found.',
      'searchJobs': 'Search jobs',
      'noMatches': 'Nothing matches your search.',
      'switchJob': 'Switch job',
      'dayToday': 'Today',
      'dayYesterday': 'Yesterday',
      'dayOther': 'Other day',
      'fillFromWeek': 'Fill from a week',
      'fillThisWeek': 'This week',
      'fillPreviousWeek': 'Previous week',
      'fillFrom': 'Copy from',
      'fillInto': 'Fill',
      'blockFuture': 'Not yet',
      'blockBeforeStart': 'Before the job started',
      'blockPayroll': 'Payroll closed',
      'blockLogged': 'Already logged',
      'blockNothing': 'Nothing to copy',
      'payroll': 'Payroll',
      'payrollNoneClosed': 'No month closed yet',
      'logForWorker': 'Log for a worker',
      'errFutureDate': "You can't log work for a future day.",
      'errBeforeStart': 'That day is before the job started.',
      'errPayrollClosed': 'Payroll for that month is already closed. Ask an admin.',
      'errMonthNotOver': "That month hasn't ended yet.",
      'errNothingToFill': 'Nothing to fill for the ticked days.',
      'unitsSuffix': 'units',
      'errProductRequired': 'Choose a product in every row (or remove the row).',
      'switchProduct': 'Switch product',
      'switchWorker': 'Switch worker',
      'logUnitsTitle': 'Log completed units',
      'product': 'Product',
      'quantity': 'Quantity',
      'logButton': 'Log units',
      'undo': 'Undo',
      'entryUndone': 'Entry undone.',
      'jobClosedNote': 'This job is closed. New units can no longer be logged.',
      'earnedOnJobToday': 'Earned today on this job',
      'earnedOnJobTotal': 'Job total',
      'progress': 'Progress',
      'you': 'You',
      'recentEntries': 'Your recent entries',
      'noEntries': 'No entries yet.',
      'showMore': 'Show more',
      'edited': 'corrected',
      'synced': 'Synced',
      'notSynced': 'Not synced yet',
      'correctionsNote':
          'Logged something by mistake? Tap Undo right after logging. For any other correction, ask your administrator.',
      'period': 'Period',
      'job': 'Job',
      'allJobs': 'All jobs',
      'allJobsShort': 'All jobs',
      'totalEarned': 'Total earned',
      'unitsProduced': 'Units produced',
      'byProduct': 'By product',
      'byJob': 'By job',
      'byDay': 'By day',
      'noEntriesInPeriod': 'No entries in this period.',
      'periodToday': 'Today',
      'periodThisWeek': 'This week',
      'periodThisMonth': 'This month',
      'periodLastMonth': 'Last month',
      'periodCustom': 'Custom dates…',
      'account': 'Account',
      'phone': 'Phone',
      'sync': 'Sync',
      'allSynced': 'All entries synced',
      'signOut': 'Log out',
      'roleWorker': 'Worker',
      'roleAdmin': 'Administrator',
      'howPay': 'How is my pay calculated?',
      'howPayText':
          'Each entry is paid at the product rate at the moment you logged it: units × rate. If a rate changes later, your earlier entries keep their old rate. Corrections are added as new entries instead of erasing anything, so your history always adds up.',
      'payout': 'Payout',
      'jobsAtRisk': 'Jobs at risk',
      'payoutPerDay': 'Payout per day',
      'perDay': 'Per day',
      'cumulative': 'Cumulative',
      'orderStatus': 'Order status',
      'orderStatusNote': 'Current status of open jobs – not affected by the period filter.',
      'noOpenJobs': 'No open jobs.',
      'needsAttention': 'Needs attention',
      'nothingNeedsAttention': 'Nothing needs attention right now.',
      'expectedFinish': 'Expected finish',
      'nextDeadline': 'Next deadline',
      'currentStatus': 'Open jobs · current status',
      'openShort': 'open',
      'outputByWorker': 'Output by worker',
      'paceDropTooltip': 'Unusual drop in pace',
      'rate': 'Rate',
      'statusOnTrack': 'On track',
      'statusAtRisk': 'At risk',
      'statusDone': 'Complete',
      'statusNoData': 'No data yet',
      'products': 'Products',
      'newJob': 'New job',
      'newProduct': 'New product',
      'searchProducts': 'Search products',
      'openSection': 'Open',
      'closedSection': 'Closed',
      'activeSection': 'Active',
      'archivedSection': 'Archived',
      'inactiveSection': 'Inactive',
      'forecast': 'Forecast',
      'currentPace': 'Current pace',
      'neededPace': 'Needed to meet the deadline',
      'forecastExplain':
          'Based on the last 10 working days (weekends and public holidays skipped). Products are weighted by their pay rate.',
      'progressChart': 'Progress towards the deadline',
      'actual': 'Actual',
      'projected': 'Projected',
      'target': 'Target',
      'totalPayout': 'Total payout',
      'totalUnits': 'Total units',
      'allEntries': 'Recent entries',
      'editJob': 'Edit job',
      'closeJob': 'Close job',
      'reopenJob': 'Reopen job',
      'closeJobConfirm': 'Close this job? Workers will no longer be able to log units to it.',
      'reopenJobConfirm': 'Reopen this job? Assigned workers will be able to log units again.',
      'correctEntry': 'Correct entry',
      'removeEntry': 'Remove entry',
      'entryCorrected': 'Entry corrected.',
      'correctionHint': 'Corrections are added as new entries; the original stays in the history.',
      'name': 'Name',
      'productsAndTargets': 'Products and target quantities',
      'targetQuantity': 'Target quantity',
      'addProduct': 'Add product',
      'assignedWorkers': 'Assigned workers',
      'createJob': 'Create job',
      'saveChanges': 'Save changes',
      'rateEuro': 'Pay per unit (€)',
      'rateChangeNote': 'A new rate applies only to units logged from now on. Earlier entries keep their rate.',
      'createProduct': 'Create product',
      'editProduct': 'Edit product',
      'archive': 'Archive',
      'unarchive': 'Restore from archive',
      'archivedLabel': 'Archived',
      'archiveConfirm': 'Archive this product? It can no longer be added to new jobs. Its history is kept.',
      'rateHistory': 'Rate history',
      'jobsWithProduct': 'Jobs with this product',
      'unitsThisMonth': 'Units this month',
      'paidThisMonth': 'Paid this month',
      'unitsAllTime': 'Units, all time',
      'paidAllTime': 'Paid, all time',
      'currentRate': 'Current rate',
      'noProductsYet': 'No products.',
      'newWorker': 'New worker',
      'searchWorkers': 'Search workers',
      'fullName': 'Full name',
      'role': 'Role',
      'pinNew': 'PIN code (6 digits)',
      'pinKeep': 'New PIN (leave empty to keep)',
      'createWorker': 'Create worker',
      'editWorker': 'Edit worker',
      'deactivate': 'Deactivate',
      'activate': 'Activate',
      'inactiveLabel': 'Inactive',
      'deactivateConfirm': 'Deactivate this person? They will no longer be able to sign in. Their history is kept.',
      'pace': 'Pace',
      'paceRecent': 'Last 5 working days',
      'paceUsual': 'Usual',
      'paceNotEnough': 'Not enough history yet.',
      'paceOk': 'Within the usual range.',
      'paceExplain':
          'Output value per worked day (days with nothing logged are left out). "Usual" is the middle value of the worked days in the 15 working days before. A drop below 70% of usual is flagged.',
      'assignedJobs': 'Assigned jobs',
      'phoneOptional': 'Phone (optional)',
      'errInvalidQuantity': 'Enter a whole number greater than 0.',
      'errJobClosed': 'This job is closed.',
      'errNotAssigned': 'You are not assigned to this job.',
      'errNotYourEntry': 'You can only undo your own entries.',
      'errTooOld': 'Undo is no longer possible. Ask your administrator.',
      'errAlreadyCorrected': 'This entry has already been changed.',
      'errNameRequired': 'Enter a name.',
      'errNameTaken': 'This name is already used.',
      'errDatesRequired': 'Choose a start date and a deadline.',
      'errDeadlineBeforeStart': 'The deadline cannot be before the start date.',
      'errNoProducts': 'Add at least one product.',
      'errDuplicateProduct': 'Each product can be added only once.',
      'errTargetInvalid': 'Enter a target quantity greater than 0.',
      'errTargetBelowProduced': 'A target cannot be lower than what is already produced.',
      'errProductInUse': 'A product that already has entries cannot be removed.',
      'errNoWorkers': 'Assign at least one worker.',
      'errUsernameInvalid': 'Username: 3–30 characters – lowercase letters, digits, . _ - (starting with a letter or digit)',
      'errUsernameTaken': 'This username is already taken.',
      'errPinInvalid': 'The PIN must be exactly 6 digits.',
      'errRateInvalid': 'Enter a rate such as 0.12 (up to 1000).',
      'errCannotChangeSelf': 'You cannot deactivate your own account or change its role.',
      'errNotFound': 'Not found. It may have been removed.',
      'errNoConnection': 'No connection to the server. Check the internet and try again.',
      'errUnknown': 'Something went wrong. Please try again.',
    },
    'lt': {
      'appTitle': 'Kountra',
      'retry': 'Bandyti dar kartą',
      'loadError': 'Nepavyko įkelti duomenų.',
      'language': 'Kalba',
      'cancel': 'Atšaukti',
      'ok': 'Gerai',
      'save': 'Išsaugoti',
      'saved': 'Išsaugota.',
      'edit': 'Redaguoti',
      'delete': 'Ištrinti',
      'remove': 'Pašalinti',
      'thisMonth': 'Šį mėnesį',
      'allTime': 'Iš viso',
      'signInSubtitle': 'Gamybos ir uždarbio apskaita',
      'username': 'Vartotojo vardas',
      'pin': 'PIN kodas',
      'signIn': 'Prisijungti',
      'invalidLogin': 'Neteisingas vartotojo vardas arba PIN kodas.',
      'tabHome': 'Pradžia',
      'tabJobs': 'Užsakymai',
      'tabEarnings': 'Uždarbis',
      'tabProfile': 'Profilis',
      'tabWorkers': 'Darbuotojai',
      'earnedToday': 'Uždirbta šiandien',
      'earnedYesterday': 'Uždirbta vakar',
      'earnedThisMonth': 'Šį mėnesį',
      'openJobs': 'Aktyvūs užsakymai',
      'unitsToday': 'Pagaminta šiandien',
      'recentJobs': 'Paskutiniai užsakymai',
      'noRecentJobs': 'Dar neužregistravote jokio darbo.',
      'currentJobs': 'Aktyvūs užsakymai',
      'previousJobs': 'Baigti užsakymai',
      'noJobs': 'Užsakymų nėra.',
      'deadline': 'Terminas',
      'startDate': 'Pradžios data',
      'jobNotFound': 'Užsakymas nerastas.',
      'searchJobs': 'Ieškoti užsakymų',
      'noMatches': 'Pagal paiešką nieko nerasta.',
      'switchJob': 'Keisti užsakymą',
      'dayToday': 'Šiandien',
      'dayYesterday': 'Vakar',
      'dayOther': 'Kita diena',
      'fillFromWeek': 'Užpildyti pagal savaitę',
      'fillThisWeek': 'Ši savaitė',
      'fillPreviousWeek': 'Praėjusi savaitė',
      'fillFrom': 'Kopijuoti iš',
      'fillInto': 'Pildyti',
      'blockFuture': 'Dar ne',
      'blockBeforeStart': 'Prieš užsakymo pradžią',
      'blockPayroll': 'Atlyginimai uždaryti',
      'blockLogged': 'Jau užregistruota',
      'blockNothing': 'Nėra ką kopijuoti',
      'payroll': 'Atlyginimai',
      'payrollNoneClosed': 'Dar neuždarytas nė vienas mėnuo',
      'logForWorker': 'Registruoti už darbuotoją',
      'errFutureDate': 'Negalima registruoti darbo ateities dienai.',
      'errBeforeStart': 'Ta diena yra prieš užsakymo pradžią.',
      'errPayrollClosed': 'To mėnesio atlyginimai jau uždaryti. Kreipkitės į administratorių.',
      'errMonthNotOver': 'Tas mėnuo dar nesibaigė.',
      'errNothingToFill': 'Pažymėtoms dienoms nėra ką užpildyti.',
      'unitsSuffix': 'vnt.',
      'errProductRequired': 'Pasirinkite gaminį kiekvienoje eilutėje (arba ją pašalinkite).',
      'switchProduct': 'Keisti gaminį',
      'switchWorker': 'Keisti darbuotoją',
      'logUnitsTitle': 'Registruoti vienetus',
      'product': 'Gaminys',
      'quantity': 'Kiekis',
      'logButton': 'Registruoti',
      'undo': 'Atšaukti',
      'entryUndone': 'Įrašas atšauktas.',
      'jobClosedNote': 'Šis užsakymas baigtas. Naujų vienetų registruoti nebegalima.',
      'earnedOnJobToday': 'Uždirbta šiandien už šį užsakymą',
      'earnedOnJobTotal': 'Iš viso',
      'progress': 'Eiga',
      'you': 'Jūs',
      'recentEntries': 'Paskutiniai įrašai',
      'noEntries': 'Įrašų dar nėra.',
      'showMore': 'Rodyti daugiau',
      'edited': 'pakoreguota',
      'synced': 'Sinchronizuota',
      'notSynced': 'Dar nesinchronizuota',
      'correctionsNote':
          'Užregistravote per klaidą? Iškart po registracijos spauskite „Atšaukti“. Dėl kitų pataisymų kreipkitės į administratorių.',
      'period': 'Laikotarpis',
      'job': 'Užsakymas',
      'allJobs': 'Visi užsakymai',
      'allJobsShort': 'Visi',
      'totalEarned': 'Iš viso uždirbta',
      'unitsProduced': 'Pagaminta vienetų',
      'byProduct': 'Pagal gaminį',
      'byJob': 'Pagal užsakymą',
      'byDay': 'Pagal dieną',
      'noEntriesInPeriod': 'Šiuo laikotarpiu įrašų nėra.',
      'periodToday': 'Šiandien',
      'periodThisWeek': 'Ši savaitė',
      'periodThisMonth': 'Šis mėnuo',
      'periodLastMonth': 'Praėjęs mėnuo',
      'periodCustom': 'Pasirinkti datas…',
      'account': 'Paskyra',
      'phone': 'Telefonas',
      'sync': 'Sinchronizavimas',
      'allSynced': 'Visi įrašai sinchronizuoti',
      'signOut': 'Atsijungti',
      'roleWorker': 'Darbuotojas',
      'roleAdmin': 'Administratorius',
      'howPay': 'Kaip apskaičiuojamas mano uždarbis?',
      'howPayText':
          'Kiekvienas įrašas apmokamas pagal gaminio įkainį tuo metu, kai jį užregistravote: vienetai × įkainis. Jei įkainis vėliau pasikeičia, ankstesni įrašai lieka su senuoju įkainiu. Pataisymai pridedami kaip nauji įrašai, nieko neištrinant, todėl jūsų istorija visada sutampa.',
      'payout': 'Išmokos',
      'jobsAtRisk': 'Rizikingi užsakymai',
      'payoutPerDay': 'Išmokos per dieną',
      'perDay': 'Per dieną',
      'cumulative': 'Sukaupta',
      'orderStatus': 'Užsakymų būklė',
      'orderStatusNote': 'Dabartinė aktyvių užsakymų būklė – laikotarpio filtras jai įtakos neturi.',
      'noOpenJobs': 'Aktyvių užsakymų nėra.',
      'needsAttention': 'Reikia dėmesio',
      'nothingNeedsAttention': 'Šiuo metu viskas gerai.',
      'expectedFinish': 'Numatoma pabaiga',
      'nextDeadline': 'Artimiausias terminas',
      'currentStatus': 'Aktyvūs užsakymai · dabartinė būklė',
      'openShort': 'aktyvūs',
      'outputByWorker': 'Darbuotojų rezultatai',
      'paceDropTooltip': 'Neįprastai sumažėjęs tempas',
      'rate': 'Įkainis',
      'statusOnTrack': 'Laiku',
      'statusAtRisk': 'Rizika vėluoti',
      'statusDone': 'Atlikta',
      'statusNoData': 'Trūksta duomenų',
      'products': 'Gaminiai',
      'newJob': 'Naujas užsakymas',
      'newProduct': 'Naujas gaminys',
      'searchProducts': 'Ieškoti gaminių',
      'openSection': 'Aktyvūs',
      'closedSection': 'Baigti',
      'activeSection': 'Aktyvūs',
      'archivedSection': 'Archyvuoti',
      'inactiveSection': 'Neaktyvūs',
      'forecast': 'Prognozė',
      'currentPace': 'Dabartinis tempas',
      'neededPace': 'Reikia, kad būtų spėta laiku',
      'forecastExplain':
          'Pagal paskutines 10 darbo dienų (savaitgaliai ir šventės neskaičiuojami). Gaminiai įvertinti pagal jų įkainį.',
      'progressChart': 'Eiga iki termino',
      'actual': 'Faktinė',
      'projected': 'Prognozuojama',
      'target': 'Planas',
      'totalPayout': 'Iš viso išmokėta',
      'totalUnits': 'Iš viso vienetų',
      'allEntries': 'Paskutiniai įrašai',
      'editJob': 'Redaguoti užsakymą',
      'closeJob': 'Užbaigti užsakymą',
      'reopenJob': 'Atnaujinti užsakymą',
      'closeJobConfirm': 'Užbaigti šį užsakymą? Darbuotojai nebegalės jam registruoti vienetų.',
      'reopenJobConfirm': 'Atnaujinti šį užsakymą? Priskirti darbuotojai vėl galės registruoti vienetus.',
      'correctEntry': 'Koreguoti įrašą',
      'removeEntry': 'Pašalinti įrašą',
      'entryCorrected': 'Įrašas pakoreguotas.',
      'correctionHint': 'Pataisymai pridedami kaip nauji įrašai; pradinis įrašas lieka istorijoje.',
      'name': 'Pavadinimas',
      'productsAndTargets': 'Gaminiai ir planuojami kiekiai',
      'targetQuantity': 'Planuojamas kiekis',
      'addProduct': 'Pridėti gaminį',
      'assignedWorkers': 'Priskirti darbuotojai',
      'createJob': 'Sukurti užsakymą',
      'saveChanges': 'Išsaugoti pakeitimus',
      'rateEuro': 'Įkainis už vienetą (€)',
      'rateChangeNote':
          'Naujas įkainis taikomas tik nuo dabar registruojamiems vienetams. Ankstesni įrašai lieka su savo įkainiu.',
      'createProduct': 'Sukurti gaminį',
      'editProduct': 'Redaguoti gaminį',
      'archive': 'Archyvuoti',
      'unarchive': 'Grąžinti iš archyvo',
      'archivedLabel': 'Archyvuotas',
      'archiveConfirm': 'Archyvuoti šį gaminį? Jo nebebus galima pridėti prie naujų užsakymų. Istorija išliks.',
      'rateHistory': 'Įkainių istorija',
      'jobsWithProduct': 'Užsakymai su šiuo gaminiu',
      'unitsThisMonth': 'Vienetai šį mėnesį',
      'paidThisMonth': 'Išmokėta šį mėnesį',
      'unitsAllTime': 'Vienetai, iš viso',
      'paidAllTime': 'Išmokėta, iš viso',
      'currentRate': 'Dabartinis įkainis',
      'noProductsYet': 'Gaminių nėra.',
      'newWorker': 'Naujas darbuotojas',
      'searchWorkers': 'Ieškoti darbuotojų',
      'fullName': 'Vardas ir pavardė',
      'role': 'Vaidmuo',
      'pinNew': 'PIN kodas (6 skaitmenys)',
      'pinKeep': 'Naujas PIN (palikite tuščią, jei nekeičiate)',
      'createWorker': 'Sukurti darbuotoją',
      'editWorker': 'Redaguoti darbuotoją',
      'deactivate': 'Deaktyvuoti',
      'activate': 'Aktyvuoti',
      'inactiveLabel': 'Neaktyvus',
      'deactivateConfirm': 'Deaktyvuoti šį asmenį? Jis nebegalės prisijungti. Istorija išliks.',
      'pace': 'Tempas',
      'paceRecent': 'Paskutinės 5 darbo dienos',
      'paceUsual': 'Įprastai',
      'paceNotEnough': 'Kol kas per mažai duomenų.',
      'paceOk': 'Įprastose ribose.',
      'paceExplain':
          'Pagamintų gaminių vertė per dirbtą dieną (dienos be įrašų neskaičiuojamos). „Įprastai“ – vidurinė dirbtų dienų reikšmė per 15 ankstesnių darbo dienų. Sumažėjimas žemiau 70 % įprasto tempo pažymimas.',
      'assignedJobs': 'Priskirti užsakymai',
      'phoneOptional': 'Telefonas (nebūtina)',
      'errInvalidQuantity': 'Įveskite sveikąjį skaičių, didesnį už 0.',
      'errJobClosed': 'Šis užsakymas baigtas.',
      'errNotAssigned': 'Jūs nesate priskirtas šiam užsakymui.',
      'errNotYourEntry': 'Galite atšaukti tik savo įrašus.',
      'errTooOld': 'Atšaukti nebegalima. Kreipkitės į administratorių.',
      'errAlreadyCorrected': 'Šis įrašas jau pakeistas.',
      'errNameRequired': 'Įveskite pavadinimą.',
      'errNameTaken': 'Toks pavadinimas jau naudojamas.',
      'errDatesRequired': 'Pasirinkite pradžios datą ir terminą.',
      'errDeadlineBeforeStart': 'Terminas negali būti ankstesnis už pradžios datą.',
      'errNoProducts': 'Pridėkite bent vieną gaminį.',
      'errDuplicateProduct': 'Kiekvieną gaminį galima pridėti tik kartą.',
      'errTargetInvalid': 'Įveskite planuojamą kiekį, didesnį už 0.',
      'errTargetBelowProduced': 'Planas negali būti mažesnis nei jau pagaminta.',
      'errProductInUse': 'Gaminio, kuriam jau yra įrašų, pašalinti negalima.',
      'errNoWorkers': 'Priskirkite bent vieną darbuotoją.',
      'errUsernameInvalid': 'Vartotojo vardas: 3–30 simbolių – mažosios raidės, skaitmenys, . _ - (pradžioje raidė ar skaitmuo)',
      'errUsernameTaken': 'Toks vartotojo vardas jau užimtas.',
      'errPinInvalid': 'PIN kodą turi sudaryti lygiai 6 skaitmenys.',
      'errRateInvalid': 'Įveskite įkainį, pvz., 0,12 (iki 1000).',
      'errCannotChangeSelf': 'Negalite deaktyvuoti savo paskyros ar pakeisti jos vaidmens.',
      'errNotFound': 'Nerasta. Galbūt tai jau pašalinta.',
      'errNoConnection': 'Nepavyko prisijungti prie serverio. Patikrinkite internetą ir bandykite dar kartą.',
      'errUnknown': 'Kažkas nepavyko. Bandykite dar kartą.',
    },
  };
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => const ['en', 'lt'].contains(locale.languageCode);

  @override
  Future<AppStrings> load(Locale locale) => SynchronousFuture<AppStrings>(AppStrings(locale));

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}
