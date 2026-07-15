import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'sleep_page.dart';
import 'heart_rate_page.dart';
import 'water_tracker_page.dart';
import 'appointments_page.dart';
import 'profile_page.dart';
import 'steps_page.dart';
import 'medicines_page.dart';
import 'login.dart';

// ---------------------------------------------------------------------------
// Light indigo theme palette — kept in sync with heart_rate_page.dart and
// steps_page.dart. White cards on a soft lavender page, deep indigo primary.
// ---------------------------------------------------------------------------
const _pageBg = Color(0xFFF4F5FB);
const _cardWhite = Color(0xFFFFFFFF);
const _indigo = Color(0xFF3D5AF1);
const _indigoDeep = Color(0xFF2A38B0);
const _indigoSoft = Color(0xFFE8ECFE);
const _navy = Color(0xFF1F2544);
const _inkMuted = Color(0xFF8A90A6);

class WaterState {
  static int glasses = 7;
  static const int target = 10;
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _steps = 0;
  int _stepsGoal = 8000;
  String _lastSleepDuration = "0h 0m";
  Timer? _stepsTimer;

  @override
  void initState() {
    super.initState();
    _loadLastSleep();
    _loadSteps();

    // Periodically refresh steps from SharedPreferences
    _stepsTimer = Timer.periodic(const Duration(seconds: 1), (_) => _loadSteps());
  }

  Future<void> _loadSteps() async {
    final prefs = await SharedPreferences.getInstance();
    int storedSteps = prefs.getInt('steps') ?? 0;
    double elapsedSeconds = prefs.getDouble('elapsedSeconds') ?? 0;
    bool isTracking = prefs.getBool('isTracking') ?? false; // ✅ check tracking

    String? startTimeStr = prefs.getString('startTime');
    if (isTracking && startTimeStr != null) { // ✅ only calculate extra if tracking
      DateTime startTime = DateTime.parse(startTimeStr);
      final elapsed = DateTime.now().difference(startTime).inSeconds;
      int extraSteps = (elapsed / 1.5).floor(); // 1 step per 1.5 seconds
      storedSteps += extraSteps;
      elapsedSeconds += extraSteps * 0.75;
    }

    if (!mounted) return;
    setState(() {
      _steps = storedSteps;
    });
  }

