import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/app_nav.dart';
import '../../core/explorer_app_bar.dart';
import '../../core/models/travel_records.dart';
import '../../core/providers/app_settings.dart';
import '../../core/providers/travel_data.dart';
import '../../core/providers/user_profile.dart';
import '../../theme/app_theme.dart';
import '../booking/my_tickets_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color primaryColor = Color(0xFF0F4C3A);
  static const Color secondaryColor = Color(0xFFF2B705);
  static const Color bgColor = Color(0xFFF7F8FA);

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade600 : primaryColor,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // --- 1. AVATAR PICKER SHEET (thư viện / camera / ảnh có sẵn) ---
  Future<void> _pickAvatar(
    BuildContext sheetContext,
    UserProfileController profile,
    ImageSource source,
  ) async {
    Navigator.pop(sheetContext);
    try {
      final changed = await profile.pickAvatar(source);
      if (changed && mounted) _showMessage('Profile photo updated!');
    } catch (_) {
      if (mounted) {
        _showMessage(
          'Could not open the ${source == ImageSource.camera ? 'camera' : 'gallery'}. Please check app permissions.',
          isError: true,
        );
      }
    }
  }

  void _showAvatarPickerSheet() {
    final profile = context.read<UserProfileController>();
    final List<String> presetAvatars = [
      'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=500',
      'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=500',
      'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=500',
      'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=500',
      'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=500',
    ];

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Choose Profile Picture',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: sheetContext.brand,
                    fontFamily: 'Be Vietnam Pro',
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Choose from gallery'),
                  onTap: () => _pickAvatar(sheetContext, profile, ImageSource.gallery),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Take a photo'),
                  onTap: () => _pickAvatar(sheetContext, profile, ImageSource.camera),
                ),
                const Divider(),
                const SizedBox(height: 8),
                const Text('Or pick a preset'),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: presetAvatars.map((url) {
                    return GestureDetector(
                      onTap: () async {
                        Navigator.pop(sheetContext);
                        await profile.setAvatarUrl(url);
                        if (mounted) _showMessage('Profile photo updated!');
                      },
                      child: CircleAvatar(
                        radius: 28,
                        backgroundImage: NetworkImage(url),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- 2. PERSONAL DETAILS SHEET ---
  void _showPersonalDetailsSheet() {
    final user = FirebaseAuth.instance.currentUser;
    final profile = context.read<UserProfileController>();
    final nameController = TextEditingController(text: profile.displayName);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            top: 24,
            left: 24,
            right: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Personal Details',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: context.brand,
                      fontFamily: 'Be Vietnam Pro',
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Display Name',
                  prefixIcon: Icon(Icons.person_outline, color: context.brand),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Email Address',
                  prefixIcon: Icon(Icons.email_outlined, color: context.brand),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  user?.email ?? 'N/A',
                  style: const TextStyle(fontSize: 15),
                ),
              ),
              const SizedBox(height: 16),
              InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Account User ID',
                  prefixIcon: Icon(Icons.fingerprint, color: context.brand),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  user?.uid ?? 'Unknown',
                  style: const TextStyle(fontSize: 13, color: Colors.grey),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.lock_reset),
                  label: const Text('Change password'),
                  onPressed: () async {
                    final changed = await showDialog<bool>(
                      context: context,
                      builder: (_) => const _ChangePasswordDialog(),
                    );
                    if (changed == true && mounted) {
                      _showMessage('Password updated successfully!');
                    }
                  },
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () async {
                    final newName = nameController.text.trim();
                    if (newName.isNotEmpty) {
                      await profile.setDisplayName(newName);
                      if (context.mounted) Navigator.pop(context);
                      _showMessage('Personal details saved successfully!');
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: secondaryColor,
                    foregroundColor: primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Save Changes',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- 3. SAVED DESTINATIONS SHEET ---
  void _showSavedDestinationsSheet() {
    final data = context.read<TravelData>();
    final navigation = context.read<AppNav>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => ListenableBuilder(
        listenable: data,
        builder: (_, _) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * 0.65,
            child: Column(
              children: [
                Text('Saved (${data.favorites.length})', style: Theme.of(sheetContext).textTheme.titleLarge),
                if (data.canImportLegacyFavorites)
                  TextButton.icon(
                    onPressed: () => _importLegacyFavorites(sheetContext, data),
                    icon: const Icon(Icons.restore),
                    label: const Text('Import previously saved places'),
                  ),
                Expanded(
                  child: data.favorites.isEmpty
                      ? const Center(child: Text('You have no saved places yet.'))
                      : ListView(
                          children: [
                            for (final target in data.favorites)
                              ListTile(
                                leading: Icon(target.kind == CatalogKind.place
                                    ? Icons.place_outlined : Icons.map_outlined),
                                title: Text(data.title(target) ?? target.id),
                                onTap: () {
                                  Navigator.pop(sheetContext);
                                  navigation.openMap(target);
                                },
                                trailing: IconButton(
                                  tooltip: 'Remove from saved places',
                                  onPressed: () async {
                                    try {
                                      await data.setFavorite(target, false);
                                    } catch (_) {
                                      if (mounted) _showMessage('Could not remove the saved place.', isError: true);
                                    }
                                  },
                                  icon: const Icon(Icons.bookmark_remove_outlined),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _importLegacyFavorites(BuildContext context, TravelData data) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Import saved places?'),
        content: const Text('The previous version stored places on this device. Import this list only if it belongs to you. Places will be added to your current account.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Import')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await data.importLegacyFavorites();
      if (mounted) _showMessage('Saved places imported.');
    } catch (_) {
      if (mounted) _showMessage('Could not import your saved places.', isError: true);
    }
  }

  // --- 4. SETTINGS SHEET ---
  void _showSettingsSheet() {
    final settings = context.read<AppSettings>();
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: settings,
          builder: (context, _) {
            return Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: context.brand,
                          fontFamily: 'Be Vietnam Pro',
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text('Push Notifications'),
                    subtitle: const Text('Receive travel tips and trip updates'),
                    activeColor: secondaryColor,
                    value: settings.notifications,
                    onChanged: (val) => settings.setNotifications(val),
                  ),
                  SwitchListTile(
                    title: const Text('Dark Mode'),
                    subtitle: const Text('Switch app theme color mode'),
                    activeColor: secondaryColor,
                    value: settings.isDark,
                    onChanged: (val) => settings.setDarkMode(val),
                  ),
                  ListTile(
                    title: const Text('Currency'),
                    subtitle: const Text('Used for costs in Trip Planner'),
                    trailing: DropdownButton<AppCurrency>(
                      value: settings.currency,
                      underline: const SizedBox(),
                      items: const [
                        DropdownMenuItem(
                          value: AppCurrency.vnd,
                          child: Text('VND (₫)'),
                        ),
                        DropdownMenuItem(
                          value: AppCurrency.usd,
                          child: Text('USD (\$)'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) settings.setCurrency(val);
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- 5. HELP & SUPPORT SHEET ---
  void _showHelpSupportSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.6,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Help & Support',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: context.brand,
                      fontFamily: 'Be Vietnam Pro',
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      ExpansionTile(
                        title: Text('How do I add a new travel plan?'),
                        children: [
                          Padding(
                            padding: EdgeInsets.all(12.0),
                            child: Text(
                              'Create a trip in Trip Planner, then select Add activity.',
                              style: TextStyle(color: context.inkMuted),
                            ),
                          ),
                        ],
                      ),
                      ExpansionTile(
                        title: Text('How to collect passport stamps?'),
                        children: [
                          Padding(
                            padding: EdgeInsets.all(12.0),
                            child: Text(
                              'Open a place on the map and select Mark as visited to add a passport stamp.',
                              style: TextStyle(color: context.inkMuted),
                            ),
                          ),
                        ],
                      ),
                      ExpansionTile(
                        title: Text('Can I use Vietnam Explorer offline?'),
                        children: [
                          Padding(
                            padding: EdgeInsets.all(12.0),
                            child: Text(
                              'Your itinerary and saved places are available on this device. Maps and online photos may need an internet connection.',
                              style: TextStyle(color: context.inkMuted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _showMessage('Support email sent to support@vietnamexplorer.com');
                  },
                  icon: const Icon(Icons.mail_outline),
                  label: const Text('Contact Support Team'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- 6. LOGOUT DIALOG ---
  void _handleLogout() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Log Out'),
          content: const Text('Are you sure you want to log out of your account?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await FirebaseAuth.instance.signOut();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Log Out'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.pageBg,
      appBar: const ExplorerAppBar(),
      body: SingleChildScrollView(
        child: Column(
          children: [
            _buildProfileHeader(),
            const SizedBox(height: 20),
            _buildStatsSection(),
            const SizedBox(height: 24),
            _buildActionMenu(context),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader() {
    final user = FirebaseAuth.instance.currentUser;
    final profile = context.watch<UserProfileController>();
    final displayEmail = user?.email ?? 'Explorer';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 24, bottom: 32),
      decoration: BoxDecoration(
        color: context.surfaceBg,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.bottomRight,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: secondaryColor, width: 2),
                ),
                child: CircleAvatar(
                  radius: 54,
                  backgroundImage: profile.avatar,
                ),
              ),
              GestureDetector(
                onTap: _showAvatarPickerSheet,
                child: Container(
                  margin: const EdgeInsets.only(right: 4, bottom: 4),
                  padding: const EdgeInsets.all(8),
                  decoration: const BoxDecoration(
                    color: secondaryColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.camera_alt,
                      size: 16, color: context.brand),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            profile.displayName,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: context.brand,
              fontFamily: 'Be Vietnam Pro',
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              displayEmail,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: context.brand,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection() {
    final data = context.watch<TravelData>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _buildStatCard(
              icon: Icons.map,
              value: '${data.visitedAreas.length}',
              label: 'Areas',
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _buildStatCard(
              icon: Icons.verified,
              value: '${data.visits.length}',
              label: 'Passport stamps',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
      {required IconData icon, required String value, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: context.surfaceBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.hairline),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: secondaryColor, size: 28),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: context.brand,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  void _openMyTickets() {
    final data = context.read<TravelData>();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider.value(
        value: data,
        child: const MyTicketsScreen(),
      ),
    ));
  }

  Widget _buildActionMenu(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        decoration: BoxDecoration(
          color: context.surfaceBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: context.hairline),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            _buildMenuItem(context, Icons.person_outline, 'Personal Details',
                true, onTap: _showPersonalDetailsSheet),
            _buildMenuItem(context, Icons.favorite_border,
                'Saved Destinations', true, onTap: _showSavedDestinationsSheet),
            _buildMenuItem(context, Icons.confirmation_number_outlined, 'My Tickets',
                true, onTap: _openMyTickets),
            _buildMenuItem(context, Icons.settings_outlined, 'Settings', true,
                onTap: _showSettingsSheet),
            _buildMenuItem(context, Icons.help_outline, 'Help & Support', true,
                onTap: _showHelpSupportSheet),
            _buildMenuItem(context, Icons.logout, 'Log Out', false,
                isDestructive: true, onTap: _handleLogout),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem(
      BuildContext context, IconData icon, String title, bool hasDivider,
      {bool isDestructive = false, required VoidCallback onTap}) {
    final color = isDestructive ? Colors.red.shade400 : context.brand;

    return Column(
      children: [
        ListTile(
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDestructive
                  ? Colors.red.withValues(alpha: 0.1)
                  : primaryColor.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          title: Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: isDestructive ? Colors.red.shade400 : context.ink,
            ),
          ),
          trailing: isDestructive
              ? null
              : const Icon(Icons.arrow_forward_ios,
              size: 16, color: Colors.grey),
          onTap: onTap,
        ),
        if (hasDivider)
          Divider(
              height: 1,
              indent: 64,
              endIndent: 20,
              color: context.hairline),
      ],
    );
  }
}


class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String _message(String code) => switch (code) {
    'wrong-password' || 'invalid-credential' => 'Current password is incorrect.',
    'weak-password' => 'New password is too weak (at least 6 characters).',
    'requires-recent-login' => 'Please log out and log in again, then retry.',
    'network-request-failed' => 'No internet connection.',
    'too-many-requests' => 'Too many attempts. Try again later.',
    _ => 'Could not change password ($code).',
  };

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      setState(() => _error = 'This account has no email/password login.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Firebase yêu cầu xác thực lại bằng mật khẩu cũ trước khi đổi.
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: _current.text),
      );
      await user.updatePassword(_new.text);
      if (mounted) Navigator.pop(context, true);
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = _message(e.code));
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _field(String label) => InputDecoration(
    labelText: label,
    suffixIcon: IconButton(
      icon: Icon(_hide ? Icons.visibility_off : Icons.visibility),
      onPressed: () => setState(() => _hide = !_hide),
    ),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Change password'),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _current,
            obscureText: _hide,
            decoration: _field('Current password'),
            validator: (v) =>
                v == null || v.isEmpty ? 'Enter your current password' : null,
          ),
          TextFormField(
            controller: _new,
            obscureText: _hide,
            decoration: _field('New password'),
            validator: (v) => v == null || v.length < 6
                ? 'At least 6 characters'
                : (v == _current.text ? 'Must differ from current' : null),
          ),
          TextFormField(
            controller: _confirm,
            obscureText: _hide,
            decoration: _field('Confirm new password'),
            validator: (v) => v != _new.text ? 'Passwords do not match' : null,
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Update'),
      ),
    ],
  );
}
