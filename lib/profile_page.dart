import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_page.dart';
import 'appointments_page.dart';
import 'login.dart';

// ---------------------------------------------------------------------------
// Light indigo theme palette — kept in sync with the other health pages.
// ---------------------------------------------------------------------------
const Color _pageBg = Color(0xFFF4F5FB);
const Color _cardWhite = Color(0xFFFFFFFF);
const Color _indigo = Color(0xFF3D5AF1);
const Color _indigoDeep = Color(0xFF2A38B0);
const Color _indigoSoft = Color(0xFFE8ECFE);
const Color _navy = Color(0xFF1F2544);
const Color _inkMuted = Color(0xFF8A90A6);

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late Future<DocumentSnapshot?> _profileFuture;
  Object? _lastError;
  bool _isSaving = false;
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    _profileFuture = _fetchProfile();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _notificationsEnabled = prefs.getBool('notificationsEnabled') ?? true;
    });
  }

  Future<DocumentSnapshot?> _fetchProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get()
          .timeout(const Duration(seconds: 10));
      _lastError = null;
      return doc;
    } catch (e, st) {
      _lastError = e;
      // Print the real cause to the console/devtools instead of swallowing it.
      debugPrint('ProfilePage: failed to load profile for uid=${user.uid} -> $e');
      debugPrint('$st');
      rethrow;
    }
  }

  void _retry() {
    setState(() {
      _profileFuture = _fetchProfile();
    });
  }

  // -------------------------------------------------------------------------
  // SETTINGS
  // -------------------------------------------------------------------------
  Future<void> _openSettingsSheet({
    required String fullName,
    required String contact,
    required String gender,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
                decoration: const BoxDecoration(
                  color: _cardWhite,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(top: 4, bottom: 12),
                        decoration: BoxDecoration(
                          color: _inkMuted.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: Text(
                        'Settings',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: _navy),
                      ),
                    ),
                    _settingsTile(
                      icon: Icons.edit_rounded,
                      color: _indigo,
                      title: 'Edit Profile',
                      subtitle: 'Update your name, phone and gender',
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _openEditSheet(
                          currentName: fullName,
                          currentContact: contact,
                          currentGender: gender,
                        );
                      },
                    ),
                    _settingsTile(
                      icon: Icons.lock_reset_rounded,
                      color: const Color(0xFFFF9F43),
                      title: 'Change Password',
                      subtitle: 'Send a password reset link to your email',
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _changePassword();
                      },
                    ),
                    // Notifications toggle
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: SwitchListTile(
                        contentPadding:
                        const EdgeInsets.symmetric(horizontal: 4),
                        activeColor: _indigo,
                        value: _notificationsEnabled,
                        onChanged: (val) async {
                          setSheetState(() => _notificationsEnabled = val);
                          setState(() => _notificationsEnabled = val);
                          final prefs =
                          await SharedPreferences.getInstance();
                          await prefs.setBool('notificationsEnabled', val);
                        },
                        secondary: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xFF4DB6AC)
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.notifications_rounded,
                              color: Color(0xFF4DB6AC), size: 18),
                        ),
                        title: const Text('Notifications',
                            style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: _navy)),
                        subtitle: const Text('Appointment & health reminders',
                            style: TextStyle(fontSize: 12, color: _inkMuted)),
                      ),
                    ),
                    _settingsTile(
                      icon: Icons.info_outline_rounded,
                      color: const Color(0xFF9575CD),
                      title: 'About & Privacy',
                      subtitle: 'App info and privacy policy',
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _showAbout();
                      },
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: Divider(height: 1),
                    ),
                    _settingsTile(
                      icon: Icons.logout_rounded,
                      color: const Color(0xFFFF4B6E),
                      title: 'Log Out',
                      subtitle: 'Sign out of your account',
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _logout();
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _settingsTile({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: _navy)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style:
                        const TextStyle(fontSize: 12, color: _inkMuted)),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios_rounded,
                  size: 14, color: _inkMuted.withValues(alpha: 0.6)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _changePassword() async {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    if (email == null || email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No email is linked to this account.')),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Change Password',
            style: TextStyle(color: _navy, fontWeight: FontWeight.w800)),
        content: Text(
          'We\'ll send a password reset link to:\n\n$email\n\nOpen the email to set a new password.',
          style: const TextStyle(color: _inkMuted, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel',
                style: TextStyle(color: _inkMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _indigo,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send Link',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: _indigo,
          content: Text('Reset link sent to $email'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send reset email: $e')),
      );
    }
  }

  void _showAbout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('About SmartHealth',
            style: TextStyle(color: _navy, fontWeight: FontWeight.w800)),
        content: const Text(
          'SmartHealth helps you track your heart rate, steps, sleep, '
              'hydration and appointments in one place.\n\n'
              'Your data is stored securely and never shared with third parties '
              'without your consent.\n\nVersion 1.0.0',
          style: TextStyle(color: _inkMuted, height: 1.45, fontSize: 13.5),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _indigo,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Log Out',
            style: TextStyle(color: _navy, fontWeight: FontWeight.w800)),
        content: const Text('Are you sure you want to sign out?',
            style: TextStyle(color: _inkMuted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel',
                style: TextStyle(color: _inkMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF4B6E),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log Out',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    await FirebaseAuth.instance.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
          (route) => false,
    );
  }

  Future<void> _openEditSheet({
    required String currentName,
    required String currentContact,
    required String currentGender,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final nameController =
    TextEditingController(text: currentName == 'User' ? '' : currentName);
    final contactController = TextEditingController(
        text: currentContact == 'Not provided' ? '' : currentContact);
    String selectedGender =
    ['Male', 'Female', 'Other'].contains(currentGender)
        ? currentGender
        : 'Male';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: _cardWhite,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Edit Profile',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _navy),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: nameController,
                      decoration: InputDecoration(
                        labelText: 'Full Name',
                        prefixIcon: const Icon(Icons.person_rounded,
                            color: _indigo),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _indigo),
                        ),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: contactController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'Phone Number',
                        prefixIcon:
                        const Icon(Icons.phone_rounded, color: _indigo),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _indigo),
                        ),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      value: selectedGender,
                      decoration: InputDecoration(
                        labelText: 'Gender',
                        prefixIcon:
                        const Icon(Icons.wc_rounded, color: _indigo),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: _indigo),
                        ),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'Male', child: Text('Male')),
                        DropdownMenuItem(
                            value: 'Female', child: Text('Female')),
                        DropdownMenuItem(value: 'Other', child: Text('Other')),
                      ],
                      onChanged: (val) =>
                          setSheetState(() => selectedGender = val!),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _indigo,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          elevation: 0,
                        ),
                        onPressed: _isSaving
                            ? null
                            : () async {
                          if (nameController.text.trim().isEmpty ||
                              contactController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content:
                                  Text('Please fill in all fields')),
                            );
                            return;
                          }
                          setSheetState(() => _isSaving = true);
                          try {
                            await FirebaseFirestore.instance
                                .collection('users')
                                .doc(user.uid)
                                .set({
                              'fullName': nameController.text.trim(),
                              'contact': contactController.text.trim(),
                              'gender': selectedGender,
                              'email': user.email ?? '',
                            }, SetOptions(merge: true));

                            if (!mounted) return;
                            Navigator.pop(sheetContext);
                            _retry();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Profile updated')),
                            );
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text('Could not save: $e')),
                            );
                          } finally {
                            setSheetState(() => _isSaving = false);
                          }
                        },
                        child: _isSaving
                            ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                            : const Text('Save',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: _pageBg,
      body: SafeArea(
        bottom: false,
        child: user == null
            ? _messageState(
          icon: Icons.person_off_rounded,
          message: 'No user is currently logged in.',
        )
            : RefreshIndicator(
          onRefresh: () async {
            _retry();
            await _profileFuture;
          },
          child: FutureBuilder<DocumentSnapshot?>(
            future: _profileFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return _loadingState();
              }

              if (snapshot.hasError) {
                return _messageState(
                  icon: Icons.wifi_off_rounded,
                  message: kDebugMode
                      ? 'Could not load your profile.\n\nDebug info: $_lastError'
                      : 'Could not load your profile.\nCheck your connection and try again.',
                  onRetry: _retry,
                );
              }

              final doc = snapshot.data;
              final rawData = doc?.data() as Map<String, dynamic>?;

              // Fall back to Firebase Auth fields if the Firestore
              // profile doc doesn't exist yet, instead of crashing.
              final fullName =
                  rawData?['fullName'] ?? user.displayName ?? 'User';
              final email = rawData?['email'] ?? user.email ?? '';
              final contact = rawData?['contact'] ?? 'Not provided';
              final gender = rawData?['gender'] ?? 'Not specified';

              return _profileContent(
                fullName: fullName,
                email: email,
                contact: contact,
                gender: gender,
              );
            },
          ),
        ),
      ),
      bottomNavigationBar: _bottomNav(context),
    );
  }

  Widget _loadingState() {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _BeatingHeart(),
                SizedBox(height: 16),
                Text(
                  'Loading your profile…',
                  style: TextStyle(color: _inkMuted, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _messageState({
    required IconData icon,
    required String message,
    VoidCallback? onRetry,
  }) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.7,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 48, color: _inkMuted.withValues(alpha: 0.6)),
                  const SizedBox(height: 14),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: _inkMuted, fontSize: 14, height: 1.4),
                  ),
                  if (onRetry != null) ...[
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      onPressed: onRetry,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _indigo,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.refresh_rounded,
                          color: Colors.white, size: 18),
                      label: const Text('Retry',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _profileContent({
    required String fullName,
    required String email,
    required String contact,
    required String gender,
  }) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        children: [
          /// HEADER
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_indigoDeep, _indigo],
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
            ),
            child: Column(
              children: [
                // Top row: settings gear on the right
                Row(
                  children: [
                    const Spacer(),
                    Material(
                      color: Colors.white.withValues(alpha: 0.15),
                      shape: const CircleBorder(),
                      child: IconButton(
                        icon: const Icon(Icons.settings_rounded,
                            color: Colors.white, size: 20),
                        tooltip: 'Settings',
                        onPressed: () => _openSettingsSheet(
                          fullName: fullName,
                          contact: contact,
                          gender: gender,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.4),
                            width: 2),
                      ),
                      child: CircleAvatar(
                        radius: 48,
                        backgroundColor: Colors.white,
                        child: Text(
                          fullName.isNotEmpty
                              ? fullName[0].toUpperCase()
                              : '?',
                          style: const TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.bold,
                            color: _indigo,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  fullName,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.75),
                      fontSize: 13),
                ),
                const SizedBox(height: 12),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    gender,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          _infoCard(
            title: 'Contact Information',
            children: [
              _infoRow(Icons.phone_rounded, 'Phone', contact,
                  const Color(0xFF2AA8D8)),
              const SizedBox(height: 10),
              _infoRow(Icons.email_rounded, 'Email', email,
                  const Color(0xFFFF9F43)),
            ],
          ),

          const SizedBox(height: 16),

          _infoCard(
            title: 'About',
            children: [
              Text(
                'Hi! I am $fullName. Welcome to my profile.',
                style: const TextStyle(
                    height: 1.5, color: _inkMuted, fontSize: 13.5),
              ),
            ],
          ),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _infoCard({required String title, required List<Widget> children}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: _cardWhite,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: _indigo.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: _navy,
              ),
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                    fontSize: 11.5,
                    color: _inkMuted,
                    fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                    fontSize: 14,
                    color: _navy,
                    fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bottomNav(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _cardWhite,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: _indigo.withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
        child: BottomNavigationBar(
          currentIndex: 2,
          backgroundColor: _cardWhite,
          selectedItemColor: _indigo,
          unselectedItemColor: _inkMuted,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          selectedFontSize: 12,
          unselectedFontSize: 11,
          items: const [
            BottomNavigationBarItem(
                icon: Icon(Icons.home_rounded), label: 'Home'),
            BottomNavigationBarItem(
                icon: Icon(Icons.calendar_today_rounded),
                label: 'Appointments'),
            BottomNavigationBarItem(
                icon: Icon(Icons.person_rounded), label: 'Profile'),
          ],
          onTap: (index) {
            if (index == 0) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const HomePage()),
              );
            } else if (index == 1) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const AppointmentsPage()),
              );
            }
          },
        ),
      ),
    );
  }
}

/// A heart that gently scales in and out like a heartbeat — used as the
/// profile loading indicator instead of a plain spinner.
class _BeatingHeart extends StatefulWidget {
  const _BeatingHeart();

  @override
  State<_BeatingHeart> createState() => _BeatingHeartState();
}

class _BeatingHeartState extends State<_BeatingHeart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  )..repeat(reverse: true);

  late final Animation<double> _scale = Tween<double>(begin: 0.82, end: 1.12)
      .animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scale,
      builder: (context, child) {
        // Soft halo that fades as the heart grows, so it reads as a pulse.
        final t = (_scale.value - 0.82) / (1.12 - 0.82); // 0..1
        return Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _indigoSoft.withValues(alpha: 0.35 + 0.25 * t),
          ),
          child: Transform.scale(
            scale: _scale.value,
            child: const Icon(Icons.favorite_rounded,
                color: _indigo, size: 34),
          ),
        );
      },
    );
  }
}