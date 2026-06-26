import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:habit_tracker_port/state/habits_provider.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({Key? key}) : super(key: key);

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  // ─── Palette ──────────────────────────────────────────────────────────────
  static const _r500   = Color(0xFFF43F5E);
  static const _r100   = Color(0xFFFFE4E6);
  static const _r50    = Color(0xFFFFF1F2);
  static const _r200   = Color(0xFFFECDD3);
  static const _g800   = Color(0xFF1F2937);
  static const _g700   = Color(0xFF374151);
  static const _g500   = Color(0xFF6B7280);
  static const _g400   = Color(0xFF9CA3AF);
  static const _g50    = Color(0xFFF9FAFB);
  static const _orange50  = Color(0xFFFFF7ED);
  static const _orange100 = Color(0xFFFFEDD5);
  static const _orange600 = Color(0xFFEA580C);
  static const _blue50    = Color(0xFFEFF6FF);
  static const _blue100   = Color(0xFFDBEAFE);
  static const _blue600   = Color(0xFF2563EB);
  static const _yellow50  = Color(0xFFFEFCE8);
  static const _yellow100 = Color(0xFFFEF9C3);
  static const _yellow600 = Color(0xFFCA8A04);
  static const _green100  = Color(0xFFDCFCE7);
  static const _green600  = Color(0xFF16A34A);

  // ─── Sim state (mirrors React local useState) ─────────────────────────────
  late int _simLevel;
  late int _simWeeklyPoints;
  late int _simPastStepPoints;
  late List<Habit> _simHabits;
  late int _simCurrentSteps;

  @override
  void initState() {
    super.initState();
    final p = Provider.of<HabitsProvider>(context, listen: false);
    _simLevel         = p.level;
    _simWeeklyPoints  = p.weeklyPointsAccumulator;
    _simPastStepPoints = p.pastStepPoints;
    _simHabits        = List.from(p.habits);
    _simCurrentSteps  = p.currentSteps;
  }

  // ─── Computed stats (mirrors JS let block) ────────────────────────────────
  _Stats get _stats {
    int totalCompletions = 0;
    int fitnessPoints    = 0;
    int wisdomPoints     = 0;
    int spiritPoints     = 0;

    for (final h in _simHabits) {
      final completions = h.completedDays.length;
      totalCompletions += completions;
      fitnessPoints    += h.pointsFitness * completions;
      wisdomPoints     += h.pointsWisdom  * completions;
      spiritPoints     += h.pointsSpirit  * completions;
    }
    fitnessPoints += _simPastStepPoints;

    return _Stats(
      totalCompletions: totalCompletions,
      fitnessPoints:    fitnessPoints,
      wisdomPoints:     wisdomPoints,
      spiritPoints:     spiritPoints,
    );
  }

  // ─── Simulate end of day ──────────────────────────────────────────────────
  void _simulateEndDay(int dailySteps) {
    final earned = ((min(_simCurrentSteps / dailySteps, 1.0)) * 36).ceil();
    setState(() {
      _simPastStepPoints += earned;
      _simWeeklyPoints   += earned;
      _simCurrentSteps    = 0;
    });
    _showAlert('Simulated: Day ended! Step points tallied, rounded up, and reset for tomorrow.');
  }

  // ─── Simulate end of week ─────────────────────────────────────────────────
  void _simulateEndWeek() {
    final s = _stats;
    final total    = s.totalPoints;
    final maxPts   = max(s.fitnessPoints, max(s.wisdomPoints, s.spiritPoints));
    final minPts   = min(s.fitnessPoints, min(s.wisdomPoints, s.spiritPoints));
    final spread   = maxPts - minPts;
    final isBalanced = spread <= (total * 0.15 + 10) && total > 0;

    int newLevel = _simLevel;
    if (_simWeeklyPoints > 720) {
      newLevel += 1;
    } else if (_simWeeklyPoints < 360) {
      newLevel = max(0, newLevel - 1);
    }
    if (isBalanced) newLevel += 1;

    setState(() {
      _simLevel        = newLevel;
      _simHabits       = _simHabits.map((h) => Habit(
        id: h.id, name: h.name, icon: h.icon, time: h.time,
        days: h.days, completedDays: [],
        pointsFitness: h.pointsFitness,
        pointsWisdom:  h.pointsWisdom,
        pointsSpirit:  h.pointsSpirit,
      )).toList();
      _simPastStepPoints = 0;
      _simWeeklyPoints   = 0;
    });
    _showAlert('Simulated: Week ended! Level recalculated based on Weekly Points, plus a bonus if Well Balanced! Weekly Points reset.');
  }

  void _showAlert(String msg) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        content: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
        ],
      ),
    );
  }

  // ─── Balance message (mirrors JS IIFE) ───────────────────────────────────
  String _balanceMessage(_Stats s) {
    final total = s.totalPoints;
    if (total == 0) {
      return 'A blank slate! Track your first habits today to see your inner balance bloom.';
    }

    final sorted = [
      _StatEntry('Fitness', s.fitnessPoints),
      _StatEntry('Wisdom',  s.wisdomPoints),
      _StatEntry('Spirit',  s.spiritPoints),
    ]..sort((a, b) => b.points.compareTo(a.points));

    final highest = sorted[0];
    final middle  = sorted[1];
    final lowest  = sorted[2];
    final spread  = highest.points - lowest.points;

    int idx(List list) => total % list.length;

    if (spread <= 5) {
      final msgs = [
        'Zen-like harmony! Your mind, body, and spirit are perfectly synchronized. Incredible focus!',
        'A flawless equilibrium. You are mastering the delicate art of balance in every aspect of life.',
        'Your energy is incredibly centered! Keep riding this wave of complete holistic wellness.',
      ];
      return msgs[idx(msgs)];
    }

    if (spread <= (total * 0.15 + 10)) {
      final msgs = [
        "A beautiful synergy! You're keeping all plates spinning with remarkable grace.",
        "Great overall harmony. You're giving love to all aspects of your growth.",
        "Your trinity of stats is glowing nicely together. Keep up the consistent effort!",
      ];
      return msgs[idx(msgs)];
    }

    if (spread >= (total * 0.4 + 20) && highest.points > 0) {
      if (highest.name == 'Fitness') return "You're an unstoppable physical force, but your inner world needs tending. Try some reading or meditation!";
      if (highest.name == 'Wisdom')  return "Your mind is a steel trap of knowledge! Don't forget to move your body and nurture your soul.";
      if (highest.name == 'Spirit')  return "You are radiating profound spiritual energy, but you need to ground it with physical movement and mental challenges.";
    }

    final isDualDominant =
        (highest.points - middle.points) <= (total * 0.1 + 5) &&
        (middle.points  - lowest.points) >  (total * 0.2 + 10);

    if (isDualDominant) {
      if (lowest.name == 'Fitness') return "Your mind and soul are thriving, but your body is craving some movement! Time to sweat a little?";
      if (lowest.name == 'Wisdom')  return "You've got great physical and spiritual vitality! How about picking up a book or learning something new today?";
      if (lowest.name == 'Spirit')  return "Strong body, sharp mind! But your inner spirit needs some quiet reflection or mindfulness to catch up.";
    }

    if (highest.name == 'Fitness') {
      final msgs = [
        "Strong physical energy! You're building a temple, just remember to furnish it with Wisdom and Spirit.",
        "You're crushing the physical realm! Channel some of that momentum into your mental or spiritual goals.",
        "Your vitality is leading the charge! A little extra focus on inner peace or learning would make you unstoppable.",
      ];
      return msgs[idx(msgs)];
    }
    if (highest.name == 'Wisdom') {
      final msgs = [
        "Great intellectual growth! Your brain is doing heavy lifting; give your muscles a turn.",
        "A true scholar's trajectory! Now try taking that bright mind out for a walk or some meditation.",
        "Your wisdom is shining bright! Ground yourself with physical activity and spiritual care.",
      ];
      return msgs[idx(msgs)];
    }
    if (highest.name == 'Spirit') {
      final msgs = [
        "High spiritual resonance! You are profoundly connected, but earth awaits—try a workout or a puzzle.",
        "Your inner peace is flourishing! Balance it out with some intense learning or a good run.",
        "You're walking a very mindful path! Let's bring some physical and intellectual vigor into the mix.",
      ];
      return msgs[idx(msgs)];
    }

    return 'Keep growing! Every action brings you closer to your ideal self.';
  }

  // ─── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<HabitsProvider>(context, listen: false);
    final s = _stats;

    return Column(
      children: [
        // ── Header ──────────────────────────────────────────────────────
        Container(
          decoration: const BoxDecoration(
            color: Color(0xE6FFFFFF),
            borderRadius: BorderRadius.only(
              bottomLeft:  Radius.circular(40),
              bottomRight: Radius.circular(40),
            ),
            border: Border(bottom: BorderSide(color: _r100)),
            boxShadow: [BoxShadow(color: Color(0x0A000000), blurRadius: 8, offset: Offset(0, 2))],
          ),
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 16,
            bottom: 24, left: 24, right: 24,
          ),
          child: const Center(
            child: Text('STATS & PROGRESS',
              style: TextStyle(
                fontSize: 22, fontWeight: FontWeight.w900,
                color: _g800, letterSpacing: 1.5,
              ),
            ),
          ),
        ),

        // ── Scrollable body ─────────────────────────────────────────────
        Expanded(
          child: ScrollConfiguration(
            behavior: _NoGlowScroll(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 120),
              children: [
                _buildLevelCard(s),
                const SizedBox(height: 32),
                _buildWeeklyStatus(s),
                const SizedBox(height: 32),
                _buildBalanceCard(s),
                const SizedBox(height: 32),
                _buildDevTools(provider.dailySteps),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─── Level card ───────────────────────────────────────────────────────────
  Widget _buildLevelCard(_Stats s) => Container(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFFB7185), Color(0xFFE11D48)],
      ),
      borderRadius: BorderRadius.circular(24),
      boxShadow: [BoxShadow(color: _r200.withOpacity(0.7), blurRadius: 12, offset: const Offset(0, 4))],
    ),
    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 32),
    child: Stack(
      children: [
        // Background trophy icon
        Positioned(
          right: -24, bottom: -24,
          child: Icon(Icons.emoji_events, size: 128,
              color: Colors.white.withOpacity(0.1)),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _levelStat('LEVEL', '$_simLevel'),
            Container(width: 1, height: 64, color: Colors.white.withOpacity(0.3)),
            _levelStat('WEEKLY PTS', '$_simWeeklyPoints'),
          ],
        ),
      ],
    ),
  );

  Widget _levelStat(String label, String value) => Column(
    children: [
      Text(label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
              color: Colors.white.withOpacity(0.9), letterSpacing: 1.2)),
      const SizedBox(height: 4),
      Text(value,
          style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Colors.white)),
    ],
  );

  // ─── Weekly status card ───────────────────────────────────────────────────
  Widget _buildWeeklyStatus(_Stats s) => Container(
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(0.95),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: _r100),
      boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 6, offset: Offset(0, 2))],
    ),
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const Text('Weekly Status',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _g800)),
        const SizedBox(height: 16),
        _statRow(
          bg: _g50,
          iconBg: _green100, iconColor: _green600,
          icon: Icons.check_circle_outline,
          label: 'Completed activities',
          value: '${s.totalCompletions}',
          valueColor: _g800,
        ),
        const SizedBox(height: 12),
        _statRow(
          bg: _orange50,
          iconBg: _orange100, iconColor: _orange600,
          icon: Icons.fitness_center,
          label: 'Fitness',
          subLabel: _simPastStepPoints > 0 ? '+$_simPastStepPoints from Steps' : null,
          value: '${s.fitnessPoints}',
          valueColor: _orange600,
        ),
        const SizedBox(height: 12),
        _statRow(
          bg: _blue50,
          iconBg: _blue100, iconColor: _blue600,
          icon: Icons.psychology,
          label: 'Wisdom',
          value: '${s.wisdomPoints}',
          valueColor: _blue600,
        ),
        const SizedBox(height: 12),
        _statRow(
          bg: _yellow50,
          iconBg: _yellow100, iconColor: _yellow600,
          icon: Icons.bolt,
          label: 'Spirit',
          value: '${s.spiritPoints}',
          valueColor: _yellow600,
        ),
      ],
    ),
  );

  Widget _statRow({
    required Color bg, required Color iconBg, required Color iconColor,
    required IconData icon, required String label, String? subLabel,
    required String value, required Color valueColor,
  }) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Container(
              width: 32, height: 32,
              decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(fontWeight: FontWeight.w700, color: _g700)),
                  if (subLabel != null)
                    Text(subLabel,
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700,
                            color: Color(0xFFF97316))),
                ],
              ),
            ),
            Text(value,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: valueColor)),
          ],
        ),
      );

  // ─── Balance card ─────────────────────────────────────────────────────────
  Widget _buildBalanceCard(_Stats s) => Container(
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(0.95),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: _r100),
      boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 6, offset: Offset(0, 2))],
    ),
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const Text('BALANCE LEVEL',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                color: _g500, letterSpacing: 2)),
        const SizedBox(height: 8),
        Text(_balanceMessage(s),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
                color: _g800, height: 1.6)),
        const SizedBox(height: 16),
        // Radar chart replacement: custom triangle painter
        SizedBox(
          height: 256,
          child: _RadarWidget(
            fitness: s.fitnessPoints,
            wisdom:  s.wisdomPoints,
            spirit:  s.spiritPoints,
          ),
        ),
      ],
    ),
  );

  // ─── Developer tools ──────────────────────────────────────────────────────
  Widget _buildDevTools(int dailySteps) => Container(
    decoration: BoxDecoration(
      color: _r50,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: _r100),
    ),
    padding: const EdgeInsets.all(24),
    child: Column(
      children: [
        const Text('Developer Tools (Simulations)',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _g700)),
        const SizedBox(height: 8),
        const Text('Simulate the passage of time to see how Stats behave.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: _g500)),
        const SizedBox(height: 16),
        // End of Day button (white, dark border)
        GestureDetector(
          onTap: () => _simulateEndDay(dailySteps),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _g800, width: 2),
            ),
            alignment: Alignment.center,
            child: const Text('Simulate End of Day',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: _g800)),
          ),
        ),
        const SizedBox(height: 12),
        // End of Week button (dark bg, white text)
        GestureDetector(
          onTap: _simulateEndWeek,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: _g800,
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3))],
            ),
            alignment: Alignment.center,
            child: const Text('Simulate End of Week',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Colors.white)),
          ),
        ),
      ],
    ),
  );
}

