import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// ---------------------------------------------------------------------------
// Light indigo theme palette — white cards on a soft lavender page, deep
// indigo primary, muted navy text. Kept in sync with heart_rate_page.dart.
// The old warm-metal names are remapped so the whole file re-skins without
// touching layout or logic.
// ---------------------------------------------------------------------------
const _pageBg = Color(0xFFF4F5FB);      // soft lavender page background
const _caseDark = Color(0xFFFFFFFF);     // card surface (was dark case)
const _caseDarker = Color(0xFFF4F5FB);   // page / recessed surface
const _dialIvory = Color(0xFF1F2544);    // primary text (navy)
const _brass = Color(0xFF3D5AF1);        // primary accent (indigo)
const _brassBright = Color(0xFF3D5AF1);  // bright accent (indigo)
const _redline = Color(0xFFFF4B6E);      // over-goal / stop accent
const _mossGreen = Color(0xFF3D5AF1);    // "on pace" — indigo to match mockup
const _inkMuted = Color(0xFF8A90A6);     // muted labels
const _indigoSoft = Color(0xFFE8ECFE);   // soft indigo fill

const double _stepIntervalSeconds = 1.5; // simulated cadence while tracking
const double _strideMeters = 0.762; // avg stride length used for distance
const double _kcalPerStep = 0.04; // rough calorie estimate per step

String _dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class StepsPage extends StatefulWidget {
  const StepsPage({super.key});

  @override
  State<StepsPage> createState() => _StepsPageState();
}

class _StepsPageState extends State<StepsPage> with TickerProviderStateMixin {
  int _steps = 0;
  double _elapsedSeconds = 0; // cumulative tracked seconds (across pauses)
  int _goal = 10000;

  Timer? _timer;
  DateTime? _startTime;
  bool _isTracking = false;

  int _baseSteps = 0;
  double _baseElapsedSeconds = 0;
  double _sessionElapsedSeconds = 0; // for live pace while tracking

  Map<String, dynamic> _history = {}; // dateKey -> steps (int)
  String _todayKey = _dateKey(DateTime.now());

  late final AnimationController _needleController =
  AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
  double _needleFrom = 0;
  double _needleTo = 0;

  static const _kSteps = 'steps';
  static const _kElapsed = 'elapsedSeconds';
  static const _kTracking = 'isTracking';
  static const _kBaseSteps = 'baseSteps';
  static const _kBaseElapsed = 'baseElapsedSeconds';
  static const _kStartTime = 'startTime';
  static const _kGoal = 'stepGoal';
  static const _kHistory = 'stepHistory';

  double get _progress => _goal <= 0 ? 0 : (_steps / _goal).clamp(0.0, 1.0);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();

    _isTracking = prefs.getBool(_kTracking) ?? false;
    _steps = prefs.getInt(_kSteps) ?? 0;
    _elapsedSeconds = prefs.getDouble(_kElapsed) ?? 0;
    _baseSteps = prefs.getInt(_kBaseSteps) ?? _steps;
    _baseElapsedSeconds = prefs.getDouble(_kBaseElapsed) ?? _elapsedSeconds;
    _goal = prefs.getInt(_kGoal) ?? 10000;

    final rawHistory = prefs.getString(_kHistory);
    if (rawHistory != null) _history = jsonDecode(rawHistory) as Map<String, dynamic>;

    if (_isTracking) {
      final startStr = prefs.getString(_kStartTime);
      if (startStr != null) {
        _startTime = DateTime.parse(startStr);
        _resumeTimer();
      } else {
        _isTracking = false;
      }
    }

