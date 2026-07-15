import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'home_page.dart'; // For WaterState

// ---------------------------------------------------------------------------
// Light theme palette — a fresh light sky-blue-to-lavender gradient rather
// than a deep blue page, so it matches the rest of the app while keeping the
// signature animated water circle (the water itself stays blue).
// ---------------------------------------------------------------------------
const _skyTop = Color(0xFFDCEBFF);    // pale sky blue (top)
const _skyMid = Color(0xFFE4E8FC);    // soft lavender-blue
const _skyLow = Color(0xFFEEF0FE);    // pale lavender base
const _cardWhite = Color(0xFFFFFFFF);
const _waterBlue = Color(0xFF2AA8D8); // primary water accent
const _waterDeep = Color(0xFF1E4FD9); // deep wave
const _indigo = Color(0xFF3D5AF1);
const _navy = Color(0xFF1F2544);
const _inkMuted = Color(0xFF8A90A6);

/// Meal state now tracks the actual time each meal was logged (nullable —
/// null means "not eaten yet today"), instead of a fixed on/off flag against
/// a fixed time window. This supports people eating at different times each
/// day, and lets us show/store a real logged time.
class MealState {
  static DateTime? breakfastTime;
  static DateTime? lunchTime;
  static DateTime? dinnerTime;

  static bool get breakfast => breakfastTime != null;
  static bool get lunch => lunchTime != null;
  static bool get dinner => dinnerTime != null;

  static int get eaten =>
      (breakfast ? 1 : 0) + (lunch ? 1 : 0) + (dinner ? 1 : 0);

  static void reset() {
    breakfastTime = null;
    lunchTime = null;
    dinnerTime = null;
  }
}

/// A single day's saved snapshot, used for the History view.
class DailyLog {
  final String dateKey; // yyyy-MM-dd
  final int waterGlasses;
  final int waterTarget;
  final DateTime? breakfastTime;
  final DateTime? lunchTime;
  final DateTime? dinnerTime;

  DailyLog({
    required this.dateKey,
    required this.waterGlasses,
    required this.waterTarget,
    this.breakfastTime,
    this.lunchTime,
    this.dinnerTime,
  });

  Map<String, dynamic> toJson() => {
    'waterGlasses': waterGlasses,
    'waterTarget': waterTarget,
    'breakfastTime': breakfastTime?.toIso8601String(),
    'lunchTime': lunchTime?.toIso8601String(),
    'dinnerTime': dinnerTime?.toIso8601String(),
  };

  static DailyLog fromJson(String dateKey, Map<String, dynamic> json) {
    return DailyLog(
      dateKey: dateKey,
      waterGlasses: json['waterGlasses'] ?? 0,
      waterTarget: json['waterTarget'] ?? 0,
      breakfastTime: json['breakfastTime'] != null
          ? DateTime.parse(json['breakfastTime'])
          : null,
      lunchTime:
      json['lunchTime'] != null ? DateTime.parse(json['lunchTime']) : null,
      dinnerTime: json['dinnerTime'] != null
          ? DateTime.parse(json['dinnerTime'])
          : null,
    );
  }
}

String _dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _formatTime(DateTime dt) {
  final hour24 = dt.hour;
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final minute = dt.minute.toString().padLeft(2, '0');
  final period = hour24 < 12 ? 'AM' : 'PM';
  return '$hour12:$minute $period';
}

