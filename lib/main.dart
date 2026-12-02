import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const MagneticPendulumApp());
}

class MagneticPendulumApp extends StatelessWidget {
  const MagneticPendulumApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Magnetic Pendulum Lab',
      theme: ThemeData.dark(useMaterial3: true),
      home: const PendulumScreen(),
    );
  }
}

class _MagnetNode {
  final Offset pos; // normalized relative to center (-1..1)
  final Color color;
  final String name;

  const _MagnetNode({
    required this.pos,
    required this.color,
    required this.name,
  });
}

class PendulumScreen extends StatefulWidget {
  const PendulumScreen({super.key});

  @override
  State<PendulumScreen> createState() => _PendulumScreenState();
}

class _PendulumScreenState extends State<PendulumScreen> {
  Offset _bobPos = const Offset(0.55, -0.45);
  Offset _bobVel = Offset.zero;
  final List<Offset> _trail = [];

  int _magnetCount = 3;
  double _magnetPower = 0.018;
  double _damping = 0.992;
  bool _isDragging = false;
  String _capturedBy = 'Swinging...';

  Timer? _loop;
  final Random _rng = Random();

  static const List<Color> _magnetColors = [
    Color(0xFFEF4444), // Crimson
    Color(0xFF3B82F6), // Cobalt
    Color(0xFF10B981), // Emerald
    Color(0xFFF59E0B), // Amber
  ];

  static const List<String> _magnetNames = [
    'Red Magnet',
    'Blue Magnet',
    'Green Magnet',
    'Amber Magnet',
  ];

  List<_MagnetNode> get _magnets {
    final list = <_MagnetNode>[];
    const radius = 0.44;
    for (int i = 0; i < _magnetCount; i++) {
      final angle = -pi / 2 + i * (2 * pi / _magnetCount);
      list.add(
        _MagnetNode(
          pos: Offset(cos(angle) * radius, sin(angle) * radius),
          color: _magnetColors[i % _magnetColors.length],
          name: _magnetNames[i % _magnetNames.length],
        ),
      );
    }
    return list;
  }

