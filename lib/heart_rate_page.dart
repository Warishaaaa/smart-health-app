import 'dart:math' as math;
import 'package:flutter/material.dart';

// ---------------------------------------------------------------------------
// Light indigo theme palette — white cards on a soft lavender page,
// deep indigo primary, muted navy text. Shared across health pages.
// ---------------------------------------------------------------------------
const _pageBg = Color(0xFFF4F5FB);
const _cardWhite = Color(0xFFFFFFFF);
const _indigo = Color(0xFF3D5AF1);
const _indigoSoft = Color(0xFFE8ECFE);
const _navy = Color(0xFF1F2544);
const _inkMuted = Color(0xFF8A90A6);

/// Simple in-memory heart rate state, same lightweight pattern as
/// WaterState/MealState. Move to SharedPreferences/Firestore if you want
/// readings to persist across app restarts or sync with the Profile page.
class HeartRateState {
  static int currentBpm = 75;

  // Keeps the last several logged readings for the trend chart.
  static final List<int> history = [70, 74, 78, 72, 76, 75, 75];

  static void logReading(int bpm) {
    currentBpm = bpm;
    history.add(bpm);
    if (history.length > 7) {
      history.removeAt(0);
    }
  }

  static String zoneFor(int bpm) {
    if (bpm < 60) return 'Low';
    if (bpm <= 100) return 'Normal';
    if (bpm <= 140) return 'Elevated';
    return 'High';
  }

  // Zone accent colors, retuned to sit nicely on a light theme.
  static Color colorFor(int bpm) {
    if (bpm < 60) return const Color(0xFF5C6BC0);
    if (bpm <= 100) return const Color(0xFF3D5AF1);
    if (bpm <= 140) return const Color(0xFFFF9F43);
    return const Color(0xFFFF4B6E);
  }
}

class HeartRatePage extends StatefulWidget {
  const HeartRatePage({super.key});

  @override
  State<HeartRatePage> createState() => _HeartRatePageState();
}

