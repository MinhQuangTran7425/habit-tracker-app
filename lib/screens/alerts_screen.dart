import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:habit_tracker_port/state/habits_provider.dart';

const _DAY_NAMES = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"];

// ─── Alert model ────────────────────────────────────────────────────────────

class _Alert {
  final String id;
  final String type;
  final String title;
  final String description;
  final IconData icon;
  final String time;
  final Color color;
  final Color bg;
  final VoidCallback action;

  const _Alert({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.icon,
    required this.time,
    required this.color,
    required this.bg,
    required this.action,
  });
}

// ─── Helpers ─────────────────────────────────────────────────────────────────

DateTime _parseTimeToToday(String timeStr) {
  final parts = timeStr.split(':').map(int.parse).toList();
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, parts[0], parts[1]);
}

// ─── Screen ──────────────────────────────────────────────────────────────────

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({Key? key}) : super(key: key);

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  late DateTime _currentTime;
  late final _ticker;

  // FIX BUG #1: theo dõi id alert đã được mark seen trong lần build gần nhất
  // để tránh gọi markAlertSeen lặp lại liên tục mỗi khi widget rebuild.
  List<String> _lastMarkedIds = [];

  @override
  void initState() {
    super.initState();
    _currentTime = DateTime.now();
    // Update every minute like the React useEffect
    _ticker = Stream.periodic(const Duration(minutes: 1)).listen((_) {
      if (mounted) setState(() => _currentTime = DateTime.now());
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  List<_Alert> _buildAlerts(BuildContext context,HabitsProvider provider) {
    final todayStr = _DAY_NAMES[_currentTime.weekday % 7];
    final todayHabits =
        provider.habits.where((h) => h.days.contains(todayStr)).toList();

    // ── completable habits (mirrors JS logic) ────────────────────────────
    final uncompletedHabits =
        todayHabits.where((h) => !h.completedDays.contains(todayStr)).toList();

    final completableHabits = uncompletedHabits.where((habit) {
      final timeParts = habit.time.split(' - ');
      if (timeParts.length != 2) return true;

      final endTime = _parseTimeToToday(timeParts[1]);
      if (_currentTime.isAfter(endTime)) {
        final minutesLate = _currentTime.difference(endTime).inMinutes;
        final penalty = 6 + (minutesLate ~/ 60) * 6;
        final totalPoints =
            habit.pointsFitness + habit.pointsWisdom + habit.pointsSpirit;
        if (totalPoints - penalty <= 0) return false;
      }
      return true;
    }).toList();

    final alerts = <_Alert>[];

    // ── Summary alert ────────────────────────────────────────────────────
    if (completableHabits.isNotEmpty) {
      alerts.add(_Alert(
        id: 'summary-${_currentTime.toIso8601String().split('T')[0]}',
        type: 'summary',
        title:
            'You have ${completableHabits.length} activities left to complete',
        description: 'Stay focused and maintain your balance today.',
        icon: Icons.calendar_today_rounded,
        time: 'Today',
        color: const Color(0xFFF43F5E), // rose-500
        bg: const Color(0xFFFFF1F2), // rose-50
        action: () {
          provider.setSelectedDay(todayStr);
          Navigator.of(context).popUntil((route) => route.isFirst);;
        },
      ));
    }

    // ── Per-habit alerts ─────────────────────────────────────────────────
    for (final habit in todayHabits) {
      final isCompleted = habit.completedDays.contains(todayStr);
      if (isCompleted) continue;

      final timeParts = habit.time.split(' - ');
      if (timeParts.length != 2) continue;

      final startTime = _parseTimeToToday(timeParts[0]);
      final endTime = _parseTimeToToday(timeParts[1]);

      final diffStartMins = startTime.difference(_currentTime).inSeconds / 60.0;
      final diffEndMins = endTime.difference(_currentTime).inSeconds / 60.0;

      if (diffEndMins < 0) {
        // Missed / overdue
        alerts.add(_Alert(
          id: 'missed-${habit.id}',
          type: 'end',
          title: 'Missed: ${habit.name}',
          description: 'Ended at ${timeParts[1]}. Still time to do it?',
          icon: Icons.warning_amber_rounded,
          time: 'Overdue',
          color: const Color(0xFFEF4444), // red-500
          bg: const Color(0xFFFEF2F2), // red-50
          action: () {
            provider.setSelectedDay(todayStr);
            provider.setHighlightedHabit(habit.id);
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
        ));
      } else if (diffStartMins <= 0 && diffEndMins >= 0) {
        // Ongoing now
        alerts.add(_Alert(
          id: 'ongoing-${habit.id}',
          type: 'start',
          title: 'Happening Now: ${habit.name}',
          description:
              'Ends at ${timeParts[1]}. You have ${diffEndMins.ceil()} mins left!',
          icon: Icons.notifications_rounded,
          time: 'Now',
          color: const Color(0xFF22C55E), // green-500
          bg: const Color(0xFFF0FDF4), // green-50
          action: () {
            provider.setSelectedDay(todayStr);
            provider.setHighlightedHabit(habit.id);
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
        ));
      } else if (diffStartMins > 0 && diffStartMins <= 60) {
        // Starting soon (within 1 hour)
        alerts.add(_Alert(
          id: 'upcoming-${habit.id}',
          type: 'start',
          title: 'Starting Soon: ${habit.name}',
          description:
              'Starts at ${timeParts[0]} (in ${diffStartMins.ceil()} mins)',
          icon: Icons.access_time_rounded,
          time: 'Soon',
          color: const Color(0xFFF97316), // orange-500
          bg: const Color(0xFFFFF7ED), // orange-50
          action: () {
            provider.setSelectedDay(todayStr);
            provider.setHighlightedHabit(habit.id);
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
        ));
      } else {
        // Later today
        alerts.add(_Alert(
          id: 'later-${habit.id}',
          type: 'start',
          title: 'Later: ${habit.name}',
          description: 'Scheduled from ${habit.time}',
          icon: Icons.access_time_rounded,
          time: timeParts[0],
          color: const Color(0xFF6B7280), // gray-500
          bg: const Color(0xFFF9FAFB), // gray-50
          action: () {
            provider.setSelectedDay(todayStr);
            provider.setHighlightedHabit(habit.id);
            Navigator.of(context).popUntil((route) => route.isFirst);
          },
        ));
      }
    }

    // ── Sort: Today → Now → Overdue → Soon → time string ────────────────
    const orderMap = {'Today': 0, 'Now': 1, 'Overdue': 2, 'Soon': 3};
    alerts.sort((a, b) {
      final aVal = orderMap[a.time] ?? 4;
      final bVal = orderMap[b.time] ?? 4;
      if (aVal != bVal) return aVal.compareTo(bVal);
      return a.time.compareTo(b.time);
    });

    return alerts;
  }

  // FIX BUG #1: mirrors React's useEffect that marks every currently visible
  // alert as "seen" once this tab is opened/rendered, so RootLayout's polling
  // toast/notification doesn't keep re-showing alerts the user already saw
  // here. We only call markAlertSeen for ids we haven't already marked in the
  // current alert set, to avoid redundant writes on every rebuild/tick.
  void _markVisibleAlertsAsSeen(List<_Alert> alerts) {
    final ids = alerts.map((a) => a.id).toList();
    final isSameAsLast =
        ids.length == _lastMarkedIds.length && ids.every(_lastMarkedIds.contains);
    if (isSameAsLast) return;

    _lastMarkedIds = ids;
    final provider = Provider.of<HabitsProvider>(context, listen: false);
    for (final id in ids) {
      provider.markAlertSeen(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<HabitsProvider>(context);
    final alerts = _buildAlerts(context,provider);

    // FIX BUG #1: schedule after the frame so we don't call provider methods
    // mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _markVisibleAlertsAsSeen(alerts);
    });

    return Column(
      children: [
        // ── Header ──────────────────────────────────────────────────────
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.9),
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(40),
              bottomRight: Radius.circular(40),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
            border: const Border(
              bottom: BorderSide(color: Color(0xFFFFE4E6)), // rose-100
            ),
          ),
          padding: EdgeInsets.only(
            top: MediaQuery.of(context).padding.top + 16,
            bottom: 24,
            left: 24,
            right: 24,
          ),
          child: const Center(
            child: Text(
              'ALERTS',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Color(0xFF1F2937), // gray-800
                letterSpacing: 1.5,
              ),
            ),
          ),
        ),

        // ── Alert list ──────────────────────────────────────────────────
        Expanded(
          child: ScrollConfiguration(
            behavior: _NoGlowScrollBehavior(),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 120),
              itemCount: alerts.isEmpty ? 1 : alerts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                if (alerts.isEmpty) return _EmptyState();
                return _AlertCard(alert: alerts[index]);
              },
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Alert card ──────────────────────────────────────────────────────────────

class _AlertCard extends StatelessWidget {
  final _Alert alert;
  const _AlertCard({required this.alert});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: alert.action,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.95),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFFFE4E6)), // rose-100
          boxShadow: const [
            BoxShadow(
              color: Color(0x08000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            // Icon circle
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: alert.bg,
                shape: BoxShape.circle,
              ),
              child: Icon(alert.icon, color: alert.color, size: 24),
            ),
            const SizedBox(width: 16),

            // Text block
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alert.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: Color(0xFF1F2937),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    alert.description,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    alert.time,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: alert.color,
                    ),
                  ),
                ],
              ),
            ),

            // Chevron
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Color(0xFFD1D5DB), // gray-300
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Empty state ─────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.8),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFFFE4E6)),
      ),
      child: const Center(
        child: Text(
          'No upcoming alerts',
          style: TextStyle(
            color: Color(0xFF9CA3AF),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

// ─── Remove overscroll glow (mirrors [&::-webkit-scrollbar]:hidden) ───────────

class _NoGlowScrollBehavior extends ScrollBehavior {
  @override
  Widget buildOverscrollIndicator(
      BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }
}