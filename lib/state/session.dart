import 'package:flutter/foundation.dart';

import 'package:production_tracker/data/repository.dart';
import 'package:production_tracker/models/person.dart';

/// Who is signed in. The router listens to this: signing in or out
/// automatically moves the user to the right screen.
///
/// The repository does the real work (Supabase Auth, or the demo PINs).
class Session extends ChangeNotifier {
  Session(this._repository);

  final Repository _repository;
  Person? _currentUser;

  Person? get currentUser => _currentUser;

  /// Returns true if the sign-in worked.
  Future<bool> signIn(String username, String pin) async {
    final person = await _repository.signIn(username, pin);
    if (person == null) return false;
    _currentUser = person;
    notifyListeners();
    return true;
  }

  /// On app start: signs back in whoever was signed in last time.
  Future<void> restore() async {
    final person = await _repository.restoreSession();
    if (person == null) return;
    _currentUser = person;
    notifyListeners();
  }

  /// Refreshes the signed-in person's details after they were edited.
  void updateCurrentUser(Person person) {
    if (_currentUser?.id != person.id) return;
    _currentUser = person;
    notifyListeners();
  }

  Future<void> signOut() async {
    _currentUser = null;
    notifyListeners();
    await _repository.signOut();
  }
}