    _needleTo = _progress;
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kSteps, _steps);
    await prefs.setDouble(_kElapsed, _elapsedSeconds);
    await prefs.setBool(_kTracking, _isTracking);
    await prefs.setInt(_kBaseSteps, _baseSteps);
    await prefs.setDouble(_kBaseElapsed, _baseElapsedSeconds);
    await prefs.setInt(_kGoal, _goal);
    if (_isTracking && _startTime != null) {
      await prefs.setString(_kStartTime, _startTime!.toIso8601String());
    }
    _history[_todayKey] = _steps;
    await prefs.setString(_kHistory, jsonEncode(_history));
  }

  Future<void> _logToFirestore(int steps) async {
    await FirebaseFirestore.instance.collection('steps').add({
      'steps': steps,
      'date': DateTime.now(),
    });
  }

  void _animateNeedle() {
    _needleFrom = _needleController.isAnimating
        ? Tween<double>(begin: _needleFrom, end: _needleTo).animate(_needleController).value
        : _needleTo;
    _needleTo = _progress;
    _needleController.forward(from: 0);
  }

  void _resumeTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!_isTracking || _startTime == null) return;
      final sessionElapsed = DateTime.now().difference(_startTime!).inMilliseconds / 1000.0;
      final newSteps = _baseSteps + (sessionElapsed / _stepIntervalSeconds).floor();
      final newElapsed = _baseElapsedSeconds + sessionElapsed;

      if (newSteps != _steps || newElapsed != _elapsedSeconds) {
        setState(() {
          _steps = newSteps;
          _elapsedSeconds = newElapsed;
          _sessionElapsedSeconds = sessionElapsed;
          _animateNeedle();
        });
        _save();
      }
    });
  }

  void _start() {
    if (_isTracking) return;
    _baseSteps = _steps;
    _baseElapsedSeconds = _elapsedSeconds;
    setState(() {
      _isTracking = true;
      _startTime = DateTime.now();
      _sessionElapsedSeconds = 0;
    });
    _save();
    _resumeTimer();
  }

  Future<void> _stop() async {
    _timer?.cancel();
    setState(() => _isTracking = false);
    await _save();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kStartTime);
    await _logToFirestore(_steps);
  }

  Future<void> _reset() async {
    _timer?.cancel();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kStartTime);
    _history.remove(_todayKey);
    await prefs.setString(_kHistory, jsonEncode(_history));
    setState(() {
      _isTracking = false;
      _steps = 0;
      _elapsedSeconds = 0;
      _baseSteps = 0;
      _baseElapsedSeconds = 0;
      _sessionElapsedSeconds = 0;
      _startTime = null;
      _needleFrom = _needleTo;
      _needleTo = 0;
    });
    _needleController.forward(from: 0);
    await _save();
  }

  Future<void> _editGoal() async {
    double temp = _goal.toDouble();
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: _caseDark,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Daily step goal',
                    style: TextStyle(color: _dialIvory, fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('${temp.round()} steps',
                    style: const TextStyle(color: _brassBright, fontSize: 26, fontWeight: FontWeight.w800)),
                Slider(
                  value: temp,
                  min: 2000,
                  max: 20000,
                  divisions: 36,
                  activeColor: _brassBright,
                  inactiveColor: _indigoSoft,
                  onChanged: (v) => setDialogState(() => temp = v),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(ctx, temp.round()),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _brassBright,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    child: const Text('Set goal', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result == null) return;
    setState(() {
      _goal = result;
      _needleTo = _progress;
    });
    _needleController.forward(from: 0);
    await _save();
  }

  int _currentStreak() {
    int streak = 0;
    DateTime day = DateTime.now();
    while (true) {
      final key = _dateKey(day);
      final steps = (_history[key] as int?) ?? (key == _todayKey ? _steps : 0);
      if (steps >= _goal && _goal > 0) {
        streak++;
        day = day.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  List<int> _weeklySteps() {
    final today = DateTime.now();
    return List.generate(7, (i) {
      final day = today.subtract(Duration(days: 6 - i));
      final key = _dateKey(day);
      if (key == _todayKey) return _steps;
      return (_history[key] as int?) ?? 0;
    });
  }

  void _showHistory() {
    final entries = _history.entries.where((e) => e.key != _todayKey).toList()
      ..sort((a, b) => b.key.compareTo(a.key));

    showModalBottomSheet(
      context: context,
      backgroundColor: _caseDark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.directions_walk_rounded, color: _dialIvory, size: 20),
                  const SizedBox(width: 8),
                  const Text('Walk history',
                      style: TextStyle(color: _dialIvory, fontSize: 18, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded, color: _inkMuted),
                  ),
                ],
              ),
              if (entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text('No previous days logged yet.', style: TextStyle(color: _inkMuted)),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) {
                      final key = entries[i].key;
                      final steps = entries[i].value as int;
                      final parts = key.split('-');
                      final d = DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
                      final met = steps >= _goal;
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: _pageBg,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Text(DateFormat('EEE, MMM d').format(d),
                                style: const TextStyle(
                                    color: _dialIvory, fontWeight: FontWeight.w700, fontSize: 13)),
                            const Spacer(),
                            Icon(met ? Icons.check_circle_rounded : Icons.remove_circle_outline_rounded,
                                size: 14, color: met ? _mossGreen : _inkMuted),
                            const SizedBox(width: 6),
                            Text('$steps steps',
                                style: TextStyle(
                                    color: met ? _mossGreen : _inkMuted,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13)),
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

  @override
  void dispose() {
    _timer?.cancel();
    _needleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final distanceKm = (_steps * _strideMeters) / 1000.0;
    final calories = (_steps * _kcalPerStep).round();
    final paceStepsPerMin = (_isTracking && _sessionElapsedSeconds > 0)
        ? ((_steps - _baseSteps) / (_sessionElapsedSeconds / 60.0))
        : 0.0;
    final streak = _currentStreak();

    return Scaffold(
      backgroundColor: _pageBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: _dialIvory),
        title: const Text('Steps', style: TextStyle(color: _dialIvory, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: const Icon(Icons.list_alt_rounded),
            tooltip: 'Walk history',
            onPressed: _showHistory,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _InfoChip(
                    icon: Icons.flag_rounded,
                    label: '$_goal goal',
                    color: _brassBright,
                    onTap: _editGoal,
                  ),
                  const SizedBox(width: 12),
                  _InfoChip(
                    icon: Icons.local_fire_department_rounded,
                    label: '$streak day streak',
                    color: streak > 0 ? _redline : _inkMuted,
                    onTap: null,
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // ---- Instrument panel (white card) ----
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: _caseDark,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(color: _brass.withOpacity(0.08), blurRadius: 24, offset: const Offset(0, 10)),
                  ],
                ),
                child: Column(
                  children: [
                    AnimatedBuilder(
                      animation: _needleController,
                      builder: (context, child) {
                        final v = _needleFrom + (_needleTo - _needleFrom) * Curves.easeOutCubic.transform(_needleController.value);
                        return CustomPaint(
                          painter: _GaugePainter(progress: v, overGoal: _steps >= _goal),
                          size: const Size(double.infinity, 190),
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    _OdometerDigits(value: _steps, minDigits: 6),
                    const SizedBox(height: 4),
                    const Text('STEPS TODAY',
                        style: TextStyle(color: _inkMuted, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 2)),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        _StatCell(label: 'Distance', value: '${distanceKm.toStringAsFixed(2)} km'),
                        _dividerCell(),
                        _StatCell(label: 'Calories', value: '$calories kcal'),
                        _dividerCell(),
                        _StatCell(
                          label: 'Pace',
                          value: _isTracking ? '${paceStepsPerMin.toStringAsFixed(0)}/min' : '—',
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 26),

              Row(
                children: [
                  Expanded(
                    child: _PillButton(
                      label: 'Start',
                      icon: Icons.play_arrow_rounded,
                      color: _mossGreen,
                      enabled: !_isTracking,
                      onTap: _start,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PillButton(
                      label: 'Stop',
                      icon: Icons.pause_rounded,
                      color: _redline,
                      enabled: _isTracking,
                      onTap: _stop,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PillButton(
                      label: 'Reset',
                      icon: Icons.refresh_rounded,
                      color: _inkMuted,
                      enabled: _steps > 0 || _isTracking,
                      onTap: _reset,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 32),

              Align(
                alignment: Alignment.centerLeft,
                child: Text('THIS WEEK',
                    style: TextStyle(color: _inkMuted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 2)),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                decoration: BoxDecoration(
                  color: _caseDark,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(color: _brass.withOpacity(0.06), blurRadius: 18, offset: const Offset(0, 8)),
                  ],
                ),
                child: SizedBox(
                  height: 150,
                  child: _WeeklyStepsChart(steps: _weeklySteps(), goal: _goal),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dividerCell() => Container(width: 1, height: 34, color: _inkMuted.withOpacity(0.15));
}

// ---------------------------------------------------------------------------
// Analog pedometer gauge — needle sweeps 0 -> goal, redlining once exceeded.
// Retuned for a light dial: ivory face is now a soft indigo-tinted face.
// ---------------------------------------------------------------------------
class _GaugePainter extends CustomPainter {
  final double progress; // 0..1(+)
  final bool overGoal;

  _GaugePainter({required this.progress, required this.overGoal});

  static const _startAngle = math.pi * 0.75; // 135deg
  static const _sweepAngle = math.pi * 1.5; // 270deg

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 10);
    final radius = math.min(size.width / 2 - 20, size.height - 30);

    // Dial face — soft indigo tint on the light card
    final facePaint = Paint()..color = _indigoSoft.withOpacity(0.55);
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), 0, 2 * math.pi, true, facePaint..style = PaintingStyle.fill);

    // Tick marks
    for (int i = 0; i <= 10; i++) {
      final angle = _startAngle + _sweepAngle * (i / 10);
      final isMajor = i % 5 == 0;
      final outer = Offset(center.dx + radius * 0.92 * math.cos(angle), center.dy + radius * 0.92 * math.sin(angle));
      final inner = Offset(
          center.dx + radius * (isMajor ? 0.74 : 0.82) * math.cos(angle),
          center.dy + radius * (isMajor ? 0.74 : 0.82) * math.sin(angle));
      final tickPaint = Paint()
        ..color = i >= 8 ? _redline : _brass
        ..strokeWidth = isMajor ? 3 : 1.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(inner, outer, tickPaint);
    }

    // Needle
    final clamped = progress.clamp(0.0, 1.15);
    final needleAngle = _startAngle + _sweepAngle * (clamped / 1.0).clamp(0.0, 1.0);
    final needleLen = radius * 0.72;
    final needleColor = overGoal ? _redline : _brassBright;
    final needlePaint = Paint()
      ..color = needleColor
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center,
      Offset(center.dx + needleLen * math.cos(needleAngle), center.dy + needleLen * math.sin(needleAngle)),
      needlePaint,
    );

    // Hub
    canvas.drawCircle(center, 8, Paint()..color = Colors.white);
    canvas.drawCircle(center, 8, Paint()
      ..color = needleColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.overGoal != overGoal;
}

/// Rolling odometer-style digit display for the step count.
class _OdometerDigits extends StatelessWidget {
  final int value;
  final int minDigits;

  const _OdometerDigits({required this.value, required this.minDigits});

  @override
  Widget build(BuildContext context) {
    final str = value.toString().padLeft(minDigits, '0');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _indigoSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _brass.withOpacity(0.35), width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: str.split('').asMap().entries.map((entry) {
          final i = entry.key;
          final digit = entry.value;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, animation) => ClipRect(
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0, 0.6), end: Offset.zero).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              ),
            ),
            child: Text(
              digit,
              key: ValueKey('$i-$digit-${str.substring(0, i)}'),
              style: const TextStyle(
                color: _brassBright,
                fontSize: 30,
                fontWeight: FontWeight.w800,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  final String label;
  final String value;
  const _StatCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: const TextStyle(color: _dialIvory, fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: _inkMuted, fontSize: 10, letterSpacing: 0.5)),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _InfoChip({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _caseDark,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(color: _dialIvory, fontSize: 12.5, fontWeight: FontWeight.w600)),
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
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white, size: 18),
                const SizedBox(height: 2),
                Text(label, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeeklyStepsChart extends StatelessWidget {
  final List<int> steps; // 7 values oldest -> newest
  final int goal;

  const _WeeklyStepsChart({required this.steps, required this.goal});

  @override
  Widget build(BuildContext context) {
    final labels = () {
      final today = DateTime.now();
      return List.generate(7, (i) {
        final day = today.subtract(Duration(days: 6 - i));
        return DateFormat('E').format(day).substring(0, 1);
      });
    }();

    final maxY = (math.max(goal, steps.isEmpty ? 0 : steps.reduce(math.max)) * 1.15);

    return BarChart(
      BarChartData(
        maxY: maxY.toDouble(),
        alignment: BarChartAlignment.spaceAround,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        extraLinesData: ExtraLinesData(horizontalLines: [
          HorizontalLine(y: goal.toDouble(), color: _brass.withOpacity(0.7), strokeWidth: 1, dashArray: [4, 4]),
        ]),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (i < 0 || i >= labels.length) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(labels[i], style: const TextStyle(color: _inkMuted, fontSize: 11)),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(steps.length, (i) {
          final met = steps[i] >= goal && steps[i] > 0;
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: steps[i].toDouble(),
                width: 16,
                borderRadius: BorderRadius.circular(6),
                color: met ? _mossGreen : _brass.withOpacity(0.4),
              ),
            ],
          );
        }),
      ),
    );
  }
}