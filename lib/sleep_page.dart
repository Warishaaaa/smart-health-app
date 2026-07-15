import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------------------------------------------------------------------------
// Light indigo "dawn" palette — a soft lavender sky rather than deep space,
// so this page matches the rest of the app while keeping its starfield and
// moon-phase ring signature. Navy text on light, indigo primary, warm amber
// for the wake/alarm side, teal for rest/quality.
// ---------------------------------------------------------------------------
const _skyTop = Color(0xFFEEF0FE);    // pale lavender (top of gradient)
const _skyMid = Color(0xFFE3E7FC);    // soft indigo tint
const _skyLow = Color(0xFFD7DCF8);    // slightly deeper base
const _cardWhite = Color(0xFFFFFFFF);
const _indigo = Color(0xFF3D5AF1);
const _navy = Color(0xFF1F2544);
const _dusk = Color(0xFF8A90A6);      // muted labels
const _dawnAmber = Color(0xFFF2A65A); // alarm / wake accent
const _restTeal = Color(0xFF33B79A);  // rest / quality accent
const _wakeCoral = Color(0xFFE8735F); // stop accent

class SleepEntry {
  final DateTime start;
  final DateTime end;
  final int quality; // 1-5, 0 = unrated

  SleepEntry({required this.start, required this.end, required this.quality});

  Duration get duration => end.difference(start);

  Map<String, dynamic> toJson() => {
    'start': start.toIso8601String(),
    'end': end.toIso8601String(),
    'quality': quality,
  };

  static SleepEntry fromJson(Map<String, dynamic> j) => SleepEntry(
    start: DateTime.parse(j['start']),
    end: DateTime.parse(j['end']),
    quality: j['quality'] ?? 0,
  );
}

class SleepPage extends StatefulWidget {
  const SleepPage({super.key});

  @override
  State<SleepPage> createState() => _SleepPageState();
}

class _SleepPageState extends State<SleepPage> with TickerProviderStateMixin {
  Timer? _timer;
  DateTime? _startTime;
  String _currentTime = '';
  String _greeting = '';
  Duration _liveDuration = Duration.zero;

  TimeOfDay _alarm = const TimeOfDay(hour: 7, minute: 15);
  int _goalMinutes = 480; // 8h default
  List<SleepEntry> _history = [];

  late final AnimationController _twinkle =
  AnimationController(vsync: this, duration: const Duration(seconds: 6))
    ..repeat();
  late final AnimationController _breathe =
  AnimationController(vsync: this, duration: const Duration(seconds: 4))
    ..repeat(reverse: true);

  static const _kAlarmHour = 'alarmHour';
  static const _kAlarmMinute = 'alarmMinute';
  static const _kGoalMinutes = 'sleepGoalMinutes';
  static const _kHistory = 'sleepHistory';
  static const _kSleepStart = 'sleepStart';

