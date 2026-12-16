part of 'calculation_engine.dart';

/// Worker screens: home, jobs, logging, fill from a week, undo, earnings.
mixin _WorkerEngine on _EngineBase, _EngineViews {
  // =====================================================================
  // Worker
  // =====================================================================

  @override
  Future<WorkerHomeData> workerHome(String workerId) => _respond(() {
        final now = DateTime.now();
        final mine = _personEntries(workerId);
        final today = mine.where((e) => isSameDay(e.workDate, now));
        final thisMonth = mine.where((e) => isSameMonth(e.workDate, now));
        final openJobs = _assignedJobs(workerId).where((j) => j.isOpen).toList();

        // When did this worker last log to each job?
        final lastActivity = <String, DateTime>{};
        for (final e in mine) {
          final previous = lastActivity[e.jobId];
          if (previous == null || e.loggedAt.isAfter(previous)) lastActivity[e.jobId] = e.loggedAt;
        }
        final recent = openJobs.where((j) => lastActivity.containsKey(j.id)).toList()
          ..sort((a, b) => lastActivity[b.id]!.compareTo(lastActivity[a.id]!));

        final deadlines = openJobs.map((j) => j.deadline).toList()..sort();
        return WorkerHomeData(
          earnedTodayCents: sumAmountCents(today),
          earnedMonthCents: sumAmountCents(thisMonth),
          unitsToday: sumUnits(today),
          unitsThisMonth: sumUnits(thisMonth),
          openJobCount: openJobs.length,
          recentJobs: recent.take(5).map((j) => _workerCard(j, workerId)).toList(),
          week: _byDayAll(rangeForPreset(PeriodPreset.thisWeek, now), mine),
          nearestDeadline: deadlines.isEmpty ? null : deadlines.first,
        );
      });

  @override
  Future<JobsData> workerJobs(String workerId) =>
      _respond(() => _split(_assignedJobs(workerId), (j) => _workerCard(j, workerId)));

  @override
  Future<WorkerJobDetail?> workerJobDetail({
    required String jobId,
    required String workerId,
    int entryLimit = 20,
  }) =>
      _respond<WorkerJobDetail?>(() {
        final job = _job(jobId);
        if (job == null || !job.workerIds.contains(workerId)) return null;

        final now = DateTime.now();
        final jobEntries = _jobEntries(jobId);
        final mine = jobEntries.where((e) => e.workerId == workerId).toList();
        final producedAll = _produced(jobId);
        final producedMine = unitsByProduct(mine);
        final visible = visibleEntries(mine)..sort(_newestWorkFirst);

        return WorkerJobDetail(
          jobId: job.id,
          name: job.name,
          status: job.status,
          deadline: job.deadline,
          closedAt: job.closedAt,
          progress: jobProgress(items: job.items, rateCentsByProduct: _rates, producedByProduct: producedAll),
          products: [
            for (final item in job.items)
              ProductProgress(
                productId: item.productId,
                name: _product(item.productId).name,
                rateCents: _product(item.productId).rateCents,
                target: item.target,
                produced: producedAll[item.productId] ?? 0,
                mine: producedMine[item.productId] ?? 0,
              ),
          ],
          earnedTodayCents: sumAmountCents(mine.where((e) => isSameDay(e.workDate, now))),
          earnedTotalCents: sumAmountCents(mine),
          earliestWorkDate: _earliestFor(job),
          entries: [for (final e in visible.take(entryLimit)) _entryView(e)],
          hasMoreEntries: visible.length > entryLimit,
          entryCount: visible.length,
        );
      });

  @override
  Future<LogEntry> logUnits({
    required String jobId,
    required String productId,
    required String workerId,
    required int quantity,
    DateTime? workDate,
    String? createdBy,
  }) =>
      _respond(() {
        final invalid = validateQuantity(quantity);
        if (invalid != null) throw RuleException(invalid);

        final job = _job(jobId);
        if (job == null || !job.items.any((i) => i.productId == productId)) {
          throw const RuleException(RuleViolation.notFound);
        }
        final day = dateOnly(workDate ?? DateTime.now());
        final author = createdBy ?? workerId;
        _checkCanLog(job: job, workerId: workerId, createdBy: author, workDate: day);

        final entry = LogEntry(
          id: newId(),
          jobId: jobId,
          productId: productId,
          workerId: workerId,
          quantity: quantity,
          rateCents: _rateOn(productId, day), // rate snapshot, for the day of the work
          loggedAt: DateTime.now().toUtc(),
          workDate: day,
          createdBy: author,
          synced: true,
        );
        _data.entries.add(entry);
        notifyListeners(); // every screen showing related data reloads
        return entry;
      });

  List<FillDay> _plan(Job job, String workerId, String actingUserId, DateTime sourceWeek, DateTime targetWeek) =>
      planWeekFill(
        sourceWeek: sourceWeek,
        targetWeek: targetWeek,
        entries: _jobEntries(job.id).where((e) => e.workerId == workerId).toList(),
        today: DateTime.now(),
        jobStart: job.startDate,
        payrollClosedThrough: _data.payrollClosedThrough,
        byAdmin: _isAdmin(actingUserId),
      );

  @override
  Future<WeekFillData> weekFillPlan({
    required String jobId,
    required String workerId,
    required String actingUserId,
    required DateTime sourceWeek,
    required DateTime targetWeek,
  }) =>
      _respond(() {
        final job = _job(jobId);
        if (job == null) throw const RuleException(RuleViolation.notFound);
        return WeekFillData(
          days: _plan(job, workerId, actingUserId, sourceWeek, targetWeek),
          productNames: {for (final item in job.items) item.productId: _product(item.productId).name},
        );
      });

  @override
  Future<String> fillFromWeek({
    required String jobId,
    required String workerId,
    required String actingUserId,
    required DateTime sourceWeek,
    required List<DateTime> targetDays,
  }) =>
      _respond(() {
        final job = _job(jobId);
        if (job == null) throw const RuleException(RuleViolation.notFound);
        final wanted = targetDays.map(dateOnly).toSet();
        final targetWeek = targetDays.isEmpty ? sourceWeek : targetDays.first;
        final days = _plan(job, workerId, actingUserId, sourceWeek, targetWeek)
            .where((d) => d.canFill && wanted.contains(d.targetDate))
            .toList();
        if (days.isEmpty) throw const RuleException(RuleViolation.nothingToFill);

        // Check everything first, then save: all or nothing.
        for (final d in days) {
          _checkCanLog(job: job, workerId: workerId, createdBy: actingUserId, workDate: d.targetDate);
        }
        final batchId = newId();
        final now = DateTime.now().toUtc();
        for (final d in days) {
          for (final item in d.quantities.entries) {
            _data.entries.add(LogEntry(
              id: newId(),
              jobId: jobId,
              productId: item.key,
              workerId: workerId,
              quantity: item.value,
              rateCents: _rateOn(item.key, d.targetDate),
              loggedAt: now,
              workDate: d.targetDate,
              createdBy: actingUserId,
              batchId: batchId,
              synced: true,
            ));
          }
        }
        notifyListeners();
        return batchId;
      });

  @override
  Future<void> undoBatch({required String batchId, required String actingUserId}) => _respond(() {
        final batch = _data.entries.where((e) => e.batchId == batchId).toList();
        if (batch.isEmpty) throw const RuleException(RuleViolation.notFound);
        final reversed = reversedIds(_data.entries);
        for (final e in batch) {
          if (e.createdBy != actingUserId) throw const RuleException(RuleViolation.notYourEntry);
          final violation = checkCanUndo(entry: e, workerId: e.workerId, reversed: reversed, now: DateTime.now());
          if (violation != null) throw RuleException(violation);
        }
        _data.entries.addAll(batch.map(_reversalOf));
        notifyListeners();
      });

  @override
  Future<void> undoEntry({required String entryId, required String workerId}) => _respond(() {
        final entry = _entry(entryId);
        if (entry == null) throw const RuleException(RuleViolation.notFound);
        final violation = checkCanUndo(
          entry: entry,
          workerId: workerId,
          reversed: reversedIds(_data.entries),
          now: DateTime.now(),
        );
        if (violation != null) throw RuleException(violation);
        _data.entries.add(_reversalOf(entry));
        notifyListeners();
      });

  @override
  Future<EarningsData> workerEarnings({
    required String workerId,
    required DateRange period,
    String? jobId,
  }) =>
      _respond(() {
        final entries = _data.entries
            .where((e) =>
                e.workerId == workerId &&
                (jobId == null || e.jobId == jobId) &&
                period.contains(e.workDate))
            .toList();

        return EarningsData(
          totalCents: sumAmountCents(entries),
          totalUnits: sumUnits(entries),
          byProduct: _breakdown(entries, (e) => e.productId, (id) => _productOrNull(id)?.name ?? id),
          byJob: _breakdown(entries, (e) => e.jobId, (id) => _job(id)?.name ?? id),
          byDay: _byDay(period, entries),
        );
      });
}
