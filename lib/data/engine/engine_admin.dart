part of 'calculation_engine.dart';

/// Admin screens: dashboard, jobs, job form, open/close and corrections.
mixin _AdminEngine on _EngineBase, _EngineViews {
  // =====================================================================
  // Admin: dashboard
  // =====================================================================

  @override
  Future<AdminDashboardData> adminDashboard({required DateRange period, String? jobId}) => _respond(() {
        final jobs = jobId == null ? _data.jobs : _data.jobs.where((j) => j.id == jobId).toList();
        final jobIds = jobs.map((j) => j.id).toSet();
        final inPeriod = _data.entries
            .where((e) => jobIds.contains(e.jobId) && period.contains(e.workDate))
            .toList();

        // Workers listed even with zero output, so the list stays stable:
        // everyone active (all jobs) or everyone assigned (one job).
        final listedWorkers = jobId == null
            ? _data.people.where((p) => p.active && p.role == Role.worker).map((p) => p.id)
            : jobs.expand((j) => j.workerIds);

        final openCards = jobs.where((j) => j.isOpen).map(_adminCard).toList()
          ..sort((a, b) => a.deadline.compareTo(b.deadline));

        final alerts = <AdminAlert>[];
        for (final personId in listedWorkers.toSet()) {
          final person = _person(personId);
          if (person == null || !person.active) continue;
          final pace = _pace(personId);
          if (pace.isDrop) {
            alerts.add(AdminAlert.paceDrop(
              workerId: personId,
              workerName: person.fullName,
              dropFraction: pace.dropFraction,
            ));
          }
        }
        for (final job in jobs.where((j) => j.isOpen)) {
          final produced = _produced(job.id);
          for (final item in job.items) {
            final over = (produced[item.productId] ?? 0) - item.target;
            if (over > 0) {
              alerts.add(AdminAlert.overTarget(
                jobId: job.id,
                jobName: job.name,
                productName: _product(item.productId).name,
                overBy: over,
              ));
            }
          }
        }

        return AdminDashboardData(
          unitsProduced: sumUnits(inPeriod),
          payoutCents: sumAmountCents(inPeriod),
          byDay: _byDay(period, inPeriod),
          workers: _breakdown(inPeriod, (e) => e.workerId, _personName, alwaysInclude: listedWorkers),
          openJobs: openCards.length,
          jobsAtRisk: openCards.where((c) => c.forecastStatus == ForecastStatus.atRisk).length,
          orderStatus: openCards,
          alerts: alerts,
        );
      });

  // =====================================================================
  // Admin: jobs
  // =====================================================================

  @override
  Future<JobsData> adminJobs() => _respond(() => _split(_data.jobs, _adminCard));

  @override
  Future<AdminJobDetail?> adminJobDetail({required String jobId, int entryLimit = 20}) =>
      _respond<AdminJobDetail?>(() {
        final job = _job(jobId);
        if (job == null) return null;

        final today = dateOnly(DateTime.now());
        final jobEntries = _jobEntries(jobId);
        final produced = _produced(jobId);
        final visible = visibleEntries(jobEntries)..sort(_newestWorkFirst);
        final seriesEnd = job.closedAt != null && job.closedAt!.isBefore(today) ? job.closedAt! : today;

        return AdminJobDetail(
          jobId: job.id,
          name: job.name,
          status: job.status,
          startDate: job.startDate,
          deadline: job.deadline,
          closedAt: job.closedAt,
          forecast: _forecast(job, jobEntries),
          series: progressSeries(
            items: job.items,
            rateCentsByProduct: _rates,
            entries: jobEntries,
            startDate: job.startDate,
            until: seriesEnd,
          ),
          products: [
            for (final item in job.items)
              ProductProgress(
                productId: item.productId,
                name: _product(item.productId).name,
                rateCents: _product(item.productId).rateCents,
                target: item.target,
                produced: produced[item.productId] ?? 0,
                mine: 0,
              ),
          ],
          workers: _breakdown(jobEntries, (e) => e.workerId, _personName, alwaysInclude: job.workerIds),
          totalUnits: sumUnits(jobEntries),
          totalPayoutCents: sumAmountCents(jobEntries),
          entries: [for (final e in visible.take(entryLimit)) _entryView(e, forAdmin: true)],
          hasMoreEntries: visible.length > entryLimit,
          entryCount: visible.length,
        );
      });

  @override
  Future<JobFormData> jobFormData({String? jobId}) => _respond(() {
        final job = jobId == null ? null : _job(jobId);
        if (jobId != null && job == null) throw const RuleException(RuleViolation.notFound);

        final inJob = job?.items.map((i) => i.productId).toSet() ?? <String>{};
        final assigned = job?.workerIds.toSet() ?? <String>{};
        return JobFormData(
          products: _data.products.where((p) => !p.archived || inJob.contains(p.id)).toList()
            ..sort((a, b) => a.name.compareTo(b.name)),
          workers: _data.people
              .where((p) => p.role == Role.worker && (p.active || assigned.contains(p.id)))
              .toList()
            ..sort((a, b) => a.fullName.compareTo(b.fullName)),
          existing: job == null
              ? null
              : JobDraft(
                  name: job.name,
                  startDate: job.startDate,
                  deadline: job.deadline,
                  items: job.items,
                  workerIds: job.workerIds,
                ),
          producedByProduct: job == null ? const {} : _produced(job.id),
        );
      });

  void _checkDraftReferences(JobDraft draft) {
    for (final item in draft.items) {
      if (_productOrNull(item.productId) == null) throw const RuleException(RuleViolation.notFound);
    }
    for (final id in draft.workerIds) {
      if (_person(id) == null) throw const RuleException(RuleViolation.notFound);
    }
  }

  @override
  Future<String> createJob(JobDraft draft) => _respond(() {
        final violation = validateJobDraft(draft);
        if (violation != null) throw RuleException(violation);
        _checkDraftReferences(draft);

        final job = Job(
          id: newId(),
          name: draft.name.trim(),
          startDate: dateOnly(draft.startDate),
          deadline: dateOnly(draft.deadline),
          status: JobStatus.open,
          items: draft.items,
          workerIds: draft.workerIds,
        );
        _data.jobs.add(job);
        notifyListeners();
        return job.id;
      });

  @override
  Future<void> updateJob(String jobId, JobDraft draft) => _respond(() {
        final job = _job(jobId);
        if (job == null) throw const RuleException(RuleViolation.notFound);
        final violation = validateJobDraft(draft, producedByProduct: _produced(jobId));
        if (violation != null) throw RuleException(violation);
        _checkDraftReferences(draft);

        _replace(_data.jobs, (j) => j.id == jobId, job.withDraft(draft));
        notifyListeners();
      });

  @override
  Future<void> setJobOpen(String jobId, {required bool open}) => _respond(() {
        final job = _job(jobId);
        if (job == null) throw const RuleException(RuleViolation.notFound);
        _replace(
          _data.jobs,
          (j) => j.id == jobId,
          job.withStatus(open ? JobStatus.open : JobStatus.closed, closedAt: dateOnly(DateTime.now())),
        );
        notifyListeners();
      });

  @override
  Future<void> correctEntry({required String entryId, required int newQuantity}) => _respond(() {
        if (newQuantity < 0) throw const RuleException(RuleViolation.invalidQuantity);
        if (newQuantity > maxUnitsPerEntry) throw const RuleException(RuleViolation.quantityTooLarge);

        final original = _entry(entryId);
        if (original == null) throw const RuleException(RuleViolation.notFound);
        if (original.reversesId != null || reversedIds(_data.entries).contains(original.id)) {
          throw const RuleException(RuleViolation.alreadyCorrected);
        }
        if (newQuantity == original.quantity) return;

        _data.entries.add(_reversalOf(original));
        if (newQuantity > 0) {
          _data.entries.add(LogEntry(
            id: newId(),
            jobId: original.jobId,
            productId: original.productId,
            workerId: original.workerId,
            quantity: newQuantity,
            rateCents: original.rateCents, // the original rate still applies
            loggedAt: original.loggedAt, // keeps its place in the list
            workDate: original.workDate,
            createdBy: original.createdBy,
            synced: true,
            editedFromId: original.id,
          ));
        }
        notifyListeners();
      });
}
