/// One registered user (a row in the users table).
/// The password is never stored, only its bcrypt hash.
class User {
  final int? id; // null until the database gives it an id
  final String name;
  final String email;
  final String passwordHash;
  final DateTime createdAt;

  const User({
    this.id,
    required this.name,
    required this.email,
    required this.passwordHash,
    required this.createdAt,
  });

  /// Turns a user into a row for the users table.
  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id, // no id = let SQLite create one
      'name': name,
      'email': email,
      'password_hash': passwordHash,
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Builds a user from a row of the users table.
  factory User.fromMap(Map<String, Object?> map) {
    return User(
      id: map['id'] as int?,
      name: map['name'] as String,
      email: map['email'] as String,
      passwordHash: map['password_hash'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
