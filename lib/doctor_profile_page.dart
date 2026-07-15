import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'login.dart';

// ---------------------------------------------------------------------------
// Light indigo theme palette — kept in sync with the rest of the app.
// ---------------------------------------------------------------------------
const Color _pageBg = Color(0xFFF4F5FB);
const Color _cardWhite = Color(0xFFFFFFFF);
const Color _indigo = Color(0xFF3D5AF1);
const Color _indigoDeep = Color(0xFF2A38B0);
const Color _navy = Color(0xFF1F2544);
const Color _inkMuted = Color(0xFF8A90A6);

const List<String> _specializations = [
  'Cardiologist',
  'Dermatologist',
  'Neurologist',
  'Orthopedic',
  'Pediatrician',
  'Psychiatrist',
  'Gynecologist',
  'General Physician',
  'ENT Specialist',
  'Dentist',
];

class DoctorProfilePage extends StatefulWidget {
  const DoctorProfilePage({super.key});

  @override
  State<DoctorProfilePage> createState() => _DoctorProfilePageState();
}

class _DoctorProfilePageState extends State<DoctorProfilePage> {
  late Future<DocumentSnapshot?> _profileFuture;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _profileFuture = _fetchProfile();
  }

  Future<DocumentSnapshot?> _fetchProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    try {
      return await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get()
          .timeout(const Duration(seconds: 10));
    } catch (e, st) {
      debugPrint('DoctorProfile: load failed -> $e\n$st');
      rethrow;
    }
  }

  void _retry() {
    setState(() => _profileFuture = _fetchProfile());
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
          (route) => false,
    );
  }

  Future<void> _openEditSheet(Map<String, dynamic> data) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final nameController =
    TextEditingController(text: data['fullName'] ?? '');
    final contactController =
    TextEditingController(text: data['contact'] ?? '');
    final licenseController =
    TextEditingController(text: data['licenseNumber'] ?? '');
    final experienceController =
    TextEditingController(text: data['experience']?.toString() ?? '');
    final hospitalController =
    TextEditingController(text: data['hospital'] ?? '');

    String gender = ['Male', 'Female', 'Other'].contains(data['gender'])
        ? data['gender']
        : 'Male';
    String specialization =
    _specializations.contains(data['specialization'])
        ? data['specialization']
        : _specializations.first;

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
                padding: const EdgeInsets.all(22),
                decoration: const BoxDecoration(
                  color: _cardWhite,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(28),
                    topRight: Radius.circular(28),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Edit Profile',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _navy)),
                      const SizedBox(height: 18),
                      _field(nameController, 'Full Name',
                          Icons.person_rounded),
                      const SizedBox(height: 12),
                      _field(contactController, 'Contact',
                          Icons.phone_rounded),
                      const SizedBox(height: 12),
                      _dropdown(
                        value: gender,
                        label: 'Gender',
                        icon: Icons.wc_rounded,
                        items: const ['Male', 'Female', 'Other'],
                        onChanged: (v) =>
                            setSheetState(() => gender = v!),
                      ),
                      const SizedBox(height: 12),
                      _dropdown(
                        value: specialization,
                        label: 'Specialization',
                        icon: Icons.medical_services_rounded,
                        items: _specializations,
                        onChanged: (v) =>
                            setSheetState(() => specialization = v!),
                      ),
                      const SizedBox(height: 12),
                      _field(licenseController, 'License Number',
                          Icons.badge_rounded),
                      const SizedBox(height: 12),
                      _field(experienceController, 'Experience (Years)',
                          Icons.timeline_rounded),
                      const SizedBox(height: 12),
                      _field(hospitalController, 'Hospital / Clinic',
                          Icons.local_hospital_rounded),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _indigo,
                            elevation: 0,
                            padding:
                            const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: _isSaving
                              ? null
                              : () async {
                            setSheetState(() => _isSaving = true);
                            try {
                              await FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(user.uid)
                                  .set({
                                'fullName':
                                nameController.text.trim(),
                                'contact':
                                contactController.text.trim(),
                                'gender': gender,
                                'specialization': specialization,
                                'licenseNumber':
                                licenseController.text.trim(),
                                'experience':
                                experienceController.text.trim(),
                                'hospital':
                                hospitalController.text.trim(),
                              }, SetOptions(merge: true));
                              if (!mounted) return;
                              Navigator.pop(sheetContext);
                              _retry();
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(const SnackBar(
                                  content:
                                  Text('Profile updated')));
                            } catch (e) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(
                                  content:
                                  Text('Could not save: $e')));
                            } finally {
                              setSheetState(() => _isSaving = false);
                            }
                          },
                          child: _isSaving
                              ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                              : const Text('Save',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _field(TextEditingController c, String label, IconData icon) {
    return TextField(
      controller: c,
      cursorColor: _indigo,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: _inkMuted),
        prefixIcon: Icon(icon, color: _indigo),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _indigo),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _dropdown({
    required String value,
    required String label,
    required IconData icon,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: _inkMuted),
        prefixIcon: Icon(icon, color: _indigo),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _indigo),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      items: items
          .map((s) => DropdownMenuItem(value: s, child: Text(s)))
          .toList(),
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<DocumentSnapshot?>(
          future: _profileFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: _indigo));
            }
            if (snapshot.hasError) {
              return _errorState();
            }

            final data =
                snapshot.data?.data() as Map<String, dynamic>? ?? {};
            final user = FirebaseAuth.instance.currentUser;

            final fullName = data['fullName'] ?? 'Doctor';
            final email = data['email'] ?? user?.email ?? '';
            final contact = data['contact'] ?? 'Not provided';
            final gender = data['gender'] ?? 'Not specified';
            final specialization = data['specialization'] ?? 'Not specified';
            final license = data['licenseNumber'] ?? 'Not provided';
            final experience =
                data['experience']?.toString() ?? 'Not provided';
            final hospital = data['hospital'] ?? 'Not provided';
            final approved = data['approved'] == true;

            return SingleChildScrollView(
              child: Column(
                children: [
                  // HEADER
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                        Row(
                          children: [
                            IconButton(
                              onPressed: () =>
                                  Navigator.of(context).maybePop(),
                              icon: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  color: Colors.white,
                                  size: 20),
                            ),
                            const Spacer(),
                            Material(
                              color: Colors.white.withValues(alpha: 0.15),
                              shape: const CircleBorder(),
                              child: IconButton(
                                icon: const Icon(Icons.logout_rounded,
                                    color: Colors.white, size: 20),
                                onPressed: _logout,
                              ),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.4),
                                width: 2),
                          ),
                          child: CircleAvatar(
                            radius: 46,
                            backgroundColor: Colors.white,
                            child: Text(
                              fullName.isNotEmpty
                                  ? fullName[0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                  fontSize: 38,
                                  fontWeight: FontWeight.bold,
                                  color: _indigo),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text('Dr. $fullName',
                            style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                        const SizedBox(height: 4),
                        Text(specialization,
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.8),
                                fontSize: 13.5)),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                  approved
                                      ? Icons.verified_rounded
                                      : Icons.hourglass_top_rounded,
                                  color: Colors.white,
                                  size: 14),
                              const SizedBox(width: 5),
                              Text(approved ? 'Verified' : 'Pending approval',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // PROFESSIONAL DETAILS
                  _card('Professional Details', [
                    _row(Icons.medical_services_rounded, 'Specialization',
                        specialization, _indigo),
                    _row(Icons.badge_rounded, 'License Number', license,
                        const Color(0xFF9575CD)),
                    _row(Icons.timeline_rounded, 'Experience',
                        '$experience years', const Color(0xFF33B79A)),
                    _row(Icons.local_hospital_rounded, 'Hospital / Clinic',
                        hospital, const Color(0xFFFF9F43)),
                  ]),

                  const SizedBox(height: 16),

                  // CONTACT
                  _card('Contact Information', [
                    _row(Icons.phone_rounded, 'Contact', contact,
                        const Color(0xFF2AA8D8)),
                    _row(Icons.email_rounded, 'Email', email,
                        const Color(0xFFFF4B6E)),
                    _row(Icons.wc_rounded, 'Gender', gender,
                        const Color(0xFF5C6BC0)),
                  ]),

                  const SizedBox(height: 20),

                  // EDIT BUTTON
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _indigo,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => _openEditSheet(data),
                        icon: const Icon(Icons.edit_rounded,
                            color: Colors.white, size: 18),
                        label: const Text('Edit Profile',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ),

                  const SizedBox(height: 40),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _errorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.wifi_off_rounded,
                size: 48, color: _inkMuted.withValues(alpha: 0.6)),
            const SizedBox(height: 14),
            const Text('Could not load your profile.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _inkMuted, fontSize: 14)),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _retry,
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
        ),
      ),
    );
  }

  Widget _card(String title, List<Widget> children) {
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
            Text(title,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _navy)),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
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
                Text(label,
                    style: const TextStyle(
                        fontSize: 11.5,
                        color: _inkMuted,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(value,
                    style: const TextStyle(
                        fontSize: 14,
                        color: _navy,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}