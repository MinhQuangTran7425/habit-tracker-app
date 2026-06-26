import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'home_screen.dart';
import 'stats_screen.dart';
import 'alerts_screen.dart';
import 'add_edit_habit_screen.dart';
import 'notification_banner.dart';
import 'package:habit_tracker_port/state/habits_provider.dart';
import 'package:habit_tracker_port/services/notifications_service.dart';

class RootLayout extends StatefulWidget {
  const RootLayout({Key? key}) : super(key: key);

  @override
  State<RootLayout> createState() => _RootLayoutState();
}

class _RootLayoutState extends State<RootLayout> {
  int _selectedIndex = 0;
  Timer? _alertTimer;
  bool _checkingAlerts = false;
  int _lastHandledHighlightToken = -1;

  final BannerNotificationController _bannerController =
      BannerNotificationController();

  static const List<Widget> _screens = <Widget>[
    HomeScreen(),
    StatsScreen(),
    AlertsScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(seconds: 2), () => _checkAlerts());
      _alertTimer =
          Timer.periodic(const Duration(minutes: 1), (_) => _checkAlerts());
    });
  }

  @override
  void dispose() {
    _alertTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  Future<void> _checkAlerts() async {
    if (_checkingAlerts) return;
    _checkingAlerts = true;
    try {
      final provider = Provider.of<HabitsProvider>(context, listen: false);
      final now = DateTime.now();
      const DAY_NAMES = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"];
      final todayStr = DAY_NAMES[now.weekday % 7];
      final todayDateStr = now.toIso8601String().split('T').first;

      final todayHabits =
          provider.habits.where((h) => h.days.contains(todayStr)).toList();
      final uncompletedHabits = todayHabits
          .where((h) => !h.completedDays.contains(todayStr))
          .toList();

      // ── Build completableHabits (loại bỏ habit đã hết điểm) ───────────
      final completableHabits = <Habit>[];
      for (final habit in uncompletedHabits) {
        final parts = habit.time.split(' - ');
        if (parts.length != 2) {
          completableHabits.add(habit);
          continue;
        }
        final endParts =
            parts[1].split(':').map((s) => int.tryParse(s) ?? 0).toList();
        final endDate =
            DateTime(now.year, now.month, now.day, endParts[0], endParts[1]);
        if (now.isAfter(endDate)) {
          final minutesLate = now.difference(endDate).inMinutes;
          final penalty = 6 + (minutesLate ~/ 60) * 6;
          final totalPoints =
              habit.pointsFitness + habit.pointsWisdom + habit.pointsSpirit;
          if (totalPoints - penalty > 0) completableHabits.add(habit);
        } else {
          completableHabits.add(habit);
        }
      }

      // ── Build individual alerts (ongoing / upcoming / missed) ─────────
      final potentialAlerts = <Map<String, dynamic>>[];
      for (final habit in uncompletedHabits) {
        final parts = habit.time.split(' - ');
        if (parts.length != 2) continue;
        final startParts =
            parts[0].split(':').map((s) => int.tryParse(s) ?? 0).toList();
        final endParts =
            parts[1].split(':').map((s) => int.tryParse(s) ?? 0).toList();
        final startTime = DateTime(
            now.year, now.month, now.day, startParts[0], startParts[1]);
        final endTime =
            DateTime(now.year, now.month, now.day, endParts[0], endParts[1]);

        final diffStartMins = startTime.difference(now).inMinutes;
        final diffEndMins   = endTime.difference(now).inMinutes;

        if (diffEndMins < 0) {
          potentialAlerts.add({
            'title': 'Missed: ${habit.name}',
            'desc': 'Ended at ${parts[1]}. Still time to do it?',
            'id': 'missed-${habit.id}',
            'habitId': habit.id,
            'priority': 3,
          });
        } else if (diffStartMins <= 0 && diffEndMins >= 0) {
          potentialAlerts.add({
            'title': 'Happening Now: ${habit.name}',
            'desc':
                'Ends at ${parts[1]}. You have ${diffEndMins > 0 ? diffEndMins : 0} mins left!',
            'id': 'ongoing-${habit.id}',
            'habitId': habit.id,
            'priority': 1,
          });
        } else if (diffStartMins > 0 && diffStartMins <= 60) {
          potentialAlerts.add({
            'title': 'Starting Soon: ${habit.name}',
            'desc': 'Starts at ${parts[0]} (in $diffStartMins mins)',
            'id': 'upcoming-${habit.id}',
            'habitId': habit.id,
            'priority': 2,
          });
        }
      }

      // Sắp xếp: ongoing (1) → upcoming (2) → missed (3)
      potentialAlerts.sort(
          (a, b) => (a['priority'] as int).compareTo(b['priority'] as int));

      // ── Gom toàn bộ alerts CHƯA xem vào 1 danh sách ─────────────────
      // Summary (priority 0) đứng đầu nếu chưa xem hôm nay.
      // Sau đó là từng alert riêng lẻ theo thứ tự priority.
      final unseenAlerts = <Map<String, dynamic>>[];

      final summaryId = 'summary-$todayDateStr';
      if (completableHabits.isNotEmpty &&
          !(await provider.hasSeenAlert(summaryId))) {
        unseenAlerts.add({
          'title':
              'You have ${completableHabits.length} activities left to complete',
          'desc': 'Stay focused and maintain your balance today.',
          'id': summaryId,
          'habitId': 'summary',
          'priority': 0,
        });
      }

      for (final alert in potentialAlerts) {
        if (!(await provider.hasSeenAlert(alert['id'] as String))) {
          unseenAlerts.add(alert);
        }
      }

      // Không có gì mới → thoát sớm
      if (unseenAlerts.isEmpty) return;

      // ── 1. In-app banner: chỉ hiện 1 cái (priority cao nhất) ─────────
      // Banner chỉ hiện được 1 lần, nên dùng cái đầu tiên (đã sort).
      if (mounted) {
        final bannerAlert = unseenAlerts.first;
        final habitId = bannerAlert['habitId'] as String;
        _bannerController.show(
          title: bannerAlert['title'] as String,
          description: bannerAlert['desc'] as String,
          icon: habitId == 'summary'
              ? Icons.calendar_today_rounded
              : Icons.notifications_rounded,
          onTap: () {
            provider.setSelectedDay(todayStr);
            if (habitId != 'summary') {
              provider.setHighlightedHabit(habitId);
              setState(() => _selectedIndex = 0);
            } else {
              setState(() => _selectedIndex = 2);
            }
          },
        );
      }

      // ── 2. Push notifications: gửi TỪNG CÁI riêng lẻ ─────────────────
      // Mỗi alert chưa xem → 1 push notification độc lập trên thanh thông
      // báo của điện thoại, với id riêng → không ghi đè nhau.
      // markAlertSeen sau khi gửi để không gửi lại ở lần check kế tiếp.
      for (final alert in unseenAlerts) {
        final id      = alert['id']    as String;
        final title   = alert['title'] as String;
        final desc    = alert['desc']  as String;
        await NotificationsService().showNotification(id.hashCode, title, desc);
        await provider.markAlertSeen(id);
      }
    } catch (e) {
      // ignore errors in alert checking
    } finally {
      _checkingAlerts = false;
    }
  }

  static const double _navBarHeight = 84.0;

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<HabitsProvider>(context);

    final currentToken = provider.highlightedHabitId != null
        ? provider.highlightToken
        : -1;
    if (provider.highlightedHabitId != null &&
        currentToken != _lastHandledHighlightToken) {
      _lastHandledHighlightToken = currentToken;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFDF2F5),
      body: Center(
        child: Container(
          width: 420,
          height: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFFFFFAFA),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.05), blurRadius: 20)
            ],
            border: Border.symmetric(
                horizontal: const BorderSide(color: Color(0xFFFCECEC))),
          ),
          child: Stack(
            children: [
              // ── Background blobs ───────────────────────────────────────
              Positioned(
                top: -40, left: -40,
                child: Container(
                  width: 128, height: 128,
                  decoration: BoxDecoration(
                    color: Colors.pink.shade100.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Positioned(
                top: 240, right: -60,
                child: Container(
                  width: 144, height: 144,
                  decoration: BoxDecoration(
                    color: Colors.pink.shade200.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Positioned(
                bottom: -40, left: 80,
                child: Container(
                  width: 160, height: 160,
                  decoration: BoxDecoration(
                    color: Colors.pink.shade50.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),

              // ── Main content + bottom nav ──────────────────────────────
              Column(
                children: [
                  Expanded(child: _screens[_selectedIndex]),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      padding: const EdgeInsets.symmetric(
                          vertical: 12, horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF43F5E),
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.pink.shade200.withOpacity(0.3),
                            blurRadius: 20,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _NavButton(
                            icon: Icons.home,
                            label: 'Home',
                            selected: _selectedIndex == 0,
                            onTap: () => _onItemTapped(0),
                          ),
                          _NavButton(
                            icon: Icons.bar_chart,
                            label: 'Stats',
                            selected: _selectedIndex == 1,
                            onTap: () => _onItemTapped(1),
                          ),
                          _NavButton(
                            icon: Icons.notifications,
                            label: 'Alerts',
                            selected: _selectedIndex == 2,
                            onTap: () => _onItemTapped(2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // ── FAB – chỉ hiện ở tab Home ──────────────────────────────
              if (_selectedIndex == 0)
                Positioned(
                  right: 24,
                  bottom: _navBarHeight + 16,
                  child: FloatingActionButton(
                    heroTag: 'root_fab',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AddEditHabitScreen(),
                      ),
                    ),
                    backgroundColor: const Color(0xFFF43F5E),
                    elevation: 6,
                    shape: const CircleBorder(),
                    child: const Icon(Icons.add, size: 32, color: Colors.white),
                  ),
                ),

              // ── Banner thông báo trôi từ trên ───────────────────────────
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ValueListenableBuilder<BannerData?>(
                  valueListenable: _bannerController,
                  builder: (context, data, _) {
                    if (data == null) return const SizedBox.shrink();
                    return NotificationBanner(
                      key: ValueKey(data.title + data.description),
                      title: data.title,
                      description: data.description,
                      icon: data.icon,
                      onTap: data.onTap,
                      onDismissed: () => _bannerController.dismiss(),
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
}

// ─── Nav button ───────────────────────────────────────────────────────────────
class _NavButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: selected
                ? Colors.white
                : Colors.pink.shade900.withOpacity(0.5),
            size: 28,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: selected
                  ? Colors.white
                  : Colors.pink.shade900.withOpacity(0.6),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}