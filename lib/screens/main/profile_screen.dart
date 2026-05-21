import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../models/user.dart';
import 'home_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});  // ✅ const

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? _avatarPath;
  TextEditingController? _loginController;
  TextEditingController? _descriptionController;
  DateTime? _registrationDate;  // ✅ DateTime? вместо String
  String _locale = 'ru';

  @override
  void initState() {
    super.initState();
    _loadLocaleAndProfile();
  }

  @override
  void dispose() {
    _loginController?.dispose();
    _descriptionController?.dispose();
    super.dispose();
  }

  Future<void> _loadLocaleAndProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final locale = prefs.getString('app_locale') ?? 'ru';
    if (mounted) {
      setState(() {
        _locale = locale;
      });
    }
    await _loadProfile();
    // ❌ Удалён вызов _loadFriendsCount() — метод getFriends() удалён из AuthProvider
  }

  Future<void> _loadProfile() async {
    final userId = await context.read<AuthProvider>().getCurrentUserId();
    if (userId == null) return;

    final user = await context.read<AuthProvider>().getUserById(userId);
    if (user != null && mounted) {
      setState(() {
        _loginController = TextEditingController(text: user.login);
        _descriptionController = TextEditingController(text: user.description ?? '');
        _registrationDate = user.createdAt;  // ✅ Сохраняем как DateTime
      });
    }

    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString('user_avatar_$userId');
    if (mounted) {
      setState(() {
        _avatarPath = path;
      });
    }
  }

  // ✅ Принимает DateTime? вместо String
  String _formatDateTime(DateTime? date) {
    if (date == null) return _getText('неизвестно', 'unknown');
    final months = _locale == 'ru'
        ? ['янв', 'фев', 'мар', 'апр', 'май', 'июн', 'июл', 'авг', 'сен', 'окт', 'ноя', 'дек']
        : ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
    final month = months[date.month - 1];
    return '${date.day} $month ${date.year}';
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    final userId = await context.read<AuthProvider>().getCurrentUserId();
    if (userId == null) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_avatar_$userId', picked.path);

    if (mounted) {
      setState(() {
        _avatarPath = picked.path;
      });
    }
  }

  Future<void> _saveDescription() async {
    final userId = await context.read<AuthProvider>().getCurrentUserId();
    if (userId == null) return;

    final newDescription = _descriptionController?.text.trim() ?? '';

    // ✅ Создаём User с опциональным паролем (пустая строка = не менять)
    final user = User(
      id: userId,
      login: _loginController?.text ?? '',
      password: '',  // ✅ Пустой = не обновлять пароль
      description: newDescription,
    );

    await context.read<AuthProvider>().updateUser(user);
    await _loadProfile();
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_getText('Описание сохранено', 'Description saved'))),
      );
    }
  }

  String _getText(String ru, String en) {
    return _locale == 'ru' ? ru : en;
  }

  @override
  Widget build(BuildContext context) {
    // ✅ Проверка на загрузку контроллеров
    if (_loginController == null || _descriptionController == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(builder: (_) => const HomeScreen()),
              (route) => false,
            );
          },
        ),
        title: Text(_getText('Профиль', 'Profile'), style: const TextStyle(color: Colors.white)),
        backgroundColor: theme.colorScheme.primary,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Stack(
              alignment: Alignment.bottomRight,
              children: [
                CircleAvatar(
                  radius: 60,
                  backgroundColor: theme.colorScheme.primary.withOpacity(0.2),
                  backgroundImage: _avatarPath != null ? FileImage(File(_avatarPath!)) : null,
                  child: _avatarPath == null
                      ? Icon(Icons.person, size: 60, color: theme.colorScheme.primary)
                      : null,
                ),
                Positioned(
                  bottom: 4,
                  right: 4,
                  child: Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(Icons.edit, size: 16, color: Colors.white),
                      onPressed: _pickImage,
                      splashRadius: 18,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            Text(
              _loginController!.text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _getText('Зарегистрирован(а): ', 'Registered: ') + _formatDateTime(_registrationDate),
                style: TextStyle(color: theme.hintColor, fontSize: 13),
              ),
            ),

            const SizedBox(height: 24),

            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _getText('Описание', 'Description'),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: Icon(Icons.edit, color: theme.colorScheme.primary),
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: Text(_getText('Редактировать описание', 'Edit Description')),
                                content: TextField(
                                  controller: _descriptionController,
                                  maxLines: 5,
                                  decoration: InputDecoration(
                                    hintText: _getText('Введите ваше описание...', 'Enter your description...'),
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: Text(_getText('Отмена', 'Cancel')),
                                  ),
                                  ElevatedButton(
                                    onPressed: () {
                                      Navigator.pop(context);
                                      _saveDescription();
                                    },
                                    child: Text(_getText('Сохранить', 'Save')),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _descriptionController!.text.isNotEmpty
                          ? _descriptionController!.text
                          : _getText('Нет описания', 'No description'),
                      style: TextStyle(color: theme.textTheme.bodyMedium?.color),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // ❌ Удалён блок с друзьями (getFriends() не существует)
          ],
        ),
      ),
    );
  }
}