String _formatDateLabel(String dateKey, String todayKey) {
  if (dateKey == todayKey) return 'Today';
  final parts = dateKey.split('-');
  final d =
  DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

class WaterTrackerPage extends StatefulWidget {
  const WaterTrackerPage({super.key});

  @override
  State<WaterTrackerPage> createState() => _WaterTrackerPageState();
}

class _WaterTrackerPageState extends State<WaterTrackerPage>
    with TickerProviderStateMixin {
  late AnimationController _fillController; // animates progress changes
  Animation<double> _fillAnimation = const AlwaysStoppedAnimation<double>(0.0);

  late AnimationController _waveController; // continuous wave motion loop

  static const String _historyPrefsKey = 'daily_logs';
  Map<String, dynamic> _history = {}; // dateKey -> json map
  String _todayKey = _dateKey(DateTime.now());

  double get _currentRatio {
    if (WaterState.target <= 0) return 0.0;
    return (WaterState.glasses / WaterState.target).clamp(0.0, 1.0);
  }

  @override
  void initState() {
    super.initState();

    _fillController = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _fillAnimation = Tween<double>(
      begin: _currentRatio,
      end: _currentRatio,
    ).animate(
        CurvedAnimation(parent: _fillController, curve: Curves.easeOutCubic));

    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();

    _loadTodayAndHistory();
  }

  Future<void> _loadTodayAndHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_historyPrefsKey);
    if (raw != null) {
      _history = jsonDecode(raw) as Map<String, dynamic>;
    }

    // If today's entry already exists (app was reopened same day), restore
    // the meal times so they don't appear reset.
    final todayJson = _history[_todayKey];
    if (todayJson != null) {
      final log =
      DailyLog.fromJson(_todayKey, todayJson as Map<String, dynamic>);
      MealState.breakfastTime = log.breakfastTime;
      MealState.lunchTime = log.lunchTime;
      MealState.dinnerTime = log.dinnerTime;
    }

    if (mounted) setState(() {});
  }

  Future<void> _persistToday() async {
    final prefs = await SharedPreferences.getInstance();
    final log = DailyLog(
      dateKey: _todayKey,
      waterGlasses: WaterState.glasses,
      waterTarget: WaterState.target,
      breakfastTime: MealState.breakfastTime,
      lunchTime: MealState.lunchTime,
      dinnerTime: MealState.dinnerTime,
    );
    _history[_todayKey] = log.toJson();
    await prefs.setString(_historyPrefsKey, jsonEncode(_history));
  }

  void _updateFillAnimation() {
    _fillAnimation = Tween<double>(
      begin: _fillAnimation.value,
      end: _currentRatio,
    ).animate(
        CurvedAnimation(parent: _fillController, curve: Curves.easeOutCubic));
    _fillController.forward(from: 0);
  }

  void _increase() {
    if (WaterState.glasses < WaterState.target) {
      setState(() {
        WaterState.glasses++;
        _updateFillAnimation();
      });
      _persistToday();
    }
  }

  void _decrease() {
    if (WaterState.glasses > 0) {
      setState(() {
        WaterState.glasses--;
        _updateFillAnimation();
      });
      _persistToday();
    }
  }

  void _toggleMeal(String meal) {
    setState(() {
      final now = DateTime.now();
      switch (meal) {
        case 'breakfast':
          MealState.breakfastTime =
          MealState.breakfastTime == null ? now : null;
          break;
        case 'lunch':
          MealState.lunchTime = MealState.lunchTime == null ? now : null;
          break;
        case 'dinner':
          MealState.dinnerTime = MealState.dinnerTime == null ? now : null;
          break;
      }
    });
    _persistToday();
  }

  void _showHistory() {
    // Every saved day except today, most recent first.
    final entries = _history.entries.where((e) => e.key != _todayKey).toList()
      ..sort((a, b) => b.key.compareTo(a.key));

    showModalBottomSheet(
      context: context,
      backgroundColor: _cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.history_rounded, color: _waterBlue, size: 20),
                    const SizedBox(width: 8),
                    const Text(
                      'Previous Days',
                      style: TextStyle(
                          color: _navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: _inkMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No previous days logged yet.',
                      style: TextStyle(color: _inkMuted),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: entries.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final log = DailyLog.fromJson(
                          entries[i].key,
                          entries[i].value as Map<String, dynamic>,
                        );
                        return _HistoryDayCard(log: log, todayKey: _todayKey);
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _fillController.dispose();
    _waveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_skyTop, _skyMid, _skyLow],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded,
                        color: _navy),
                  ),
                  const Spacer(),
                  const Icon(Icons.water_drop_rounded, color: _waterBlue, size: 22),
                  const SizedBox(width: 6),
                  const Text(
                    'Hydration',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _showHistory,
                    icon: const Icon(Icons.history_rounded, color: _navy),
                    tooltip: 'Previous days',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Water Tracker',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Stay refreshed, stay sharp 💧',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: _inkMuted),
              ),
              const SizedBox(height: 36),

              // ---- Animated water circle ----
              Center(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_fillAnimation, _waveController]),
                  builder: (context, child) {
                    final percent = (_fillAnimation.value * 100).round();
                    return Container(
                      width: 260,
                      height: 260,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: _waterBlue.withValues(alpha: 0.25),
                            blurRadius: 40,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CustomPaint(
                            painter: CircleWaterPainter(
                              progress: _fillAnimation.value,
                              wavePhase: _waveController.value * 2 * math.pi,
                            ),
                            size: const Size(260, 260),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$percent%',
                                style: TextStyle(
                                  fontSize: 42,
                                  fontWeight: FontWeight.w800,
                                  // White reads well once the water rises past
                                  // the middle; navy when the glass is low.
                                  color: _fillAnimation.value > 0.45
                                      ? Colors.white
                                      : _navy,
                                  height: 1.0,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _fillAnimation.value > 0.45
                                      ? Colors.white.withValues(alpha: 0.25)
                                      : _waterBlue.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${WaterState.glasses} of ${WaterState.target} glasses',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: _fillAnimation.value > 0.45
                                          ? Colors.white
                                          : _navy),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 28),

              // ---- +/- controls ----
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _RoundIconButton(
                    icon: Icons.remove_rounded,
                    onTap: _decrease,
                    filled: false,
                  ),
                  const SizedBox(width: 20),
                  _QuickAddChip(onTap: _increase),
                  const SizedBox(width: 20),
                  _RoundIconButton(
                    icon: Icons.add_rounded,
                    onTap: _increase,
                    filled: true,
                  ),
                ],
              ),

              const SizedBox(height: 40),

              // ---- Meals section ----
              Row(
                children: [
                  const Text(
                    "Today's Meals",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: _navy,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${MealState.eaten}/3 logged',
                    style: const TextStyle(fontSize: 13, color: _inkMuted),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _MealTile(
                label: 'Breakfast',
                icon: Icons.free_breakfast_rounded,
                loggedTime: MealState.breakfastTime,
                onTap: () => _toggleMeal('breakfast'),
              ),
              const SizedBox(height: 12),
              _MealTile(
                label: 'Lunch',
                icon: Icons.lunch_dining_rounded,
                loggedTime: MealState.lunchTime,
                onTap: () => _toggleMeal('lunch'),
              ),
              const SizedBox(height: 12),
              _MealTile(
                label: 'Dinner',
                icon: Icons.dinner_dining_rounded,
                loggedTime: MealState.dinnerTime,
                onTap: () => _toggleMeal('dinner'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryDayCard extends StatelessWidget {
  final DailyLog log;
  final String todayKey;

  const _HistoryDayCard({required this.log, required this.todayKey});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _skyLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _formatDateLabel(log.dateKey, todayKey),
                style: const TextStyle(
                    color: _navy, fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const Spacer(),
              const Icon(Icons.water_drop_rounded, color: _waterBlue, size: 14),
              const SizedBox(width: 4),
              Text(
                '${log.waterGlasses}/${log.waterTarget} glasses',
                style: const TextStyle(color: _inkMuted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _HistoryMealChip(label: 'Breakfast', time: log.breakfastTime),
              const SizedBox(width: 8),
              _HistoryMealChip(label: 'Lunch', time: log.lunchTime),
              const SizedBox(width: 8),
              _HistoryMealChip(label: 'Dinner', time: log.dinnerTime),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryMealChip extends StatelessWidget {
  final String label;
  final DateTime? time;

  const _HistoryMealChip({required this.label, required this.time});

  @override
  Widget build(BuildContext context) {
    final logged = time != null;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: logged
              ? _waterBlue.withValues(alpha: 0.14)
              : Colors.white.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                  color: _inkMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              logged ? _formatTime(time!) : '—',
              style: TextStyle(
                  color: logged ? _waterBlue : _inkMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;

  const _RoundIconButton(
      {required this.icon, required this.onTap, required this.filled});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? _waterBlue : _cardWhite,
      shape: const CircleBorder(),
      elevation: filled ? 6 : 0,
      shadowColor: _waterBlue.withValues(alpha: 0.4),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Icon(
            icon,
            color: filled ? Colors.white : _waterBlue,
            size: 26,
          ),
        ),
      ),
    );
  }
}

class _QuickAddChip extends StatelessWidget {
  final VoidCallback onTap;
  const _QuickAddChip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _cardWhite,
      borderRadius: BorderRadius.circular(24),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: _waterBlue.withValues(alpha: 0.12),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.local_drink_rounded, color: _waterBlue, size: 18),
              SizedBox(width: 8),
              Text(
                '250 ml',
                style: TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w600,
                    fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MealTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final DateTime? loggedTime;
  final VoidCallback onTap;

  const _MealTile({
    required this.label,
    required this.icon,
    required this.loggedTime,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final checked = loggedTime != null;
    final subtitle =
    checked ? 'Logged at ${_formatTime(loggedTime!)}' : 'Tap to log now';

    return Material(
      color: _cardWhite,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: _waterBlue.withValues(alpha: checked ? 0.12 : 0.05),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: checked
                      ? _waterBlue.withValues(alpha: 0.14)
                      : _skyLow,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: checked ? _waterBlue : _inkMuted,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: _navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: _inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: checked ? _waterBlue : Colors.transparent,
                  border: Border.all(
                    color: checked ? _waterBlue : _inkMuted.withValues(alpha: 0.5),
                    width: 2,
                  ),
                ),
                child: checked
                    ? const Icon(Icons.check_rounded,
                    color: Colors.white, size: 16)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Circle painter with a real animated sine wave surface instead of a flat
/// rectangle, plus a soft glass rim and highlight. The water stays blue.
class CircleWaterPainter extends CustomPainter {
  final double progress; // 0..1
  final double wavePhase; // radians, drives horizontal wave motion

  CircleWaterPainter({required this.progress, required this.wavePhase});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Outer glass rim
    final rimPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          _waterBlue.withValues(alpha: 0.5),
          _waterBlue.withValues(alpha: 0.12)
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6;
    canvas.drawCircle(center, radius - 4, rimPaint);

    // Track (empty background) fill — soft white glass
    final trackPaint = Paint()..color = Colors.white.withValues(alpha: 0.85);
    canvas.drawCircle(center, radius - 8, trackPaint);

    // Clip to inner circle for the water
    canvas.save();
    final clipPath = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius - 8));
    canvas.clipPath(clipPath);

    final double baseline = size.height - (size.height * progress);
    const double waveHeight = 8;
    const double waveLength = 1.4; // cycles across the width

    Path buildWave(double amplitude, double phaseShift) {
      final path = Path();
      path.moveTo(0, baseline);
      for (double x = 0; x <= size.width; x += 4) {
        final y = baseline +
            math.sin((x / size.width * 2 * math.pi * waveLength) +
                wavePhase +
                phaseShift) *
                amplitude;
        path.lineTo(x, y);
      }
      path.lineTo(size.width, size.height);
      path.lineTo(0, size.height);
      path.close();
      return path;
    }

    // Back wave (subtler, offset phase)
    final backWavePaint = Paint()
      ..color = const Color(0xFF6FA8FF).withValues(alpha: 0.55);
    canvas.drawPath(buildWave(waveHeight * 0.7, math.pi / 2), backWavePaint);

    // Front wave with gradient
    final frontWavePaint = Paint()
      ..shader = const LinearGradient(
        colors: [_waterDeep, Color(0xFF4E86F7)],
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
      ).createShader(Rect.fromLTWH(0, baseline - waveHeight, size.width,
          size.height - baseline + waveHeight));
    canvas.drawPath(buildWave(waveHeight, 0), frontWavePaint);

    canvas.restore();

    // Diagonal glass highlight (static shine)
    final shinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    final shinePath = Path()
      ..moveTo(size.width * 0.28, size.height * 0.18)
      ..quadraticBezierTo(
        size.width * 0.15,
        size.height * 0.5,
        size.width * 0.28,
        size.height * 0.78,
      );
    canvas.drawPath(shinePath, shinePaint);
  }

  @override
  bool shouldRepaint(covariant CircleWaterPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.wavePhase != wavePhase;
  }
}