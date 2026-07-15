import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'signup.dart';
import 'home_page.dart';
import 'doctor_home_page.dart';

// ---------------------------------------------------------------------------
// Light indigo theme palette — matches the rest of the app. The login screen
// uses the full indigo gradient (like the app header) with flat fields.
// ---------------------------------------------------------------------------
const Color _indigo = Color(0xFF3D5AF1);
const Color _indigoDeep = Color(0xFF2A38B0);

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool _obscure = true;
  bool _loading = false;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> login() async {
    setState(() => _loading = true);
    try {
      final credential =
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      // Read the user's role from Firestore to route correctly. A doctor and
      // a normal user log in the same way; only the destination differs.
      final uid = credential.user!.uid;
      String role = 'user';
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .get();
        role = (doc.data()?['role'] as String?) ?? 'user';
      } catch (_) {
        // If the profile can't be read, fall back to the user home.
      }

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
          role == 'doctor' ? const DoctorHomePage() : const HomePage(),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ---- Health icon in a soft circle ----
                    Center(
                      child: Container(
                        width: 108,
                        height: 108,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                        child: Center(
                          child: Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                            child: const Center(
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: CustomPaint(
                                  painter: _HeartbeatHeartPainter(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    const Text(
                      'Smart Health',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Welcome back — sign in to continue',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(height: 36),

                    // ---- Email field ----
                    _buildField(
                      controller: emailController,
                      label: 'Email',
                      icon: Icons.email_rounded,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 16),

                    // ---- Password field ----
                    _buildField(
                      controller: passwordController,
                      label: 'Password',
                      icon: Icons.lock_rounded,
                      obscure: _obscure,
                      suffix: IconButton(
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                          color: Colors.white.withValues(alpha: 0.7),
                          size: 20,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // ---- Login button ----
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _loading ? null : login,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: _indigo,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: _loading
                            ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                              color: _indigo, strokeWidth: 2.5),
                        )
                            : const Text(
                          'Login',
                          style: TextStyle(
                            fontSize: 16,
                            color: _indigo,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // ---- Signup link ----
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const SignUpPage()),
                        );
                      },
                      child: Text.rich(
                        TextSpan(
                          text: "Don't have an account? ",
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 13.5),
                          children: const [
                            TextSpan(
                              text: 'Sign up',
                              style: TextStyle(
                                color: Colors.white,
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
    );
  }

  // Flat field on the indigo background: translucent fill, white text and
  // white-tinted borders.
  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool obscure = false,
    TextInputType? keyboardType,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      cursorColor: Colors.white,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        labelStyle:
        TextStyle(color: Colors.white.withValues(alpha: 0.8)),
        prefixIcon:
        Icon(icon, color: Colors.white.withValues(alpha: 0.85), size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.10),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
          BorderSide(color: Colors.white.withValues(alpha: 0.35)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.white, width: 1.5),
        ),
      ),
    );
  }
}

/// Draws a filled heart with a white ECG/heartbeat line running across it —
/// the classic "health" mark. Sized to fill its box; scales cleanly.
class _HeartbeatHeartPainter extends CustomPainter {
  const _HeartbeatHeartPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // ---- Heart shape ----
    final heartPath = Path();
    heartPath.moveTo(w * 0.5, h * 0.92);
    heartPath.cubicTo(
        w * -0.10, h * 0.52, w * 0.14, h * 0.02, w * 0.5, h * 0.28);
    heartPath.cubicTo(
        w * 0.86, h * 0.02, w * 1.10, h * 0.52, w * 0.5, h * 0.92);
    heartPath.close();

    final heartPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawPath(heartPath, heartPaint);

    // ---- Heartbeat (ECG) line across the middle, punched out of the heart ----
    // Clip to the heart so the line stays inside it.
    canvas.save();
    canvas.clipPath(heartPath);

    final beatPath = Path();
    final midY = h * 0.52;
    beatPath.moveTo(w * 0.08, midY);
    beatPath.lineTo(w * 0.34, midY);
    beatPath.lineTo(w * 0.42, midY - h * 0.16);
    beatPath.lineTo(w * 0.50, midY + h * 0.20);
    beatPath.lineTo(w * 0.58, midY - h * 0.08);
    beatPath.lineTo(w * 0.66, midY);
    beatPath.lineTo(w * 0.92, midY);

    // Draw the line in the indigo background color so it "cuts" through
    // the white heart, reading as a crisp heartbeat trace.
    final beatPaint = Paint()
      ..color = _indigoDeep
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.075
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(beatPath, beatPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HeartbeatHeartPainter oldDelegate) => false;
}