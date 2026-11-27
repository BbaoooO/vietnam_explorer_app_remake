import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppCurrency { vnd, usd }

/// Cài đặt toàn app: Dark Mode, đơn vị tiền tệ, thông báo.
class AppSettings extends ChangeNotifier {
  /// Tỷ giá cố định dùng để quy đổi. Đổi số này nếu muốn.
  static const double vndPerUsd = 25000;

  ThemeMode _themeMode = ThemeMode.light;
  AppCurrency _currency = AppCurrency.vnd;
  bool _notifications = true;

  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;
  AppCurrency get currency => _currency;
  bool get notifications => _notifications;
  String get currencyCode => _currency == AppCurrency.vnd ? 'VND' : 'USD';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _themeMode =
        (prefs.getBool('dark_mode') ?? false) ? ThemeMode.dark : ThemeMode.light;
    _currency = prefs.getString('currency') == 'usd'
        ? AppCurrency.usd
        : AppCurrency.vnd;
    _notifications = prefs.getBool('notifications') ?? true;
  }

  Future<void> setDarkMode(bool value) async {
    _themeMode = value ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    (await SharedPreferences.getInstance()).setBool('dark_mode', value);
  }

  Future<void> setCurrency(AppCurrency value) async {
    _currency = value;
    notifyListeners();
    (await SharedPreferences.getInstance())
        .setString('currency', value == AppCurrency.usd ? 'usd' : 'vnd');
  }

  Future<void> setNotifications(bool value) async {
    _notifications = value;
    notifyListeners();
    (await SharedPreferences.getInstance()).setBool('notifications', value);
  }

  // ---- Quy đổi tiền. Trong database luôn lưu VND ----

  /// VND -> số hiển thị trong ô nhập (USD có 2 số lẻ).
  String toInputText(int? vnd) {
    if (vnd == null) return '';
    if (_currency == AppCurrency.vnd) return vnd.toString();
    final usd = vnd / vndPerUsd;
    return usd == usd.roundToDouble()
        ? usd.toStringAsFixed(0)
        : usd.toStringAsFixed(2);
  }

  /// Chuỗi người dùng nhập -> VND. Trả về null nếu rỗng hoặc sai.
  int? parseToVnd(String text) {
    final value = text.trim().replaceAll(',', '.');
    if (value.isEmpty) return null;
    if (_currency == AppCurrency.vnd) return int.tryParse(value);
    final usd = double.tryParse(value);
    return usd == null ? null : (usd * vndPerUsd).round();
  }

  bool isValidInput(String text) {
    final value = text.trim().replaceAll(',', '.');
    if (value.isEmpty) return true;
    if (_currency == AppCurrency.vnd) {
      final n = int.tryParse(value);
      return n != null && n >= 0;
    }
    final n = double.tryParse(value);
    return n != null && n >= 0;
  }

  /// Hiển thị số tiền VND theo đơn vị đang chọn.
  String format(int vnd) {
    if (_currency == AppCurrency.usd) {
      return '\$${(vnd / vndPerUsd).toStringAsFixed(2)}';
    }
    final digits = vnd.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
    return '$digits ₫';
  }
}
