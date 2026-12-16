enum JobStatus { open, closed }

/// One product inside a job, with its target quantity.
class JobItem {
  const JobItem({required this.productId, required this.target});

  final String productId;
  final int target;
}

/// A job (order) created by an admin.
class Job {
  const Job({
    required this.id,
    required this.name,
    required this.startDate,
    required this.deadline,
    required this.status,
    required this.items,
    required this.workerIds,
    this.closedAt,
  });

  final String id;
  final String name;
  final DateTime startDate; // date only, local
  final DateTime deadline; // date only, local
  final JobStatus status;
  final DateTime? closedAt;
  final List<JobItem> items;

  /// Workers assigned to this job. Only they can log to it.
  final List<String> workerIds;

  bool get isOpen => status == JobStatus.open;

  /// Applies an edited draft, keeping id, status and closing date.
  Job withDraft(JobDraft draft) => Job(
        id: id,
        name: draft.name.trim(),
        startDate: draft.startDate,
        deadline: draft.deadline,
        status: status,
        closedAt: closedAt,
        items: draft.items,
        workerIds: draft.workerIds,
      );

  Job withStatus(JobStatus newStatus, {DateTime? closedAt}) => Job(
        id: id,
        name: name,
        startDate: startDate,
        deadline: deadline,
        status: newStatus,
        closedAt: newStatus == JobStatus.closed ? closedAt : null,
        items: items,
        workerIds: workerIds,
      );
}

/// What the admin fills in when creating or editing a job.
class JobDraft {
  const JobDraft({
    required this.name,
    required this.startDate,
    required this.deadline,
    required this.items,
    required this.workerIds,
  });

  final String name;
  final DateTime startDate;
  final DateTime deadline;
  final List<JobItem> items;
  final List<String> workerIds;
}