  @override
  void initState() {
    super.initState();
    _trail.add(_bobPos);
    _loop = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!mounted || _isDragging) return;
      _stepPhysics();
    });
  }

  void _launchRandom() {
    HapticFeedback.lightImpact();
    final angle = _rng.nextDouble() * 2 * pi;
    final dist = 0.58 + _rng.nextDouble() * 0.25;
    setState(() {
      _bobPos = Offset(cos(angle) * dist, sin(angle) * dist);
      _bobVel = Offset(-sin(angle) * 0.012, cos(angle) * 0.012);
      _trail.clear();
      _trail.add(_bobPos);
      _capturedBy = 'Swinging...';
    });
  }

  void _stepPhysics() {
    const subSteps = 4;
    const springK = 0.0085;
    const heightZ = 0.16;

    for (int s = 0; s < subSteps; s++) {
      // Restoring gravity toward center (0, 0)
      Offset force = Offset(-_bobPos.dx * springK, -_bobPos.dy * springK);

      // Inverse-square magnetic attraction
      for (final m in _magnets) {
        final diff = m.pos - _bobPos;
        final distSq =
            diff.dx * diff.dx + diff.dy * diff.dy + heightZ * heightZ;
        final dist = sqrt(distSq);
        final magForce = _magnetPower / (distSq * dist);
        force += Offset(diff.dx * magForce, diff.dy * magForce);
      }

      _bobVel = (_bobVel + force * 0.25) * pow(_damping, 0.25).toDouble();
      _bobPos += _bobVel * 0.25;
    }

    _trail.add(_bobPos);
    if (_trail.length > 260) {
      _trail.removeAt(0);
    }

    // Check if settled near a magnet
    String status = 'Swinging...';
    if (_bobVel.distance < 0.0018) {
      for (final m in _magnets) {
        if ((m.pos - _bobPos).distance < 0.14) {
          status = 'Captured by ${m.name}';
          break;
        }
      }
    }

    setState(() {
      _capturedBy = status;
    });
  }

  Offset _toNorm(Offset local, Size size) {
    final half = min(size.width, size.height) * 0.46;
    return Offset(
      ((local.dx - size.width / 2) / half).clamp(-0.95, 0.95),
      ((local.dy - size.height / 2) / half).clamp(-0.95, 0.95),
    );
  }

  @override
  void dispose() {
    _loop?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0C0F17),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text(
          'Magnetic Pendulum Lab',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: _launchRandom,
            icon: const Icon(Icons.casino_rounded),
            tooltip: 'Random Release',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF151B28),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _capturedBy,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: Color(0xFF38BDF8),
                    ),
                  ),
                  const Text(
                    'Drag bob to release',
                    style: TextStyle(fontSize: 11.5, color: Colors.white54),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final boxSize = Size(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      return GestureDetector(
                        onPanStart: (d) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _isDragging = true;
                            _bobPos = _toNorm(d.localPosition, boxSize);
                            _bobVel = Offset.zero;
                            _trail.clear();
                            _trail.add(_bobPos);
                            _capturedBy = 'Aiming...';
                          });
                        },
                        onPanUpdate: (d) {
                          setState(() {
                            _bobPos = _toNorm(d.localPosition, boxSize);
                            _trail.add(_bobPos);
                            if (_trail.length > 40) _trail.removeAt(0);
                          });
                        },
                        onPanEnd: (_) {
                          HapticFeedback.lightImpact();
                          setState(() {
                            _isDragging = false;
                            _trail.clear();
                            _trail.add(_bobPos);
                            _capturedBy = 'Swinging...';
                          });
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF121722),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.white12,
                              width: 1.5,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: CustomPaint(
                              painter: _PendulumPainter(
                                magnets: _magnets,
                                bobPos: _bobPos,
                                trail: _trail,
                              ),
                              size: Size.infinite,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Magnets:',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                Wrap(
                  spacing: 8,
                  children: [3, 4].map((cnt) {
                    return ChoiceChip(
                      label: Text('$cnt Poles'),
                      selected: _magnetCount == cnt,
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        setState(() => _magnetCount = cnt);
                        _launchRandom();
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const SizedBox(
                  width: 82,
                  child: Text(
                    'Magnetism:',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: _magnetPower,
                    min: 0.008,
                    max: 0.035,
                    onChanged: (v) => setState(() => _magnetPower = v),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                const SizedBox(
                  width: 82,
                  child: Text(
                    'Friction:',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: 1.0 - _damping,
                    min: 0.002,
                    max: 0.025,
                    onChanged: (v) => setState(() => _damping = 1.0 - v),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PendulumPainter extends CustomPainter {
  final List<_MagnetNode> magnets;
  final Offset bobPos;
  final List<Offset> trail;

  _PendulumPainter({
    required this.magnets,
    required this.bobPos,
    required this.trail,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final half = min(size.width, size.height) * 0.46;

    // Subtle concentric rings
    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final r in [0.3, 0.6, 0.9]) {
      canvas.drawCircle(center, half * r, ringPaint);
    }

    // Magnets
    for (final m in magnets) {
      final mp = center + m.pos * half;
      canvas.drawCircle(
        mp,
        24,
        Paint()..color = m.color.withValues(alpha: 0.16),
      );
      canvas.drawCircle(mp, 11, Paint()..color = m.color);
      canvas.drawCircle(
        mp,
        11,
        Paint()
          ..color = Colors.white54
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // Trajectory ribbon
    if (trail.length > 1) {
      for (int i = 1; i < trail.length; i++) {
        final alpha = (i / trail.length) * 0.65;
        canvas.drawLine(
          center + trail[i - 1] * half,
          center + trail[i] * half,
          Paint()
            ..color = const Color(0xFF38BDF8).withValues(alpha: alpha)
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // Suspension wire from center pivot to bob
    final bp = center + bobPos * half;
    canvas.drawLine(
      center,
      bp,
      Paint()
        ..color = Colors.white24
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(center, 4, Paint()..color = Colors.white54);

    // Metallic pendulum bob
    canvas.drawCircle(
      bp,
      15,
      Paint()..color = Colors.white.withValues(alpha: 0.15),
    );
    canvas.drawCircle(bp, 9.5, Paint()..color = const Color(0xFFE2E8F0));
    canvas.drawCircle(bp, 4.5, Paint()..color = const Color(0xFF38BDF8));
  }

  @override
  bool shouldRepaint(covariant _PendulumPainter oldDelegate) => true;
}
