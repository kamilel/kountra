part of 'calculation_engine.dart';

/// Admin screens: workers and people.
mixin _PeopleEngine on _EngineBase, _EngineViews {
  /// Latest day the person logged work for (ignoring undone entries).
  DateTime? _lastWorkDate(String personId) {
    final days = visibleEntries(_personEntries(personId)).map((e) => e.workDate).toList()..sort();
    return days.isEmpty ? null : days.last;
  }

  // =====================================================================
  // Admin: people
  // =====================================================================

  @override
  Future<List<WorkerRow>> adminWorkers() => _respond(() {
        final now = DateTime.now();
        final rows = [
          for (final person in _data.people)
            WorkerRow(
              person: person,
              openJobCount: _assignedJobs(person.id).where((j) => j.isOpen).length,
              unitsThisMonth: sumUnits(
                _personEntries(person.id).where((e) => isSameMonth(e.workDate, now)),
              ),
              earnedThisMonthCents: sumAmountCents(
                _personEntries(person.id).where((e) => isSameMonth(e.workDate, now)),
              ),
              pace: _pace(person.id),
              lastWorkDate: _lastWorkDate(person.id),
            ),
        ]..sort((a, b) => a.person.fullName.compareTo(b.person.fullName));
        return rows;
      });

  @override
  Future<WorkerAdminDetail?> workerAdminDetail(String personId) => _respond<WorkerAdminDetail?>(() {
        final person = _person(personId);
        if (person == null) return null;
        return WorkerAdminDetail(
          person: person,
          jobs: _split(_assignedJobs(personId), (j) => _workerCard(j, personId)),
          pace: _pace(personId),
        );
      });

  void _checkPerson(PersonDraft draft, {String? exceptId, required bool pinRequired}) {
    final nameError = validateName(draft.fullName);
    if (nameError != null) throw RuleException(nameError);
    final usernameError = validateUsername(draft.username);
    if (usernameError != null) throw RuleException(usernameError);
    final username = draft.username.trim().toLowerCase();
    if (_data.people.any((p) => p.id != exceptId && p.username == username)) {
      throw const RuleException(RuleViolation.usernameTaken);
    }
    final pin = draft.pin?.trim() ?? '';
    if (pinRequired || pin.isNotEmpty) {
      final pinError = validatePin(pin);
      if (pinError != null) throw RuleException(pinError);
    }
  }

  @override
  Future<String> createPerson(PersonDraft draft) => _respond(() {
        _checkPerson(draft, pinRequired: true);
        final person = Person(
          id: newId(),
          fullName: draft.fullName.trim(),
          username: draft.username.trim().toLowerCase(),
          role: draft.role,
          phone: draft.phone.trim(),
        );
        _data.people.add(person);
        _data.pins[person.id] = draft.pin!.trim();
        notifyListeners();
        return person.id;
      });

  @override
  Future<void> updatePerson(String personId, PersonDraft draft, {required String actingAdminId}) =>
      _respond(() {
        final person = _person(personId);
        if (person == null) throw const RuleException(RuleViolation.notFound);
        _checkPerson(draft, exceptId: personId, pinRequired: false);
        if (personId == actingAdminId && draft.role != person.role) {
          throw const RuleException(RuleViolation.cannotChangeSelf);
        }
        _replace(
          _data.people,
          (p) => p.id == personId,
          person.copyWith(
            fullName: draft.fullName.trim(),
            username: draft.username.trim().toLowerCase(),
            phone: draft.phone.trim(),
            role: draft.role,
          ),
        );
        final pin = draft.pin?.trim() ?? '';
        if (pin.isNotEmpty) _data.pins[personId] = pin;
        notifyListeners();
      });

  @override
  Future<void> setPersonActive(String personId, {required bool active, required String actingAdminId}) =>
      _respond(() {
        final person = _person(personId);
        if (person == null) throw const RuleException(RuleViolation.notFound);
        if (personId == actingAdminId && !active) throw const RuleException(RuleViolation.cannotChangeSelf);
        _replace(_data.people, (p) => p.id == personId, person.copyWith(active: active));
        notifyListeners();
      });
}
