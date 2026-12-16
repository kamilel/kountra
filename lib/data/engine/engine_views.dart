part of 'calculation_engine.dart';

/// Builders for the cards, entry rows and breakdowns the screens show.
mixin _EngineViews on _EngineBase {
  /// Open jobs by nearest deadline, then closed jobs by most recently closed.
  JobsData _split(List<Job> jobs, JobCardData Function(Job job) card) {
    final open = jobs.where((j) => j.isOpen).toList()..sort((a, b) => a.deadline.compareTo(b.deadline));
    final closed = jobs.where((j) => !j.isOpen).toList()
      ..sort((a, b) => (b.closedAt ?? b.deadline).compareTo(a.closedAt ?? a.deadline));
    return JobsData(open: open.map(card).toList(), closed: closed.map(card).toList());
  }

  /// A job card showing one worker's own contribution.
  JobCardData _workerCard(Job job, String workerId) {
    final jobEntries = _jobEntries(job.id);
    final mine = jobEntries.where((e) => e.workerId == workerId);
    return JobCardData(
      jobId: job.id,
      name: job.name,
      status: job.status,
      deadline: job.deadline,
      closedAt: job.closedAt,
      progress: jobProgress(
        items: job.items,
        rateCentsByProduct: _rates,
        producedByProduct: _produced(job.id),
      ),
      myUnits: sumUnits(mine),
      myEarnedCents: sumAmountCents(mine),
    );
  }

  /// A job card for the admin: job totals and the forecast.
  JobCardData _adminCard(Job job) {
    final jobEntries = _jobEntries(job.id);
    final forecast = job.isOpen ? _forecast(job, jobEntries) : null;
    final produced = _produced(job.id);
    final over = job.isOpen
        ? job.items.fold<int>(0, (sum, i) => sum + math.max(0, (produced[i.productId] ?? 0) - i.target))
        : 0;
    return JobCardData(
      jobId: job.id,
      name: job.name,
      status: job.status,
      deadline: job.deadline,
      closedAt: job.closedAt,
      progress: jobProgress(
        items: job.items,
        rateCentsByProduct: _rates,
        producedByProduct: _produced(job.id),
      ),
      myUnits: sumUnits(jobEntries),
      myEarnedCents: sumAmountCents(jobEntries),
      forecastStatus: forecast?.status,
      expectedFinish: forecast?.expectedFinish,
      overTarget: over,
    );
  }

  EntryView _entryView(LogEntry e, {bool forAdmin = false}) => EntryView(
        id: e.id,
        productName: _productOrNull(e.productId)?.name ?? e.productId,
        quantity: e.quantity,
        rateCents: e.rateCents,
        loggedAt: e.loggedAt,
        workDate: e.workDate,
        synced: e.synced,
        edited: e.editedFromId != null,
        workerName: forAdmin ? _personName(e.workerId) : null,
        enteredByName: e.createdBy != e.workerId ? _personName(e.createdBy) : null,
        canCorrect: forAdmin,
      );

  /// Every day of [period] (future days too, with zeros).
  List<DayTotal> _byDayAll(DateRange period, List<LogEntry> entries) => [
        for (final day in period.days)
          DayTotal(
            date: day,
            units: sumUnits(entries.where((e) => isSameDay(e.workDate, day))),
            amountCents: sumAmountCents(entries.where((e) => isSameDay(e.workDate, day))),
          ),
      ];

  List<DayTotal> _byDay(DateRange period, List<LogEntry> entries) {
    final today = dateOnly(DateTime.now());
    return [
      for (final day in period.days.where((d) => !d.isAfter(today)))
        DayTotal(
          date: day,
          units: sumUnits(entries.where((e) => isSameDay(e.workDate, day))),
          amountCents: sumAmountCents(entries.where((e) => isSameDay(e.workDate, day))),
        ),
    ];
  }

  /// Groups entries and returns rows with units and amount, largest amount first.
  /// Rows that net to zero (an entry and its reversal) are left out unless
  /// their key is in [alwaysInclude].
  List<BreakdownRow> _breakdown(
    List<LogEntry> entries,
    String Function(LogEntry e) keyOf,
    String Function(String key) labelOf, {
    Iterable<String> alwaysInclude = const [],
  }) {
    final groups = <String, List<LogEntry>>{for (final key in alwaysInclude) key: <LogEntry>[]};
    for (final e in entries) {
      groups.putIfAbsent(keyOf(e), () => []).add(e);
    }
    final keep = alwaysInclude.toSet();
    final rows = [
      for (final group in groups.entries)
        BreakdownRow(
          id: group.key,
          label: labelOf(group.key),
          units: sumUnits(group.value),
          amountCents: sumAmountCents(group.value),
        ),
    ].where((r) => keep.contains(r.id) || r.units != 0 || r.amountCents != 0).toList()
      ..sort((a, b) {
        final byAmount = b.amountCents.compareTo(a.amountCents);
        return byAmount != 0 ? byAmount : a.label.compareTo(b.label);
      });
    return rows;
  }
}
