import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:habit_tracker_port/state/habits_provider.dart';
import 'add_edit_habit_screen.dart';

// ─── Icon map (mirrors React ICONS_MAP) ───────────────────────────────────────
IconData _mapHabitIcon(String name) {
  switch (name) {
    case 'briefcase':    return Icons.work_outline;
    case 'heart':        return Icons.favorite_border;
    case 'star':         return Icons.star_border;
    case 'coffee':       return Icons.coffee;
    case 'moon':         return Icons.nightlight_round;
    case 'sun':          return Icons.wb_sunny_outlined;
    case 'music':        return Icons.music_note;
    case 'book':         return Icons.menu_book;
    case 'target':       return Icons.my_location;
    case 'flame':        return Icons.local_fire_department;
    case 'apple':        return Icons.apple;
    case 'bike':         return Icons.directions_bike;
    case 'camera':       return Icons.camera_alt_outlined;
    case 'rocket':       return Icons.rocket_launch_outlined;
    case 'trendingup':   return Icons.trending_up;
    case 'code':         return Icons.code;
    case 'compass':      return Icons.explore_outlined;
    case 'feather':      return Icons.self_improvement;
    case 'gamepad':      return Icons.sports_esports_outlined;
    case 'footprints':   return Icons.directions_walk;
    case 'graduation':   return Icons.school_outlined;
    case 'headphones':   return Icons.headphones;
    case 'leaf':         return Icons.eco_outlined;
    case 'lightbulb':    return Icons.lightbulb_outline;
    case 'medal':        return Icons.military_tech_outlined;
    case 'mic':          return Icons.mic_none;
    case 'sprout':       return Icons.grass;
    case 'smile':        return Icons.sentiment_satisfied_alt;
    case 'sparkles':     return Icons.auto_awesome;
    case 'trophy':       return Icons.emoji_events_outlined;
    case 'pill':         return Icons.medication_outlined;
    case 'wallet':       return Icons.account_balance_wallet_outlined;
    case 'timer':        return Icons.timer_outlined;
    case 'treepine':     return Icons.park_outlined;
    case 'clock':        return Icons.access_time;
    case 'droplet':      return Icons.water_drop_outlined;
    case 'utensils':     return Icons.restaurant;
    case 'palette':      return Icons.palette_outlined;
    case 'hammer':       return Icons.hardware_outlined;
    case 'pawprint':     return Icons.pets;
    case 'bed':          return Icons.bed_outlined;
    case 'users':        return Icons.group_outlined;
    default:             return Icons.star_border;
  }
}

// ─── Weekly date generator (mirrors React generateWeeklyDates) ────────────────
List<Map<String, dynamic>> generateWeeklyDates() {
  final today = DateTime.now();
  final monday = today.subtract(Duration(days: today.weekday - 1));
  final dayNames = ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'];

  return List.generate(7, (i) {
    final current = monday.add(Duration(days: i));
    String status = 'upcoming';
    if (current.year == today.year &&
        current.month == today.month &&
        current.day == today.day) {
      status = 'current';
    } else if (current.isBefore(today)) {
      status = 'completed';
    }
    return {'day': dayNames[i], 'date': current.day, 'status': status};
  });
}