  Future<void> _loadLastSleep() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _lastSleepDuration = prefs.getString('lastSleepDuration') ?? "0h 0m";
    });
  }

  @override
  void dispose() {
    _stepsTimer?.cancel();
    super.dispose();
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning!';
    if (hour < 17) return 'Good afternoon!';
    return 'Good evening!';
  }

  String get _formattedDate {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final now = DateTime.now();
    return '${months[now.month - 1]} ${now.day}, ${now.year}';
  }

  // Overall daily completion averaged across the four tracked metrics.
  double get _overallProgress {
    final steps = (_steps / _stepsGoal).clamp(0.0, 1.0);
    final water = (WaterState.glasses / WaterState.target).clamp(0.0, 1.0);
    final sleep = (_sleepHours / 8.0).clamp(0.0, 1.0);
    final hr = (HeartRateState.currentBpm >= 60 &&
        HeartRateState.currentBpm <= 100)
        ? 1.0
        : 0.5;
    return ((steps + water + sleep + hr) / 4).clamp(0.0, 1.0);
  }

  double get _sleepHours {
    final match = RegExp(r'(\d+)h\s*(\d+)m').firstMatch(_lastSleepDuration);
    if (match == null) return 0;
    final h = int.tryParse(match.group(1) ?? '0') ?? 0;
    final m = int.tryParse(match.group(2) ?? '0') ?? 0;
    return h + m / 60.0;
  }

  String get _statusLine {
    final p = (_steps / _stepsGoal).clamp(0.0, 1.0);
    if (p >= 1.0) return "Goal smashed — amazing work today!";
    if (p >= 0.7) return "Almost there, keep moving!";
    if (p >= 0.3) return "Good start — a short walk helps.";
    return "Let's get moving today.";
  }

  Future<void> _quickAddWater() async {
    setState(() {
      if (WaterState.glasses < WaterState.target) WaterState.glasses++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final waterProgress =
    (WaterState.glasses / WaterState.target).clamp(0.0, 1.0);
    final stepsProgress = (_steps / _stepsGoal).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: _pageBg,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          child: Column(
            children: [
              /// HEADER (indigo gradient — anchors the page)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.favorite_rounded,
                              color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _formattedDate,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.65),
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _greeting,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Material(
                          color: Colors.white.withValues(alpha: 0.12),
                          shape: const CircleBorder(),
                          child: IconButton(
                            icon: const Icon(Icons.logout_rounded,
                                color: Colors.white, size: 20),
                            onPressed: () async {
                              final prefs =
                              await SharedPreferences.getInstance();
                              await prefs.clear();

                              if (!mounted) return;
                              Navigator.pushAndRemoveUntil(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const LoginPage()),
                                    (route) => false,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    /// CALENDAR ROW
                    Container(
                      padding: const EdgeInsets.symmetric(
                          vertical: 14, horizontal: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: _calendarRow(),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              /// DAILY SUMMARY CARD — overall ring + status + quick water
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: _cardWhite,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: _indigo.withValues(alpha: 0.07),
                        blurRadius: 22,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 78,
                        height: 78,
                        child: CustomPaint(
                          painter: _RingPainter(progress: _overallProgress),
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${(_overallProgress * 100).round()}%',
                                  style: const TextStyle(
                                    color: _navy,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const Text(
                                  'today',
                                  style: TextStyle(
                                    color: _inkMuted,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Daily Progress',
                              style: TextStyle(
                                color: _navy,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _statusLine,
                              style: const TextStyle(
                                color: _inkMuted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Quick-add water
                      Material(
                        color: _indigoSoft,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _quickAddWater,
                          child: const Padding(
                            padding: EdgeInsets.all(11),
                            child: Icon(Icons.water_drop_rounded,
                                color: _indigo, size: 22),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 22),

              /// SECTION TITLE
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        "How are you feeling?",
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: _navy,
                        ),
                      ),
                    ),
                    Text(
                      'Today',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _inkMuted,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              /// VERTICAL STACKED HEALTH CARDS
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    HealthCard(
                      title: "Resting Heart Rate",
                      value: "${HeartRateState.currentBpm}",
                      unit: "bpm",
                      accent: const Color(0xFFFF4B6E),
                      icon: Icons.favorite_rounded,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const HeartRatePage()),
                        ).then((_) => setState(() {}));
                      },
                    ),
                    const SizedBox(height: 14),
                    HealthCard(
                      title: "Sleep Duration",
                      value: _lastSleepDuration,
                      accent: const Color(0xFFFF9F43),
                      icon: Icons.nights_stay_rounded,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const SleepPage()),
                        ).then((_) => _loadLastSleep());
                      },
                    ),
                    const SizedBox(height: 14),
                    HealthCard(
                      title: "Nutrition & Hydration",
                      value: "${WaterState.glasses}",
                      unit: "cups • ${MealState.eaten}/3 meals",
                      accent: const Color(0xFF2AA8D8),
                      icon: Icons.water_drop_rounded,
                      progress: waterProgress,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const WaterTrackerPage()),
                        ).then((_) => setState(() {}));
                      },
                    ),
                    const SizedBox(height: 14),
                    HealthCard(
                      title: "Daily Activity",
                      value: "$_steps",
                      unit: "of $_stepsGoal",
                      accent: _indigo,
                      icon: Icons.directions_walk_rounded,
                      progress: stepsProgress,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const StepsPage()),
                        ).then((_) => _loadSteps());
                      },
                    ),
                    const SizedBox(height: 14),
                    HealthCard(
                      title: "Medicine Reminders",
                      value: "Manage",
                      unit: "tap to view",
                      accent: const Color(0xFF9575CD),
                      icon: Icons.medication_rounded,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const MedicinesPage()),
                        ).then((_) => setState(() {}));
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),

      /// BOTTOM NAVIGATION BAR
      bottomNavigationBar: Container(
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
            currentIndex: 0,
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
              switch (index) {
                case 0:
                  break;
                case 1:
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AppointmentsPage()),
                  );
                  break;
                case 2:
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => const ProfilePage()),
                  );
                  break;
              }
            },
          ),
        ),
      ),
    );
  }

  Widget _calendarRow() {
    final today = DateTime.now();
    final sunday = today.subtract(Duration(days: today.weekday % 7));
    final days = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"];

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(7, (index) {
        final date = sunday.add(Duration(days: index));
        final isToday = date.day == today.day &&
            date.month == today.month &&
            date.year == today.year;

        return CalendarDay(
          day: days[index],
          date: date.day.toString(),
          selected: isToday,
        );
      }),
    );
  }
}