class _HeartRatePageState extends State<HeartRatePage>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: _pulseDuration(),
    )..repeat(reverse: true);
  }

  // Faster pulse animation for higher BPM, slower for lower — a small touch
  // that makes the animation actually reflect the number shown.
  Duration _pulseDuration() {
    final bpm = HeartRateState.currentBpm.clamp(40, 180);
    final beatMs = (60000 / bpm).clamp(300, 1200);
    return Duration(milliseconds: beatMs.round());
  }

  void _restartPulse() {
    _pulseController.duration = _pulseDuration();
    _pulseController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _openLogSheet() async {
    int tempBpm = HeartRateState.currentBpm;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final color = HeartRateState.colorFor(tempBpm);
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: _inkMuted.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Log a Reading',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: _navy),
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: Column(
                        children: [
                          Text(
                            '$tempBpm',
                            style: TextStyle(
                              fontSize: 48,
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                          Text(
                            'bpm • ${HeartRateState.zoneFor(tempBpm)}',
                            style: const TextStyle(
                                color: _inkMuted, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: color,
                        inactiveTrackColor: _indigoSoft,
                        thumbColor: color,
                        overlayColor: color.withValues(alpha: 0.2),
                      ),
                      child: Slider(
                        value: tempBpm.toDouble(),
                        min: 40,
                        max: 180,
                        divisions: 140,
                        label: '$tempBpm bpm',
                        onChanged: (val) =>
                            setSheetState(() => tempBpm = val.round()),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: color,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () {
                          setState(() {
                            HeartRateState.logReading(tempBpm);
                            _restartPulse();
                          });
                          Navigator.pop(sheetContext);
                        },
                        child: const Text(
                          'Save Reading',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold),
                        ),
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
    final bpm = HeartRateState.currentBpm;
    final zone = HeartRateState.zoneFor(bpm);
    final color = HeartRateState.colorFor(bpm);
    final avg = (HeartRateState.history.reduce((a, b) => a + b) /
        HeartRateState.history.length)
        .round();
    final lowest = HeartRateState.history.reduce(math.min);
    final highest = HeartRateState.history.reduce(math.max);

    return Scaffold(
      backgroundColor: _pageBg,
      body: SafeArea(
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
                const Icon(Icons.favorite_rounded, color: _indigo, size: 20),
                const SizedBox(width: 6),
                const Text(
                  'Cardiac Health',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Heart Rate',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: _navy,
              ),
            ),
            const SizedBox(height: 34),

            // ---- Pulsing heart + BPM (white card) ----
            Container(
              padding: const EdgeInsets.symmetric(vertical: 30),
              decoration: BoxDecoration(
                color: _cardWhite,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: _indigo.withValues(alpha: 0.06),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Center(
                child: AnimatedBuilder(
                  animation: _pulseController,
                  builder: (context, child) {
                    final scale = 1.0 + (_pulseController.value * 0.15);
                    return Column(
                      children: [
                        Container(
                          width: 220,
                          height: 220,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _indigoSoft.withValues(alpha: 0.5),
                          ),
                          child: Container(
                            width: 170,
                            height: 170,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _indigoSoft,
                              boxShadow: [
                                BoxShadow(
                                  color: color.withValues(
                                      alpha: 0.25 * _pulseController.value),
                                  blurRadius: 30,
                                  spreadRadius: 8 * _pulseController.value,
                                ),
                              ],
                            ),
                            child: Transform.scale(
                              scale: scale,
                              child: Icon(Icons.favorite_rounded,
                                  color: color, size: 82),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          '$bpm',
                          style: const TextStyle(
                            fontSize: 52,
                            fontWeight: FontWeight.w800,
                            color: _navy,
                            height: 1.0,
                          ),
                        ),
                        const Text(
                          'BPM',
                          style: TextStyle(
                            color: _inkMuted,
                            fontSize: 13,
                            letterSpacing: 2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            zone,
                            style: TextStyle(
                              color: color,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),

            const SizedBox(height: 26),

            // ---- Log button ----
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _openLogSheet,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _indigo,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                icon: const Icon(Icons.add_circle_outline_rounded,
                    color: Colors.white),
                label: const Text(
                  'Log New Reading',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14.5),
                ),
              ),
            ),

            const SizedBox(height: 28),

            // ---- Stats row ----
            Row(
              children: [
                Expanded(child: _statCard('Average', '$avg', _indigo)),
                const SizedBox(width: 12),
                Expanded(child: _statCard('Lowest', '$lowest', _indigo)),
                const SizedBox(width: 12),
                Expanded(child: _statCard('Highest', '$highest', _indigo)),
              ],
            ),

            const SizedBox(height: 28),

            // ---- Trend chart ----
            const Text(
              'Recent Trend',
              style: TextStyle(
                color: _navy,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _cardWhite,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: _indigo.withValues(alpha: 0.06),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: SizedBox(
                height: 130,
                child: CustomPaint(
                  size: const Size(double.infinity, 130),
                  painter: TrendChartPainter(
                    values: HeartRateState.history,
                    lineColor: _indigo,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String label, String value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: _cardWhite,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _indigo.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: _inkMuted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

/// Simple smoothed line chart for the last few BPM readings.
class TrendChartPainter extends CustomPainter {
  final List<int> values;
  final Color lineColor;

  TrendChartPainter({required this.values, required this.lineColor});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final maxVal = values.reduce(math.max).toDouble();
    final minVal = values.reduce(math.min).toDouble();
    final range = (maxVal - minVal).abs() < 1 ? 1.0 : (maxVal - minVal);

    final stepX =
    values.length > 1 ? size.width / (values.length - 1) : size.width;

    Offset pointFor(int index) {
      final normalized = (values[index] - minVal) / range;
      final y = size.height - (normalized * (size.height - 20)) - 10;
      return Offset(stepX * index, y);
    }

    // Fill under the line
    final fillPath = Path()..moveTo(0, size.height);
    for (int i = 0; i < values.length; i++) {
      final p = pointFor(i);
      fillPath.lineTo(p.dx, p.dy);
    }
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          lineColor.withValues(alpha: 0.22),
          lineColor.withValues(alpha: 0.0)
        ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    // Line
    final linePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final linePath = Path();
    for (int i = 0; i < values.length; i++) {
      final p = pointFor(i);
      if (i == 0) {
        linePath.moveTo(p.dx, p.dy);
      } else {
        linePath.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(linePath, linePaint);

    // Dots
    final dotPaint = Paint()..color = lineColor;
    for (int i = 0; i < values.length; i++) {
      canvas.drawCircle(
          pointFor(i), i == values.length - 1 ? 5 : 3, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant TrendChartPainter oldDelegate) {
    return oldDelegate.values != values;
  }
}