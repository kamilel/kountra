enum Role { worker, admin }

/// A user of the app: a worker or an admin.
class Person {
  const Person({
    required this.id,
    required this.fullName,
    required this.username,
    required this.role,
    required this.phone,
    this.active = true,
  });

  final String id;
  final String fullName;
  final String username;
  final Role role;
  final String phone;

  /// People are deactivated, never deleted, so their history stays.
  final bool active;

  String get firstName => fullName.split(' ').first;

  String get initials {
    final parts = fullName.split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Person copyWith({String? fullName, String? username, Role? role, String? phone, bool? active}) => Person(
        id: id,
        fullName: fullName ?? this.fullName,
        username: username ?? this.username,
        role: role ?? this.role,
        phone: phone ?? this.phone,
        active: active ?? this.active,
      );
}

/// What the admin fills in when creating or editing a person.
class PersonDraft {
  const PersonDraft({
    required this.fullName,
    required this.username,
    required this.phone,
    required this.role,
    this.pin,
  });

  final String fullName;
  final String username;
  final String phone;
  final Role role;

  /// Required when creating; when editing, null or empty keeps the old PIN.
  final String? pin;
}
