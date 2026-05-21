// lib/utils/app_localization.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLocalizations {
  final BuildContext context;

  AppLocalizations(this.context);

  static AppLocalizations of(BuildContext context) {
    return AppLocalizations(context);
  }

  Future<String> get(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final locale = prefs.getString('app_locale') ?? 'ru';

    final Map<String, Map<String, String>> _localizedValues = {
      'ru': {
        'home_title': 'Главная',
        'home_no_routes': 'Нет сохранённых маршрутов',
        'home_create_first': 'Нажмите "+" чтобы создать первый маршрут',
        'route_delete': 'Удалить',
        'route_delete_confirm': 'Маршрут будет удалён без возможности восстановления.',
        'route_delete_title': 'Удалить маршрут?',
        'cancel': 'Отмена',
        'delete': 'Удалить',
        'like': 'Нравится',
        'comment': 'Комментарий',
        'search_routes': 'Поиск маршрутов...',
        'notifications': 'Уведомления (в разработке)',
        'settings': 'Настройки',
        'logout': 'Выйти из аккаунта',
        'logout_confirm': 'Вы уверены, что хотите выйти?',
        'theme': 'Тёмная тема',
        'language': 'Язык',
        'data': 'Данные',
        'clear_routes': 'Очистить маршруты',
        'account': 'Аккаунт',
        'about': 'О приложении',
        'version': 'Версия',
        'app_name': 'TrackFit',
      },
      'en': {
        'home_title': 'Home',
        'home_no_routes': 'No saved routes',
        'home_create_first': 'Press "+" to create your first route',
        'route_delete': 'Delete',
        'route_delete_confirm': 'The route will be deleted permanently.',
        'route_delete_title': 'Delete route?',
        'cancel': 'Cancel',
        'delete': 'Delete',
        'like': 'Like',
        'comment': 'Comment',
        'search_routes': 'Search routes...',
        'notifications': 'Notifications (in development)',
        'settings': 'Settings',
        'logout': 'Log out',
        'logout_confirm': 'Are you sure you want to log out?',
        'theme': 'Dark theme',
        'language': 'Language',
        'data': 'Data',
        'clear_routes': 'Clear routes',
        'account': 'Account',
        'about': 'About',
        'version': 'Version',
        'app_name': 'TrackFit',
      },
    };

    return _localizedValues[locale]?[key] ?? key;
  }
}