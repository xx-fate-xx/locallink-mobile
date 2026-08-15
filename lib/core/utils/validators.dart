import '../constants/app_constants.dart';

/// Класс с валидаторами для форм
class Validators {
  Validators._();

  /// Валидация email
  static String? email(String? value) {
    if (value == null || value.isEmpty) {
      return 'Email обязателен';
    }

    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );

    if (!emailRegex.hasMatch(value)) {
      return 'Введите корректный email';
    }

    return null;
  }

  /// Валидация пароля
  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Пароль обязателен';
    }

    if (value.length < AppConstants.minPasswordLength) {
      return 'Пароль должен содержать минимум ${AppConstants.minPasswordLength} символов';
    }

    if (value.length > AppConstants.maxPasswordLength) {
      return 'Пароль слишком длинный';
    }

    // Проверка на наличие цифр
    if (!value.contains(RegExp(r'[0-9]'))) {
      return 'Пароль должен содержать хотя бы одну цифру';
    }

    // Проверка на наличие букв
    if (!value.contains(RegExp(r'[a-zA-Z]'))) {
      return 'Пароль должен содержать хотя бы одну букву';
    }

    return null;
  }

  /// Валидация подтверждения пароля
  static String? confirmPassword(String? value, String? password) {
    if (value == null || value.isEmpty) {
      return 'Подтвердите пароль';
    }

    if (value != password) {
      return 'Пароли не совпадают';
    }

    return null;
  }

  /// Валидация имени пользователя
  static String? username(String? value) {
    if (value == null || value.isEmpty) {
      return 'Имя пользователя обязательно';
    }

    if (value.length < AppConstants.minUsernameLength) {
      return 'Имя должно содержать минимум ${AppConstants.minUsernameLength} символа';
    }

    if (value.length > AppConstants.maxUsernameLength) {
      return 'Имя слишком длинное';
    }

    final usernameRegex = RegExp(r'^[a-zA-Z0-9_]+$');
    if (!usernameRegex.hasMatch(value)) {
      return 'Имя может содержать только буквы, цифры и подчеркивание';
    }

    return null;
  }

  /// Валидация имени (ФИО)
  static String? name(String? value) {
    if (value == null || value.isEmpty) {
      return 'Имя обязательно';
    }

    if (value.length < 2) {
      return 'Имя слишком короткое';
    }

    if (value.length > 50) {
      return 'Имя слишком длинное';
    }

    return null;
  }

  /// Валидация номера телефона
  static String? phone(String? value) {
    if (value == null || value.isEmpty) {
      return 'Номер телефона обязателен';
    }

    // Удаляем все символы кроме цифр
    final digitsOnly = value.replaceAll(RegExp(r'\D'), '');

    if (digitsOnly.length < 9 || digitsOnly.length > 15) {
      return 'Некорректный номер телефона';
    }

    return null;
  }

  /// Валидация обязательного поля
  static String? required(String? value, {String? fieldName}) {
    if (value == null || value.trim().isEmpty) {
      return '${fieldName ?? 'Поле'} обязательно';
    }
    return null;
  }

  /// Валидация минимальной длины
  static String? minLength(String? value, int min, {String? fieldName}) {
    if (value == null || value.isEmpty) {
      return null; // Используй required для проверки на пустоту
    }

    if (value.length < min) {
      return '${fieldName ?? 'Поле'} должно содержать минимум $min символов';
    }

    return null;
  }

  /// Валидация максимальной длины
  static String? maxLength(String? value, int max, {String? fieldName}) {
    if (value == null || value.isEmpty) {
      return null;
    }

    if (value.length > max) {
      return '${fieldName ?? 'Поле'} не должно превышать $max символов';
    }

    return null;
  }

  /// Валидация цены
  static String? price(String? value) {
    if (value == null || value.isEmpty) {
      return 'Цена обязательна';
    }

    final price = double.tryParse(value);
    if (price == null) {
      return 'Введите корректную цену';
    }

    if (price < 0) {
      return 'Цена не может быть отрицательной';
    }

    return null;
  }

  /// Валидация URL
  static String? url(String? value) {
    if (value == null || value.isEmpty) {
      return null;
    }

    final urlRegex = RegExp(
      r'^https?:\/\/(www\.)?[-a-zA-Z0-9@:%._\+~#=]{1,256}\.[a-zA-Z0-9()]{1,6}\b([-a-zA-Z0-9()@:%_\+.~#?&//=]*)$',
    );

    if (!urlRegex.hasMatch(value)) {
      return 'Введите корректный URL';
    }

    return null;
  }

  /// Валидация числа
  static String? number(String? value, {String? fieldName}) {
    if (value == null || value.isEmpty) {
      return null;
    }

    if (double.tryParse(value) == null) {
      return '${fieldName ?? 'Поле'} должно быть числом';
    }

    return null;
  }

  /// Валидация целого числа
  static String? integer(String? value, {String? fieldName}) {
    if (value == null || value.isEmpty) {
      return null;
    }

    if (int.tryParse(value) == null) {
      return '${fieldName ?? 'Поле'} должно быть целым числом';
    }

    return null;
  }

  /// Комбинирование нескольких валидаторов
  static String? combine(
    String? value,
    List<String? Function(String?)> validators,
  ) {
    for (final validator in validators) {
      final error = validator(value);
      if (error != null) return error;
    }
    return null;
  }
}