// ─── Radar chart (custom painter, replaces recharts RadarChart) ───────────────

class _RadarWidget extends StatelessWidget {
  final int fitness, wisdom, spirit;
  const _RadarWidget({required this.fitness, required this.wisdom, required this.spirit});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _RadarPainter(fitness: fitness, wisdom: wisdom, spirit: spirit),
      child: const SizedBox.expand(),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final int fitness, wisdom, spirit;
  _RadarPainter({required this.fitness, required this.wisdom, required this.spirit});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final maxR = min(cx, cy) * 0.7;

    final maxVal = max(150, max(fitness, max(wisdom, spirit)) + 50).toDouble();

    // 3 axes: top (Fitness), bottom-right (Wisdom), bottom-left (Spirit)
    // angles: -90°, 30°, 150° (in radians)
    const angles = [-pi / 2, pi / 6, 5 * pi / 6];
    final labels  = ['Fitness', 'Wisdom', 'Spirit'];
    final values  = [fitness.toDouble(), wisdom.toDouble(), spirit.toDouble()];

    // Grid circles
    final gridPaint = Paint()
      ..color = const Color(0xFFFCE7F3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (int ring = 1; ring <= 4; ring++) {
      final r = maxR * ring / 4;
      final path = Path();
      for (int i = 0; i < 3; i++) {
        final x = cx + r * cos(angles[i]);
        final y = cy + r * sin(angles[i]);
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      path.close();
      canvas.drawPath(path, gridPaint);
    }

    // Data polygon
    final dataPaint = Paint()
      ..color = const Color(0x66F43F5E)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = const Color(0xFFF43F5E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    final dataPath = Path();
    for (int i = 0; i < 3; i++) {
      final r = maxVal == 0 ? 0.0 : (values[i] / maxVal) * maxR;
      final x = cx + r * cos(angles[i]);
      final y = cy + r * sin(angles[i]);
      i == 0 ? dataPath.moveTo(x, y) : dataPath.lineTo(x, y);
    }
    dataPath.close();
    canvas.drawPath(dataPath, dataPaint);
    canvas.drawPath(dataPath, strokePaint);

    // Labels
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (int i = 0; i < 3; i++) {
      final labelR = maxR + 24;
      final x = cx + labelR * cos(angles[i]);
      final y = cy + labelR * sin(angles[i]);

      tp.text = TextSpan(
        text: labels[i],
        style: const TextStyle(
          color: Color(0xFF4B5563),
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      );
      tp.layout();
      tp.paint(canvas, Offset(x - tp.width / 2, y - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.fitness != fitness || old.wisdom != wisdom || old.spirit != spirit;
}

// ─── Helpers ──────────────────────────────────────────────────────────────────

class _Stats {
  final int totalCompletions, fitnessPoints, wisdomPoints, spiritPoints;
  const _Stats({
    required this.totalCompletions,
    required this.fitnessPoints,
    required this.wisdomPoints,
    required this.spiritPoints,
  });
  int get totalPoints => fitnessPoints + wisdomPoints + spiritPoints;
}

class _StatEntry {
  final String name;
  final int points;
  const _StatEntry(this.name, this.points);
}

class _NoGlowScroll extends ScrollBehavior {
  @override
  Widget buildOverscrollIndicator(
      BuildContext context, Widget child, ScrollableDetails details) => child;
}