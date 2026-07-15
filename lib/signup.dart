import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'home_page.dart';
import 'doctor_home_page.dart';

// ---------------------------------------------------------------------------
// Light indigo theme palette — matches the rest of the app. Indigo gradient
// background with a white form card for this longer, multi-field screen.
// ---------------------------------------------------------------------------
const Color _indigo = Color(0xFF3D5AF1);
const Color _indigoDeep = Color(0xFF2A38B0);
const Color _navy = Color(0xFF1F2544);
const Color _inkMuted = Color(0xFF8A90A6);

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  // Common Controllers
  final TextEditingController fullNameController = TextEditingController();
  final TextEditingController contactController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  // Doctor Controllers
  final TextEditingController licenseController = TextEditingController();
  final TextEditingController experienceController = TextEditingController();
  final TextEditingController hospitalController = TextEditingController();

  bool isLoading = false;

  String role = 'user';
  String gender = 'Male';

  String specialization = 'Cardiologist';

  final List<String> specializations = [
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

  @override
  void dispose() {
    fullNameController.dispose();
    contactController.dispose();
    emailController.dispose();
    passwordController.dispose();
    licenseController.dispose();
    experienceController.dispose();
    hospitalController.dispose();
    super.dispose();
  }

  // ================= VALIDATIONS =================

  bool isValidEmail(String email) {
    final regex = RegExp(
      r'^(?=.*[A-Za-z])(?=.*\d)[A-Za-z0-9._]+@[A-Za-z0-9]+\.[A-Za-z]+$',
    );
    return regex.hasMatch(email);
  }

  bool isValidPassword(String password) {
    return password.length >= 8;
  }

  // ================= SIGNUP =================

  Future<void> signup() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (fullNameController.text.trim().isEmpty ||
        contactController.text.trim().isEmpty ||
        email.isEmpty ||
        password.isEmpty) {
      _showError("All fields are required");
      return;
    }

    if (!isValidEmail(email)) {
      _showError(
        "Invalid email format\n\n"
            "• Must contain letters & numbers\n"
            "• Allowed: a–z A–Z 0–9 . _\n"
            "• Applied before @",
      );
      return;
    }

    if (!isValidPassword(password)) {
      _showError("Password must be at least 8 characters long");
      return;
    }

    if (role == 'doctor' &&
        (licenseController.text.trim().isEmpty ||
            experienceController.text.trim().isEmpty ||
            hospitalController.text.trim().isEmpty)) {
      _showError("All doctor fields are required");
      return;
    }

    setState(() => isLoading = true);

    try {
      UserCredential userCredential =
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final uid = userCredential.user!.uid;

      Map<String, dynamic> userData = {
        'uid': uid,
        'fullName': fullNameController.text.trim(),
        'contact': contactController.text.trim(),
        'email': email,
        'gender': gender,
        'role': role,
        'createdAt': FieldValue.serverTimestamp(),
      };

      if (role == 'doctor') {
        userData.addAll({
          'specialization': specialization,
          'licenseNumber': licenseController.text.trim(),
          'experience': experienceController.text.trim(),
          'hospital': hospitalController.text.trim(),
          'approved': false,
        });
      }

      // ===== Write Firestore and wait for confirmation =====
      // Previously this was fire-and-forget (`.set(userData)` with no
      // await/catch), so a failed write — e.g. due to security rules —
      // failed silently and the profile document never got created.
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .set(userData)
            .timeout(const Duration(seconds: 10));
      } catch (e) {
        debugPrint('SignUp: failed to save profile to Firestore -> $e');
        if (!mounted) return;
        _showError(
          "Your account was created, but we couldn't save your profile details "
              "right now. Please update them from your Profile page once logged in.",
        );
        // Still proceed — the auth account exists, don't strand the user.
      }

      if (!mounted) return;

      // ===== Navigate =====
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
          role == 'doctor' ? const DoctorHomePage() : const HomePage(),
        ),
      );
    } on FirebaseAuthException catch (e) {
      String message = "Signup failed";

      if (e.code == 'email-already-in-use') {
        message = "Email already registered";
      } else if (e.code == 'invalid-email') {
        message = "Invalid email address";
      } else if (e.code == 'weak-password') {
        message = "Password is too weak";
      }

      _showError(message);
    } catch (_) {
      _showError("Something went wrong");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _showError(String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Error",
            style: TextStyle(color: _navy, fontWeight: FontWeight.w800)),
        content: Text(message, style: const TextStyle(color: _inkMuted, height: 1.4)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK", style: TextStyle(color: _indigo)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_indigoDeep, _indigo],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Card(
                  color: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        // ---- Health icon in a soft circle ----
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _indigo.withValues(alpha: 0.12),
                          ),
                          child: const Icon(Icons.monitor_heart_rounded,
                              color: _indigo, size: 38),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          "Smart Health",
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: _navy,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          "Create your account",
                          style: TextStyle(fontSize: 13, color: _inkMuted),
                        ),
                        const SizedBox(height: 22),

                        _dropdown(
                          value: role,
                          label: "Sign Up As",
                          icon: Icons.badge_rounded,
                          items: const [
                            DropdownMenuItem(
                                value: 'user', child: Text("User")),
                            DropdownMenuItem(
                                value: 'doctor', child: Text("Doctor")),
                          ],
                          onChanged: (val) => setState(() => role = val!),
                        ),

                        _input(fullNameController, "Full Name",
                            Icons.person_rounded),
                        _input(contactController, "Contact",
                            Icons.phone_rounded),
                        _input(emailController, "Email", Icons.email_rounded),
                        _input(passwordController, "Password",
                            Icons.lock_rounded,
                            obscure: true),

                        _dropdown(
                          value: gender,
                          label: "Gender",
                          icon: Icons.wc_rounded,
                          items: const [
                            DropdownMenuItem(
                                value: 'Male', child: Text("Male")),
                            DropdownMenuItem(
                                value: 'Female', child: Text("Female")),
                            DropdownMenuItem(
                                value: 'Other', child: Text("Other")),
                          ],
                          onChanged: (val) => setState(() => gender = val!),
                        ),

                        if (role == 'doctor') ...[
                          _dropdown(
                            value: specialization,
                            label: "Specialization",
                            icon: Icons.medical_services_rounded,
                            items: specializations
                                .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(s),
                            ))
                                .toList(),
                            onChanged: (val) =>
                                setState(() => specialization = val!),
                          ),
                          _input(licenseController, "License Number",
                              Icons.badge_rounded),
                          _input(experienceController, "Experience (Years)",
                              Icons.timeline_rounded),
                          _input(hospitalController, "Hospital / Clinic",
                              Icons.local_hospital_rounded),
                        ],

                        const SizedBox(height: 20),

                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            onPressed: isLoading ? null : signup,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _indigo,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: isLoading
                                ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2.5),
                            )
                                : const Text(
                              "Create Account",
                              style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),

                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text.rich(
                            TextSpan(
                              text: "Already have an account? ",
                              style: const TextStyle(
                                  color: _inkMuted, fontSize: 13.5),
                              children: const [
                                TextSpan(
                                  text: "Login",
                                  style: TextStyle(
                                    color: _indigo,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _input(TextEditingController controller, String label, IconData icon,
      {bool obscure = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        cursorColor: _indigo,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: _inkMuted),
          prefixIcon: Icon(icon, color: _indigo),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _inkMuted.withValues(alpha: 0.3)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _indigo, width: 1.5),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _dropdown({
    required String value,
    required String label,
    required List<DropdownMenuItem<String>> items,
    IconData? icon,
    required Function(String?) onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: _inkMuted),
          prefixIcon: icon != null ? Icon(icon, color: _indigo) : null,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: _inkMuted.withValues(alpha: 0.3)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: _indigo, width: 1.5),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        items: items,
        onChanged: onChanged,
      ),
    );
  }
}