/// Circular progress ring painter for the daily summary card.
class _RingPainter extends CustomPainter {
  final double progress;

  _RingPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 5;
    const stroke = 7.0;

    final bgPaint = Paint()
      ..color = _indigoSoft
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, bgPaint);

    final fgPaint = Paint()
      ..color = _indigo
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// HealthCard — full-width horizontal card: icon badge left, value/title,
/// optional progress bar. Used in the vertical stacked list.
class HealthCard extends StatefulWidget {
  final String title;
  final String value;
  final String? unit;
  final Color accent;
  final IconData icon;
  final double? progress; // 0..1, shown as a mini progress bar if provided
  final VoidCallback? onTap;

  const HealthCard({
    super.key,
    required this.title,
    required this.value,
    required this.accent,
    required this.icon,
    this.unit,
    this.progress,
    this.onTap,
  });

  @override
  State<HealthCard> createState() => _HealthCardState();
}

class _HealthCardState extends State<HealthCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          transform: Matrix4.identity()
            ..scaleByDouble(_hovering ? 1.01 : 1.0, _hovering ? 1.01 : 1.0,
                1.0, 1.0),
          decoration: BoxDecoration(
            color: _cardWhite,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: widget.accent.withValues(alpha: _hovering ? 0.18 : 0.09),
                blurRadius: _hovering ? 20 : 14,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Icon badge
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: widget.accent.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(widget.icon, color: widget.accent, size: 22),
              ),
              const SizedBox(width: 16),
              // Value + title + optional progress
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: Text(
                            widget.value,
                            style: const TextStyle(
                              color: _navy,
                              fontWeight: FontWeight.w800,
                              fontSize: 22,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (widget.unit != null) ...[
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              widget.unit!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _inkMuted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _inkMuted,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (widget.progress != null) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: widget.progress!.clamp(0.0, 1.0),
                          minHeight: 5,
                          backgroundColor:
                          widget.accent.withValues(alpha: 0.15),
                          valueColor:
                          AlwaysStoppedAnimation<Color>(widget.accent),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (widget.onTap != null) ...[
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_ios_rounded,
                    color: _inkMuted.withValues(alpha: 0.7), size: 15),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// CalendarDay widget
class CalendarDay extends StatelessWidget {
  final String day;
  final String date;
  final bool selected;

  const CalendarDay({
    super.key,
    required this.day,
    required this.date,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          day,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white60,
            fontWeight: FontWeight.w600,
            fontSize: 12.5,
          ),
        ),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            shape: BoxShape.circle,
            boxShadow: selected
                ? [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ]
                : null,
          ),
          padding: const EdgeInsets.all(9),
          child: Text(
            date,
            style: TextStyle(
              color: selected ? _indigo : Colors.white70,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}