// ─── HomeScreen ───────────────────────────────────────────────────────────────
class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, GlobalKey> _itemKeys = {};
  String? _lastHighlighted;

  // Re-render every minute so overdue penalties update in real-time
  late final Stream<DateTime> _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Stream.periodic(const Duration(minutes: 1), (_) => DateTime.now());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // ── Penalty logic (mirrors React penalty calculation) ──────────────────────
  // Thiết kế đúng của app: quá giờ vẫn cho tick, chỉ bị trừ dần điểm (6đ mỗi
  // giờ trễ). Tick chỉ bị khoá khi điểm đã trừ về 0 (~10h trễ liên tục).
  // Hàm này trả thêm cờ `isPastEndTime` (đã quá giờ kết thúc hay chưa) chỉ để
  // tham khảo/debug — KHÔNG dùng để quyết định isOverdueAndMissed, vì điều
  // kiện khoá tick chỉ cần dựa vào tổng điểm <= 0 (đúng như thiết kế gốc).
  // Điều thực sự cần đảm bảo là điểm GỐC của habit không bao giờ = 0 ngay từ
  // lúc tạo — đã được xử lý ở add_edit_habit_screen.dart (_distributePoints).
  Map<String, dynamic> _calcPoints({
    required int fitBase,
    required int wisBase,
    required int spiBase,
    required String time,
    required String dayStatus,
    required bool isCompleted,
    required Map<String, dynamic>? earnedPoints,
    required DateTime now,
    required int dayDate,
  }) {
    int fitness = fitBase;
    int wisdom  = wisBase;
    int spirit  = spiBase;
    bool isPastEndTime = false;
    int penalty = 0;

    if (isCompleted && earnedPoints != null) {
      return {
        'fitness': earnedPoints['fitness'] ?? fitBase,
        'wisdom':  earnedPoints['wisdom']  ?? wisBase,
        'spirit':  earnedPoints['spirit']  ?? spiBase,
        'isPastEndTime': false,
        'penalty': 0,
      };
    }

    if (!isCompleted && (dayStatus == 'completed' || dayStatus == 'current')) {
      final timeParts = time.split(' - ');
      if (timeParts.length == 2) {
        final startParts = timeParts[0].split(':').map(int.parse).toList();
        final endParts   = timeParts[1].split(':').map(int.parse).toList();

        var endDate = DateTime(now.year, now.month, now.day,
            endParts[0], endParts[1]);

        if (dayStatus == 'completed') {
          final diff = now.day - dayDate;
          endDate = endDate.subtract(Duration(days: diff > 0 ? diff : diff + 30));
        }

        if (now.isAfter(endDate)) {
          isPastEndTime = true;
          final minutesLate = now.difference(endDate).inMinutes;
          penalty = 6 + (minutesLate ~/ 60) * 6;

          final activeCount = (fitBase > 0 ? 1 : 0) +
                              (wisBase  > 0 ? 1 : 0) +
                              (spiBase  > 0 ? 1 : 0);
          final totalRemaining =
              (fitness + wisdom + spirit - penalty).clamp(0, 999);

          if (activeCount > 0) {
            final perLabel = totalRemaining ~/ activeCount;
            int remainder  = totalRemaining % activeCount;

            if (fitBase > 0) { fitness = perLabel + (remainder-- > 0 ? 1 : 0); }
            if (wisBase  > 0) { wisdom  = perLabel + (remainder-- > 0 ? 1 : 0); }
            if (spiBase  > 0) { spirit  = perLabel + (remainder   > 0 ? 1 : 0); }
          } else {
            fitness = wisdom = spirit = 0;
          }
        }
      }
    }

    return {
      'fitness': fitness,
      'wisdom': wisdom,
      'spirit': spirit,
      'isPastEndTime': isPastEndTime,
      'penalty': penalty,
    };
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<HabitsProvider>(context);
    final days = generateWeeklyDates();
    final now  = DateTime.now();

    final filteredHabits = provider.habits
        .where((h) => h.days.contains(provider.selectedDay) || h.days.isEmpty)
        .toList();

    // Scroll to highlighted habit
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final highlighted = provider.highlightedHabitId;
      if (highlighted != null && highlighted != _lastHighlighted) {
        final key = _itemKeys[highlighted];
        if (key?.currentContext != null) {
          Scrollable.ensureVisible(key!.currentContext!,
              duration: const Duration(milliseconds: 400), alignment: 0.3);
          _lastHighlighted = highlighted;
        }
      }
    });

    return SafeArea(
      child: Stack(
        children: [
          Column(
            children: [
              // ── "This week" header ─────────────────────────────────────────
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withOpacity(0.6),
                      Colors.white.withOpacity(0.0),
                    ],
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'This week',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: days.map((d) {
                        final isSelected = provider.selectedDay == d['day'];
                        final dayHabits = provider.habits
                            .where((h) => h.days.contains(d['day']))
                            .toList();
                        final allCompleted = dayHabits.isNotEmpty &&
                            dayHabits.every(
                                (h) => h.completedDays.contains(d['day']));

                        return GestureDetector(
                          onTap: () => provider.setSelectedDay(d['day']),
                          child: Container(
                            width: 48,
                            height: 64,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFFF43F5E)
                                  : d['status'] == 'completed'
                                      ? Colors.white
                                      : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                              border: isSelected
                                  ? null
                                  : Border.all(color: const Color(0xFFFFF1F2)),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFFFDA4AF)
                                            .withOpacity(0.5),
                                        blurRadius: 8,
                                        offset: const Offset(0, 4),
                                      )
                                    ]
                                  : null,
                            ),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      d['day'],
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: isSelected
                                            ? Colors.white
                                            : Colors.grey[400],
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${d['date']}',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? Colors.white
                                            : const Color(0xFF1F2937),
                                      ),
                                    ),
                                  ],
                                ),
                                if (allCompleted)
                                  Positioned(
                                    bottom: 6,
                                    child: Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? Colors.white
                                            : Colors.green.shade400,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

              // ── Steps card ─────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.95),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFFFFF1F2)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFECDD3).withOpacity(0.5),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(children: [
                            const Icon(Icons.directions_walk,
                                size: 20, color: Color(0xFFF43F5E)),
                            const SizedBox(width: 8),
                            const Text(
                              'Steps',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1F2937),
                              ),
                            ),
                          ]),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                '${provider.currentSteps}',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF1F2937),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '/ ${provider.dailySteps}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF9CA3AF),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 6,
                          thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 8),
                          overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 16),
                          activeTrackColor: const Color(0xFFF43F5E),
                          inactiveTrackColor: const Color(0xFFFFE4E6),
                          thumbColor: const Color(0xFFF43F5E),
                          overlayColor:
                              const Color(0xFFF43F5E).withOpacity(0.2),
                        ),
                        child: Slider(
                          value: provider.dailySteps.toDouble(),
                          min: 5000,
                          max: 10000,
                          divisions: 50,
                          onChanged: (v) => provider.setDailySteps(v.toInt()),
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: const [
                          Text('5000',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF9CA3AF))),
                          Text('10000',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF9CA3AF))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // ── FIX: Cảnh báo khi chưa có quyền GPS ─────────────────────
              // Theo yêu cầu: nếu không có quyền vị trí, báo lỗi/yêu cầu
              // cấp quyền rõ ràng, không tự chuyển sang cách tính bước khác.
              if (provider.locationError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.location_off_rounded,
                            size: 20, color: Color(0xFFEF4444)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                provider.locationError!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF991B1B),
                                ),
                              ),
                              const SizedBox(height: 8),
                              GestureDetector(
                                onTap: () => provider.retryGpsStepTracking(),
                                child: const Text(
                                  'Cấp quyền ngay',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFFEF4444),
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // ── Habits list ────────────────────────────────────────────────
              Expanded(
                child: StreamBuilder<DateTime>(
                  stream: _ticker,
                  initialData: now,
                  builder: (context, snapshot) {
                    final currentTime = snapshot.data ?? now;
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                      child: filteredHabits.isEmpty
                          ? Center(
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.85),
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                      color: const Color(0xFFFFF1F2)),
                                ),
                                child: const Text(
                                  'No activities',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF9CA3AF),
                                  ),
                                ),
                              ),
                            )
                          : ListView.separated(
                              controller: _scrollController,
                              // ── bottom padding accounts for FAB (root_layout)
                              // + bottom nav bar height (~80) + extra breathing room
                              padding: const EdgeInsets.only(bottom: 160),
                              itemCount: filteredHabits.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 16),
                              itemBuilder: (ctx, idx) {
                                final habit = filteredHabits[idx];
                                _itemKeys.putIfAbsent(
                                    habit.id, () => GlobalKey());

                                final isCompleted = habit.completedDays
                                    .contains(provider.selectedDay);
                                final isHighlighted =
                                    provider.highlightedHabitId == habit.id;

                                final dayData = days.firstWhere(
                                    (dd) => dd['day'] == provider.selectedDay);
                                final dayStatus = dayData['status'] as String;
                                final dayDate   = dayData['date'] as int;
                                final isFuture  = dayStatus == 'upcoming';

                                final earnedPoints = provider
                                    .habitPointsEarned[habit.id]
                                    ?[provider.selectedDay];

                                final pts = _calcPoints(
                                  fitBase:      habit.pointsFitness,
                                  wisBase:      habit.pointsWisdom,
                                  spiBase:      habit.pointsSpirit,
                                  time:         habit.time,
                                  dayStatus:    dayStatus,
                                  isCompleted:  isCompleted,
                                  earnedPoints: earnedPoints,
                                  now:          currentTime,
                                  dayDate:      dayDate,
                                );

                                final cFitness = pts['fitness'] as int;
                                final cWisdom  = pts['wisdom'] as int;
                                final cSpirit  = pts['spirit'] as int;
                                // FIX: lấy penalty đã tính ra để truyền vào
                                // toggleHabit — nếu không, provider sẽ luôn
                                // lưu lại điểm GỐC đầy đủ (penalty mặc định
                                // = 0) dù UI đang hiển thị điểm đã bị trừ.
                                final penalty = pts['penalty'] as int;

                                // Check start time for future-within-today
                                bool isActuallyFuture = isFuture;
                                if (dayStatus == 'current' && !isCompleted) {
                                  final timeParts = habit.time.split(' - ');
                                  if (timeParts.length == 2) {
                                    final sp = timeParts[0]
                                        .split(':')
                                        .map(int.parse)
                                        .toList();
                                    final startDate = DateTime(
                                        currentTime.year,
                                        currentTime.month,
                                        currentTime.day,
                                        sp[0],
                                        sp[1]);
                                    if (currentTime.isBefore(startDate)) {
                                      isActuallyFuture = true;
                                    }
                                  }
                                }

                                // Đây là hành vi ĐÚNG theo thiết kế: quá giờ vẫn
                                // tick được, chỉ bị trừ dần điểm (6đ/giờ trễ),
                                // tick bị khoá CHỈ KHI điểm đã trừ về 0 (~10h
                                // trễ liên tục). Không cần thêm điều kiện
                                // "đã quá giờ" vì điểm chỉ về 0 thông qua cơ
                                // chế phạt đó.
                                //
                                // Điều kiện thực sự cần đảm bảo là: điểm GỐC
                                // của habit (trước khi bị phạt) không bao giờ
                                // được phép = 0 ngay từ lúc tạo — việc đó đã
                                // được xử lý ở add_edit_habit_screen.dart
                                // (_distributePoints) để mỗi label luôn nhận
                                // tối thiểu 36~/3=12 điểm, không thể ra 0.
                                final isOverdueAndMissed = !isCompleted &&
                                    !isActuallyFuture &&
                                    cFitness + cWisdom + cSpirit <= 0;

                                // ── Card colours ───────────────────────────
                                Color cardColor;
                                Color borderColor;
                                double opacity = 1.0;

                                if (isCompleted) {
                                  cardColor   = const Color(0xFFFFF1F2).withOpacity(0.5);
                                  borderColor = const Color(0xFFFFF1F2);
                                  opacity     = 0.8;
                                } else if (isOverdueAndMissed) {
                                  cardColor   = const Color(0xFFFEF2F2).withOpacity(0.3);
                                  borderColor = const Color(0xFFFECACA);
                                } else if (isActuallyFuture) {
                                  cardColor   = const Color(0xFFF9FAFB).withOpacity(0.5);
                                  borderColor = const Color(0xFFE5E7EB);
                                  opacity     = 0.6;
                                } else {
                                  cardColor   = Colors.white.withOpacity(0.95);
                                  borderColor = isHighlighted
                                      ? const Color(0xFFF43F5E)
                                      : const Color(0xFFFFF1F2);
                                }

                                return Opacity(
                                  opacity: opacity,
                                  child: Container(
                                    key: _itemKeys[habit.id],
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                      color: cardColor,
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: isHighlighted
                                            ? const Color(0xFFF43F5E)
                                            : borderColor,
                                        width: isHighlighted ? 2 : 1,
                                      ),
                                      boxShadow: isHighlighted
                                          ? [
                                              BoxShadow(
                                                color: const Color(0xFFFDA4AF)
                                                    .withOpacity(0.3),
                                                blurRadius: 8,
                                              )
                                            ]
                                          : [
                                              BoxShadow(
                                                color: Colors.black
                                                    .withOpacity(0.03),
                                                blurRadius: 4,
                                              )
                                            ],
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        // ── Toggle button ──────────────────
                                        GestureDetector(
                                          onTap: (isOverdueAndMissed ||
                                                  isActuallyFuture)
                                              ? null
                                              : () => provider.toggleHabit(
                                                    habit.id,
                                                    provider.selectedDay,
                                                    penalty, // FIX: trước đây thiếu, khiến điểm lưu lại luôn là full điểm gốc dù đã quá giờ bị trừ
                                                  ),
                                          child: Container(
                                            width: 40,
                                            height: 40,
                                            decoration: BoxDecoration(
                                              color: isCompleted
                                                  ? Colors.green.shade500
                                                  : isOverdueAndMissed
                                                      ? const Color(0xFFFEF2F2)
                                                      : isActuallyFuture
                                                          ? const Color(0xFFF3F4F6)
                                                          : Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: Border.all(
                                                color: isCompleted
                                                    ? Colors.green.shade500
                                                    : isOverdueAndMissed
                                                        ? const Color(0xFFFCA5A5)
                                                        : const Color(0xFFE5E7EB),
                                                width: 3,
                                              ),
                                              boxShadow: isCompleted
                                                  ? [
                                                      BoxShadow(
                                                        color: Colors.green.shade200
                                                            .withOpacity(0.5),
                                                        blurRadius: 6,
                                                      )
                                                    ]
                                                  : null,
                                            ),
                                            child: isCompleted
                                                ? const Icon(Icons.check,
                                                    color: Colors.white, size: 20)
                                                : isOverdueAndMissed
                                                    ? Icon(Icons.close,
                                                        color: Colors.red.shade400,
                                                        size: 20)
                                                    : null,
                                          ),
                                        ),

                                        const SizedBox(width: 20),

                                        // ── Habit info ─────────────────────
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              // Icon (left) + Pencil (right)
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Container(
                                                    width: 32,
                                                    height: 32,
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFFFFF1F2),
                                                      borderRadius:
                                                          BorderRadius.circular(99),
                                                    ),
                                                    child: Icon(
                                                      _mapHabitIcon(habit.icon),
                                                      size: 16,
                                                      color:
                                                          const Color(0xFFF43F5E),
                                                    ),
                                                  ),
                                                  GestureDetector(
                                                    onTap: () {
                                                      // FIX: nếu habit này
                                                      // đang được highlight
                                                      // (từ thông báo), tắt
                                                      // highlight ngay khi mở
                                                      // edit, không cần chờ
                                                      // hết 5s.
                                                      if (provider
                                                              .highlightedHabitId ==
                                                          habit.id) {
                                                        provider
                                                            .clearHighlightedHabit();
                                                      }
                                                      Navigator.of(context).push(
                                                        MaterialPageRoute(
                                                          builder: (_) =>
                                                              AddEditHabitScreen(
                                                                  habit: habit),
                                                        ),
                                                      );
                                                    },
                                                    child: const Padding(
                                                      padding: EdgeInsets.all(4),
                                                      child: Icon(
                                                        Icons.edit_outlined,
                                                        size: 16,
                                                        color: Color(0xFFD1D5DB),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),

                                              const SizedBox(height: 6),

                                              // Time
                                              Text(
                                                habit.time,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF9CA3AF),
                                                ),
                                              ),

                                              const SizedBox(height: 4),

                                              // Name
                                              Text(
                                                habit.name,
                                                style: TextStyle(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.w900,
                                                  color: isCompleted
                                                      ? const Color(0xFF6B7280)
                                                      : const Color(0xFF1F2937),
                                                  decoration: isCompleted
                                                      ? TextDecoration.lineThrough
                                                      : null,
                                                  decorationColor:
                                                      const Color(0xFF6B7280),
                                                ),
                                              ),

                                              const SizedBox(height: 8),

                                              // Points badges
                                              Row(
                                                children: [
                                                  if (cFitness > 0) ...[
                                                    _PointBadge(
                                                      icon: Icons.fitness_center,
                                                      value: cFitness,
                                                      bg: const Color(0xFFFFF7ED),
                                                      fg: const Color(0xFFEA580C),
                                                    ),
                                                    const SizedBox(width: 8),
                                                  ],
                                                  if (cWisdom > 0) ...[
                                                    _PointBadge(
                                                      icon: Icons.psychology,
                                                      value: cWisdom,
                                                      bg: const Color(0xFFEFF6FF),
                                                      fg: const Color(0xFF2563EB),
                                                    ),
                                                    const SizedBox(width: 8),
                                                  ],
                                                  if (cSpirit > 0)
                                                    _PointBadge(
                                                      icon: Icons.flash_on,
                                                      value: cSpirit,
                                                      bg: const Color(0xFFFEFCE8),
                                                      fg: const Color(0xFFA16207),
                                                    ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    );
                  },
                ),
              ),
              // NOTE: FAB không còn nằm ở đây — đã chuyển sang RootLayout
              // (xem fix bug #4), nhưng chỉ hiển thị khi đang ở tab Home.
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Reusable point badge ─────────────────────────────────────────────────────
class _PointBadge extends StatelessWidget {
  final IconData icon;
  final int value;
  final Color bg;
  final Color fg;

  const _PointBadge({
    required this.icon,
    required this.value,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            '$value',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}