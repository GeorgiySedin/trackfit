class User {
  final int? id;
  final String login;
  final String? password;  // ✅ Сделано nullable — не требуется при обновлении профиля
  final String? name;
  final String? email;
  final String level;
  final String preferredActivity;
  final String? description;
  final DateTime? createdAt;

  User({
    this.id,
    required this.login,
    this.password,  // ✅ Не required
    this.name,
    this.email,
    this.level = 'beginner',
    this.preferredActivity = 'running',
    this.description,
    this.createdAt,
  });

  Map<String, dynamic> toMap({bool forInsert = false}) {
    final data = <String, dynamic>{
      'login': login,
      'name': name,
      'email': email,
      'level': level,
      'preferred_activity': preferredActivity,
      'description': description,
    };
    
    // created_at устанавливается сервером при INSERT
    if (!forInsert && createdAt != null) {
      data['created_at'] = createdAt?.toIso8601String();
    }
    
    // Пароль передаём только если он задан и не пустой
    if (password != null && password!.isNotEmpty) {
      data['password'] = password;
    }
    
    if (id != null) data['id'] = id;
    
    return data;
  }

  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'] as int?,
      login: map['login'] as String? ?? '',
      password: map['password'] as String?,  // ✅ Может быть null
      name: map['name'] as String?,
      email: map['email'] as String?,
      level: map['level'] as String? ?? 'beginner',
      preferredActivity: map['preferred_activity'] as String? ?? 'running',
      description: map['description'] as String?,
      createdAt: map['created_at'] != null 
          ? DateTime.tryParse(map['created_at'].toString()) 
          : null,
    );
  }

  factory User.forRegistration({
    required String login,
    required String password,
    String? name,
    String? email,
    String level = 'beginner',
    String preferredActivity = 'running',
    String? description,
  }) {
    return User(
      login: login,
      password: password,
      name: name,
      email: email,
      level: level,
      preferredActivity: preferredActivity,
      description: description,
    );
  }
}