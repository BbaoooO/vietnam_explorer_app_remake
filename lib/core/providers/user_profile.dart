import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nguồn DUY NHẤT cho tên + ảnh đại diện. Profile, Passport và Discover
/// cùng đọc từ đây nên luôn đồng bộ.
class UserProfileController extends ChangeNotifier {
  UserProfileController(this.uid);

  final String uid;

  static const defaultName = 'Master Explorer';
  static const defaultAvatarUrl =
      'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=500';

  String _displayName = defaultName;
  String? _avatarPath; // ảnh chọn từ máy / chụp
  String? _avatarUrl; // ảnh preset (URL)
  bool _disposed = false;

  String get displayName => _displayName;

  ImageProvider get avatar {
    final path = _avatarPath;
    if (path != null && File(path).existsSync()) return FileImage(File(path));
    return NetworkImage(_avatarUrl ?? defaultAvatarUrl);
  }

  String get _nameKey => 'profile_name_$uid';
  String get _pathKey => 'profile_avatar_path_$uid';
  String get _urlKey => 'profile_avatar_url_$uid';

  Future<void> load() async {
    final user = FirebaseAuth.instance.currentUser;
    final prefs = await SharedPreferences.getInstance();
    final firebaseName = user?.displayName?.trim();
    _displayName = prefs.getString(_nameKey) ??
        (firebaseName != null && firebaseName.isNotEmpty
            ? firebaseName
            : defaultName);
    _avatarPath = prefs.getString(_pathKey);
    _avatarUrl = prefs.getString(_urlKey) ?? user?.photoURL;
    if (!_disposed) notifyListeners();
  }

  Future<void> setDisplayName(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    _displayName = clean;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, clean);
    try {
      await FirebaseAuth.instance.currentUser?.updateDisplayName(clean);
    } catch (_) {
      // Đã lưu local, Firebase lỗi mạng thì bỏ qua.
    }
  }

  Future<void> setAvatarUrl(String url) async {
    _avatarUrl = url;
    _avatarPath = null;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_urlKey, url);
    await prefs.remove(_pathKey);
    try {
      await FirebaseAuth.instance.currentUser?.updatePhotoURL(url);
    } catch (_) {}
  }

  /// Chọn ảnh từ thư viện hoặc camera, copy vào thư mục của app để dùng lâu dài.
  /// Trả về false nếu người dùng huỷ.
  Future<bool> pickAvatar(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (picked == null) return false;
    final dir = await getApplicationDocumentsDirectory();
    final target =
        '${dir.path}/avatar_${uid}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(picked.path).copy(target);
    final old = _avatarPath;
    _avatarPath = target;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pathKey, target);
    if (old != null) {
      try {
        await File(old).delete();
      } catch (_) {}
    }
    return true;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
