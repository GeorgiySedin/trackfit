import 'dart:io';  // ✅ Для exit(0)
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../models/route.dart' as rm;

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _locale = 'ru';
  bool _isDarkMode = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final locale = prefs.getString('app_locale') ?? 'ru';
    final isDark = prefs.getBool('isDarkMode') ?? false;
    
    if (mounted) {
      setState(() {
        _locale = locale;
        _isDarkMode = isDark;
      });
    }
  }

  // ✅ Смена языка с предупреждением и выходом из приложения
  Future<void> _changeLocale(String newLocale) async {
    if (newLocale == _locale) return;  // Если тот же язык — ничего не делаем

    // Показываем предупреждение
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_getText('Подтвердите смену языка', 'Confirm language change')),
        content: Text(_getText(
          'Приложение будет закрыто. Запустите его снова, чтобы изменения вступили в силу.',
          'The app will close. Launch it again for changes to take effect.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_getText('Отмена', 'Cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Colors.white,
            ),
            child: Text(_getText('Продолжить', 'Continue')),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      // Сохраняем новый язык
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_locale', newLocale);
      
      // ✅ Выход из приложения (перезапуск при следующем запуске)
      exit(0);
    }
  }

  Future<void> _toggleTheme(bool value) async {
    context.read<ThemeProvider>().toggleTheme();
  }

  // Удаление всех маршрутов
  Future<void> _clearAllRoutes() async {
    final userId = await context.read<AuthProvider>().getCurrentUserId();
    if (userId == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_getText('Удалить все маршруты?', 'Delete all routes?')),
        content: Text(_getText(
          'Все ваши маршруты будут удалены без возможности восстановления.',
          'All your routes will be deleted permanently.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_getText('Отмена', 'Cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text(_getText('Удалить', 'Delete'), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      try {
        final routes = await context.read<AuthProvider>().getRoutesByUserId(userId);
        for (final route in routes) {
          if (route.id != null) {
            await context.read<AuthProvider>().deleteRoute(route.id!);
          }
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_getText('✅ Все маршруты удалены', '✅ All routes deleted'))),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Ошибка: $e')),
          );
        }
      }
    }
  }

  String _getText(String ru, String en) {
    return _locale == 'ru' ? ru : en;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_getText('Настройки', 'Settings')),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        children: [
          // 🌙 Переключатель темы
          SwitchListTile(
            title: Text(_getText('Тёмная тема', 'Dark theme')),
            subtitle: Text(_getText('Включить тёмный режим', 'Enable dark mode')),
            value: _isDarkMode,
            onChanged: _toggleTheme,
            secondary: const Icon(Icons.dark_mode),
          ),
          const Divider(),

          // 🌐 Выбор языка (с перезапуском)
          ListTile(
            title: Text(_getText('Язык приложения', 'App language')),
            subtitle: Text(_locale == 'ru' ? 'Русский' : 'English'),
            leading: const Icon(Icons.language),
            trailing: DropdownButton<String>(
              value: _locale,
              underline: const SizedBox(),
              items: const [
                DropdownMenuItem(value: 'ru', child: Text('Русский')),
                DropdownMenuItem(value: 'en', child: Text('English')),
              ],
              onChanged: (value) {
                if (value != null) {
                  _changeLocale(value);  // ✅ Вызываем с предупреждением и выходом
                }
              },
            ),
          ),
          const Divider(),

          // 🗑️ Очистка данных
          ListTile(
            title: Text(_getText('Удалить все маршруты', 'Delete all routes')),
            subtitle: Text(_getText('Очистить историю маршрутов', 'Clear route history')),
            leading: const Icon(Icons.delete_forever, color: Colors.red),
            textColor: Colors.red,
            onTap: _clearAllRoutes,
          ),
          const Divider(),

          // ℹ️ О приложении
          ListTile(
            title: Text(_getText('О приложении', 'About')),
            subtitle: const Text('TrackFit v1.0.0'),
            leading: const Icon(Icons.info_outline),
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text(_getText('О приложении', 'About')),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('TrackFit v1.0.0'),
                      const SizedBox(height: 8),
                      Text(_getText(
                        'Приложение для создания и отслеживания маршрутов тренировок.',
                        'App for creating and tracking workout routes.',
                      )),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(_getText('Закрыть', 'Close')),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}