  @override
  void initState() {
    super.initState();
    _updateClock();
    _loadAll();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateClock();
      if (_startTime != null) {
        setState(() => _liveDuration = DateTime.now().difference(_startTime!));
      }
    });
  }

  Future<void> _loadAll() async {
    final prefs = await SharedPreferences.getInstance();

    final startStr = prefs.getString(_kSleepStart);
    if (startStr != null) {
      _startTime = DateTime.parse(startStr);
      _liveDuration = DateTime.now().difference(_startTime!);
    }

    _alarm = TimeOfDay(
      hour: prefs.getInt(_kAlarmHour) ?? 7,
      minute: prefs.getInt(_kAlarmMinute) ?? 15,
    );
    _goalMinutes = prefs.getInt(_kGoalMinutes) ?? 480;

    final rawHistory = prefs.getString(_kHistory);
    if (rawHistory != null) {
      final list = jsonDecode(rawHistory) as List<dynamic>;
      _history = list.map((e) => SleepEntry.fromJson(e)).toList();
    }

    if (mounted) setState(() {});
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kHistory,
      jsonEncode(_history.map((e) => e.toJson()).toList()),
    );
  }

  void _updateClock() {
    final now = DateTime.now();
    final hour = now.hour;
    setState(() {
      _currentTime = DateFormat('HH:mm').format(now);
      if (hour >= 18 || hour < 6) {
        _greeting = 'Good night';
      } else if (hour < 11) {
        _greeting = 'Good morning';
      } else {
        _greeting = 'Good afternoon';
      }
    });
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: _indigo,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _startTracking() async {
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSleepStart, now.toIso8601String());
    setState(() {
      _startTime = now;
      _liveDuration = Duration.zero;
    });
    _toast('Tracking started — sleep well');
  }

  Future<void> _stopTracking() async {
    if (_startTime == null) return;
    final start = _startTime!;
    final end = DateTime.now();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kSleepStart);
    setState(() {
      _startTime = null;
      _liveDuration = Duration.zero;
    });

    final quality = await _askQuality(end.difference(start));

    final entry = SleepEntry(start: start, end: end, quality: quality ?? 0);
    setState(() => _history.insert(0, entry));
    await _saveHistory();
  }

  Future<int?> _askQuality(Duration slept) async {
    int selected = 3;
    return showDialog<int>(
      context: context,
      barrierColor: Colors.black45,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Dialog(
              backgroundColor: _cardWhite,
              shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.nightlight_round, color: _indigo, size: 32),
                    const SizedBox(height: 12),
                    Text(
                      'You slept for ${slept.inHours}h ${slept.inMinutes % 60}m',
                      style: const TextStyle(
                          color: _navy, fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'How did it feel?',
                      style: TextStyle(color: _dusk, fontSize: 13),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (i) {
                        final idx = i + 1;
                        final active = idx <= selected;
                        return GestureDetector(
                          onTap: () => setDialogState(() => selected = idx),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(
                              active
                                  ? Icons.brightness_2_rounded
                                  : Icons.brightness_2_outlined,
                              color: active
                                  ? _dawnAmber
                                  : _dusk.withValues(alpha: 0.4),
                              size: 30,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, selected),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _indigo,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text('Save',
                            style: TextStyle(fontWeight: FontWeight.w700)),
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

  Future<void> _editAlarm() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _alarm,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: _indigo,
            onPrimary: Colors.white,
            onSurface: _navy,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kAlarmHour, picked.hour);
    await prefs.setInt(_kAlarmMinute, picked.minute);
    setState(() => _alarm = picked);
  }

  Future<void> _editGoal() async {
    double tempHours = _goalMinutes / 60.0;
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: _cardWhite,
          shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Sleep goal',
                    style: TextStyle(
                        color: _navy,
                        fontSize: 17,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('${tempHours.toStringAsFixed(1)} hours',
                    style: const TextStyle(
                        color: _indigo,
                        fontSize: 26,
                        fontWeight: FontWeight.w800)),
                Slider(
                  value: tempHours,
                  min: 4,
                  max: 10,
                  divisions: 12,
                  activeColor: _indigo,
                  inactiveColor: _dusk.withValues(alpha: 0.25),
                  onChanged: (v) => setDialogState(() => tempHours = v),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () =>
                        Navigator.pop(ctx, (tempHours * 60).round()),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _indigo,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text('Set goal',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kGoalMinutes, result);
    setState(() => _goalMinutes = result);
  }

  void _showHistory() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.bedtime_rounded, color: _indigo, size: 20),
                  const SizedBox(width: 8),
                  const Text('Sleep history',
                      style: TextStyle(
                          color: _navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w700)),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, color: _dusk),
                  ),
                ],
              ),
              if (_history.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child:
                  Text('No nights logged yet.', style: TextStyle(color: _dusk)),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _history.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) {
                      final e = _history[i];
                      final d = e.duration;
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _skyTop,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(DateFormat('EEE, MMM d').format(e.start),
                                    style: const TextStyle(
                                        color: _navy,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13)),
                                const SizedBox(height: 2),
                                Text(
                                  '${DateFormat('HH:mm').format(e.start)} → ${DateFormat('HH:mm').format(e.end)}',
                                  style:
                                  const TextStyle(color: _dusk, fontSize: 12),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Text('${d.inHours}h ${d.inMinutes % 60}m',
                                style: const TextStyle(
                                    color: _restTeal,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13)),
                            const SizedBox(width: 10),
                            Row(
                              children: List.generate(
                                5,
                                    (s) => Icon(
                                  s < e.quality
                                      ? Icons.brightness_2_rounded
                                      : Icons.brightness_2_outlined,
                                  size: 12,
                                  color: s < e.quality
                                      ? _dawnAmber
                                      : _dusk.withValues(alpha: 0.4),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // Last 7 calendar days (oldest -> newest), summed sleep minutes per day.
  List<double> _weeklyHours() {
    final today = DateTime.now();
    final days = List.generate(7, (i) => today.subtract(Duration(days: 6 - i)));
    return days.map((day) {
      final total = _history
          .where((e) =>
      e.start.year == day.year &&
          e.start.month == day.month &&
          e.start.day == day.day)
          .fold<int>(0, (sum, e) => sum + e.duration.inMinutes);
      return total / 60.0;
    }).toList();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _twinkle.dispose();
    _breathe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _startTime != null
        ? (_liveDuration.inMinutes / _goalMinutes).clamp(0.0, 1.0)
        : (_history.isNotEmpty
        ? (_history.first.duration.inMinutes / _goalMinutes).clamp(0.0, 1.0)
        : 0.0);

    final durationLabel = _startTime != null
        ? '${_liveDuration.inHours}h ${_liveDuration.inMinutes % 60}m ${_liveDuration.inSeconds % 60}s'
        : (_history.isNotEmpty
        ? 'Last night: ${_history.first.duration.inHours}h ${_history.first.duration.inMinutes % 60}m'
        : 'No session yet');

    return Scaffold(
      backgroundColor: _skyTop,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _navy),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.bedtime_rounded, color: _navy),
            tooltip: 'Sleep history',
            onPressed: _showHistory,
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _twinkle,
              builder: (context, _) => CustomPaint(
                painter: _StarfieldPainter(t: _twinkle.value),
                size: Size.infinite,
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  const Text(
                    'TONIGHT\'S REST',
                    style: TextStyle(
                      color: _dusk,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _greeting,
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // ---- Alarm + Goal chips (tappable) ----
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _InfoChip(
                        icon: Icons.alarm_rounded,
                        label: _alarm.format(context),
                        color: _dawnAmber,
                        onTap: _editAlarm,
                      ),
                      const SizedBox(width: 12),
                      _InfoChip(
                        icon: Icons.flag_rounded,
                        label: '${(_goalMinutes / 60).toStringAsFixed(1)}h goal',
                        color: _restTeal,
                        onTap: _editGoal,
                      ),
                    ],
                  ),

                  const SizedBox(height: 30),

                  // ---- Signature: moon-phase progress ring ----
                  AnimatedBuilder(
                    animation: _breathe,
                    builder: (context, child) {
                      final glow = 0.55 + 0.25 * _breathe.value;
                      return Container(
                        width: 220,
                        height: 220,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: _indigo.withValues(
                                  alpha: 0.12 * glow + progress * 0.12),
                              blurRadius: 60,
                              spreadRadius: 6,
                            ),
                          ],
                        ),
                        child: child,
                      );
                    },
                    child: CustomPaint(
                      painter: _MoonPhasePainter(
                          phase: progress,
                          ringColor: _startTime != null ? _restTeal : _indigo),
                      size: const Size(220, 220),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _currentTime,
                              style: const TextStyle(
                                color: _navy,
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              durationLabel,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _startTime != null ? _restTeal : _dusk,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 34),

                  // ---- Start / Stop ----
                  Row(
                    children: [
                      Expanded(
                        child: _PillButton(
                          label: 'Start Tracking',
                          icon: Icons.nightlight_round,
                          color: _indigo,
                          enabled: _startTime == null,
                          onTap: _startTracking,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _PillButton(
                          label: 'Stop Tracking',
                          icon: Icons.wb_twilight_rounded,
                          color: _wakeCoral,
                          enabled: _startTime != null,
                          onTap: _stopTracking,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 36),

                  // ---- Weekly chart ----
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'THIS WEEK',
                      style: TextStyle(
                        color: _dusk,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                    decoration: BoxDecoration(
                      color: _cardWhite,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: _indigo.withValues(alpha: 0.06),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: SizedBox(
                      height: 140,
                      child: _WeeklyBarChart(
                          hours: _weeklyHours(),
                          goalHours: _goalMinutes / 60.0),
                    ),
                  ),

                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Signature element: the ring's fill behaves like a moon phase — a sliver
// at the start of a session, a full glowing disc once the goal is met.
// ---------------------------------------------------------------------------
class _MoonPhasePainter extends CustomPainter {
  final double phase; // 0..1
  final Color ringColor;

  _MoonPhasePainter({required this.phase, required this.ringColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Track ring
    final trackPaint = Paint()
      ..color = _indigo.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius - 6, trackPaint);

    // Progress ring
    final progressPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 6),
      -math.pi / 2,
      2 * math.pi * phase,
      false,
      progressPaint,
    );

    // Moon disc with phase shadow (classic two-circle mask trick). On the
    // light theme the "lit" moon is indigo-tinted and the shadow is the sky.
    final moonRadius = radius - 34;
    final moonCenter = center;

    canvas.saveLayer(
        Rect.fromCircle(center: moonCenter, radius: moonRadius + 2), Paint());
    final discPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          _indigo.withValues(alpha: 0.85),
          _indigo.withValues(alpha: 0.6),
        ],
      ).createShader(Rect.fromCircle(center: moonCenter, radius: moonRadius));
    canvas.drawCircle(moonCenter, moonRadius, discPaint);

    final shadowDx = moonRadius * 2 * (1 - 2 * phase);
    final shadowPaint = Paint()
      ..color = _skyLow
      ..blendMode = BlendMode.dstOut;
    canvas.drawCircle(
        moonCenter.translate(shadowDx, 0), moonRadius * 1.02, shadowPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MoonPhasePainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.ringColor != ringColor;
}

class _StarfieldPainter extends CustomPainter {
  final double t; // 0..1 loop for twinkle
  static final List<_Star> _stars = List.generate(70, (i) {
    final rnd = math.Random(i * 7919);
    return _Star(
        rnd.nextDouble(), rnd.nextDouble(), rnd.nextDouble(), rnd.nextDouble());
  });

  _StarfieldPainter({required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    // Soft light lavender-to-indigo gradient sky.
    final bg = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [_skyTop, _skyMid, _skyLow],
        stops: [0, 0.55, 1],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bg);

    // Stars become soft indigo dots that gently twinkle — subtle on light.
    for (final s in _stars) {
      final twinkle =
          0.4 + 0.6 * (0.5 + 0.5 * math.sin(2 * math.pi * (t + s.seed)));
      final paint = Paint()
        ..color = _indigo.withValues(alpha: 0.06 + 0.16 * s.brightness * twinkle);
      canvas.drawCircle(
        Offset(s.x * size.width, s.y * size.height),
        0.6 + s.brightness * 1.6,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StarfieldPainter oldDelegate) => true;
}

class _Star {
  final double x, y, brightness, seed;
  _Star(this.x, this.y, this.brightness, this.seed);
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _InfoChip(
      {required this.icon,
        required this.label,
        required this.color,
        required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _cardWhite,
      borderRadius: BorderRadius.circular(20),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: _indigo.withValues(alpha: 0.06),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Text(label,
                  style: const TextStyle(
                      color: _navy,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;

  const _PillButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.35,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeeklyBarChart extends StatelessWidget {
  final List<double> hours; // 7 values, oldest -> newest (today last)
  final double goalHours;

  const _WeeklyBarChart({required this.hours, required this.goalHours});

  @override
  Widget build(BuildContext context) {
    final labels = () {
      final today = DateTime.now();
      return List.generate(7, (i) {
        final day = today.subtract(Duration(days: 6 - i));
        return DateFormat('E').format(day).substring(0, 1);
      });
    }();

    final maxY =
        math.max(goalHours, hours.isEmpty ? 0 : hours.reduce(math.max)) + 1.5;

    return BarChart(
      BarChartData(
        maxY: maxY,
        alignment: BarChartAlignment.spaceAround,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        extraLinesData: ExtraLinesData(horizontalLines: [
          HorizontalLine(
            y: goalHours,
            color: _dawnAmber.withValues(alpha: 0.7),
            strokeWidth: 1,
            dashArray: [4, 4],
          ),
        ]),
        titlesData: FlTitlesData(
          leftTitles:
          const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
          const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
          const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (i < 0 || i >= labels.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(labels[i],
                      style: const TextStyle(color: _dusk, fontSize: 11)),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(hours.length, (i) {
          final met = hours[i] >= goalHours && hours[i] > 0;
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: hours[i],
                width: 16,
                borderRadius: BorderRadius.circular(6),
                color: met ? _restTeal : _indigo.withValues(alpha: 0.4),
              ),
            ],
          );
        }),
      ),
    );
  }
}