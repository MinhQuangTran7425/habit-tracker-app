import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
// FIX: thêm cho tính năng "bước chân theo GPS"
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class Habit {
  String id;
  String name;
  String icon;
  String time;
  List<String> days;
  List<String> completedDays;
  int pointsFitness;
  int pointsWisdom;
  int pointsSpirit;

  Habit({
    required this.id,
    required this.name,
    this.icon = 'star',
    this.time = '08:00 - 09:00',
    this.days = const [],
    this.completedDays = const [],
    this.pointsFitness = 0,
    this.pointsWisdom = 0,
    this.pointsSpirit = 0,
  });

  factory Habit.fromMap(Map<String, dynamic> m) => Habit(
        id: m['id'],
        name: m['name'],
        icon: m['icon'] ?? 'star',
        time: m['time'] ?? '08:00 - 09:00',
        days: List<String>.from(m['days'] ?? []),
        completedDays: List<String>.from(m['completedDays'] ?? []),
        pointsFitness: m['pointsFitness'] ?? 0,
        pointsWisdom: m['pointsWisdom'] ?? 0,
        pointsSpirit: m['pointsSpirit'] ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'icon': icon,
        'time': time,
        'days': days,
        'completedDays': completedDays,
        'pointsFitness': pointsFitness,
        'pointsWisdom': pointsWisdom,
        'pointsSpirit': pointsSpirit,
      };
}

class HabitsProvider extends ChangeNotifier {
  List<Habit> _habits = [];
  int dailySteps = 8000;
  int currentSteps = 3200;
  String selectedDay = 'Mo';
  Map<String, Map<String, Map<String, int>>> habitPointsEarned = {};
  int level = 0;
  int weeklyPointsAccumulator = 0;
  int pastStepPoints = 0;
  String? highlightedHabitId;

  // FIX: timer để tự xoá highlight sau 5s, tránh "kẹt" mãi ở giao diện Home
  // khi người dùng bấm vào thông báo (alert/push notification) để nhảy tới
  // 1 habit cụ thể.
  Timer? _highlightTimer;
  static const Duration _highlightDuration = Duration(seconds: 5);

  // ── FIX: Bước chân theo GPS ────────────────────────────────────────────
  // Ước lượng số bước từ quãng đường di chuyển thực tế (đo bằng GPS), theo
  // hệ số trung bình 0.75m/bước. Chỉ hoạt động khi app đang mở (foreground
  // hoặc background nhẹ — KHÔNG chạy khi app bị tắt/kill hoàn toàn).
  static const double _metersPerStep = 0.75;

  StreamSubscription<Position>? _positionSubscription;
  Position? _lastPosition;

  // Trạng thái quyền vị trí, để UI (HomeScreen) có thể hiển thị thông báo
  // yêu cầu cấp quyền khi cần, theo đúng yêu cầu: "không có quyền GPS thì
  // báo lỗi/yêu cầu cấp quyền, không cho tính bước kiểu khác".
  bool _locationPermissionGranted = false;
  bool get locationPermissionGranted => _locationPermissionGranted;

  String? _locationError;
  String? get locationError => _locationError;

  List<Habit> get habits => _habits;

  // ── FIX: Khởi động theo dõi GPS để tính bước chân ──────────────────────
  // Gọi hàm này 1 lần khi app khởi động (main.dart, sau loadFromPrefs()).
  // Theo đúng yêu cầu: nếu không có quyền vị trí -> báo lỗi/yêu cầu cấp
  // quyền, KHÔNG tự chuyển sang cách tính bước khác (vd không fallback về
  // chỉ dùng slider thủ công một cách im lặng — _locationError sẽ được
  // set để UI hiển thị rõ cho người dùng biết).
  Future<void> startGpsStepTracking() async {
    _locationError = null;

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _locationError =
          'Vui lòng bật định vị (GPS) trên thiết bị để app tính bước chân.';
      _locationPermissionGranted = false;
      notifyListeners();
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _locationError = permission == LocationPermission.deniedForever
          ? 'Quyền vị trí đã bị từ chối vĩnh viễn. Vui lòng cấp quyền trong Cài đặt để tính bước chân.'
          : 'Cần quyền vị trí (GPS) để tính bước chân. Vui lòng cấp quyền.';
      _locationPermissionGranted = false;
      notifyListeners();
      return;
    }

    _locationPermissionGranted = true;
    _locationError = null;
    notifyListeners();

    _lastPosition = null;
    await _positionSubscription?.cancel();

    // Chỉ theo dõi khi app đang mở (foreground/background nhẹ) — không
    // dùng cấu hình Foreground Service / background location đặc biệt.
    const settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      // Chỉ tính lại khi di chuyển tối thiểu 3m, để tránh GPS "nhảy số"
      // (jitter) khi đứng yên cộng dồn thành bước ảo.
      distanceFilter: 3,
    );

    _positionSubscription =
        Geolocator.getPositionStream(locationSettings: settings)
            .listen(_onNewPosition, onError: (e) {
      _locationError = 'Lỗi khi lấy vị trí GPS: $e';
      notifyListeners();
    });
  }

  // FIX: carry-over phần mét dư (chưa đủ 1 bước) sang lần đo tiếp theo, để
  // tránh mất dần độ chính xác khi làm tròn xuống (floor) ở mỗi lần cập
  // nhật vị trí.
  double _carryOverMeters = 0;

  void _onNewPosition(Position position) {
    if (_lastPosition != null) {
      final distanceMeters = Geolocator.distanceBetween(
        _lastPosition!.latitude,
        _lastPosition!.longitude,
        position.latitude,
        position.longitude,
      );

      // Chặn các bước nhảy GPS bất thường (vd lúc mới bắt sóng GPS có thể
      // nhảy hàng trăm mét trong 1 lần đọc) để không cộng bước ảo.
      const maxPlausibleJump = 200.0; // mét, giữa 2 lần đọc liên tiếp
      if (distanceMeters > 0 && distanceMeters <= maxPlausibleJump) {
        final totalMeters = _carryOverMeters + distanceMeters;
        final newSteps = (totalMeters / _metersPerStep).floor();
        _carryOverMeters = totalMeters - (newSteps * _metersPerStep);

        if (newSteps > 0) {
          currentSteps += newSteps;
          saveToPrefs();
          notifyListeners();
        }
      }
    }
    _lastPosition = position;
  }

  // FIX: dừng theo dõi GPS — gọi khi provider dispose hoặc khi muốn tạm
  // ngắt (ví dụ người dùng tắt tính năng trong Settings, nếu sau này có).
  Future<void> stopGpsStepTracking() async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _lastPosition = null;
  }

  // FIX: cho phép UI gọi lại để thử xin quyền/khởi động lại tracking, ví
  // dụ khi người dùng bấm nút "Cấp quyền" sau khi thấy thông báo lỗi.
  Future<void> retryGpsStepTracking() => startGpsStepTracking();

  void addHabit(Habit h) {
    _habits.add(h);
    saveToPrefs();
    notifyListeners();
  }

  // FIX: Trước đây updateHabit() chỉ thay Habit object, không chạm vào
  // habitPointsEarned hay weeklyPointsAccumulator. Hệ quả: nếu habit đã
  // được tick ở 1 vài ngày trong tuần rồi mới sửa điểm/label, điểm các ngày
  // đó vẫn hiển thị theo số liệu CŨ (vì HomeScreen đọc từ habitPointsEarned
  // khi isCompleted=true), cho tới khi bỏ tick đi tick lại.
  //
  // Giờ: với mỗi ngày trong completedDays (chỉ có ý nghĩa trong phạm vi
  // tuần hiện tại, vì completedDays luôn bị reset về [] mỗi khi endWeek()
  // chạy — nên không cần xử lý riêng "tuần trước"), ta:
  //   1. Tính lại điểm mới theo TỶ LỆ phạt đã từng bị trừ ở ngày đó (nếu có)
  //      -> giữ nguyên mức độ "trễ giờ" đã ghi nhận, áp lên điểm gốc MỚI.
  //   2. Ghi đè vào habitPointsEarned[id][day].
  //   3. Cộng/trừ đúng phần chênh lệch (mới - cũ) vào weeklyPointsAccumulator.
  void updateHabit(Habit updated) {
    final idx = _habits.indexWhere((h) => h.id == updated.id);
    if (idx == -1) return;

    final old = _habits[idx];
    final oldTotal = old.pointsFitness + old.pointsWisdom + old.pointsSpirit;
    final newTotal =
        updated.pointsFitness + updated.pointsWisdom + updated.pointsSpirit;

    for (final day in old.completedDays) {
      final earned = habitPointsEarned[old.id]?[day];
      // Điểm đã lưu trước đó cho ngày này (có thể đã bị phạt trễ giờ)
      final oldEarnedFitness = earned?['fitness'] ?? old.pointsFitness;
      final oldEarnedWisdom  = earned?['wisdom']  ?? old.pointsWisdom;
      final oldEarnedSpirit  = earned?['spirit']  ?? old.pointsSpirit;
      final oldEarnedTotal = oldEarnedFitness + oldEarnedWisdom + oldEarnedSpirit;

      // Tỷ lệ giữ lại (1.0 nếu chưa từng bị phạt gì, < 1.0 nếu có phạt).
      // Fallback an toàn về 1.0 nếu oldTotal = 0 để tránh chia cho 0.
      final keepRatio = oldTotal > 0 ? (oldEarnedTotal / oldTotal) : 1.0;

      final newEarnedTotal = (newTotal * keepRatio).round().clamp(0, newTotal);

      // Phân bổ newEarnedTotal cho các label MỚI đang active, theo cùng
      // cách chia remainder đã dùng ở các nơi khác trong app.
      final activeCount = (updated.pointsFitness > 0 ? 1 : 0) +
          (updated.pointsWisdom > 0 ? 1 : 0) +
          (updated.pointsSpirit > 0 ? 1 : 0);

      int newFitness = 0, newWisdom = 0, newSpirit = 0;
      if (activeCount > 0) {
        final perLabel = newEarnedTotal ~/ activeCount;
        int remainder = newEarnedTotal % activeCount;
        if (updated.pointsFitness > 0) {
          newFitness = perLabel + (remainder > 0 ? 1 : 0);
          if (remainder > 0) remainder--;
        }
        if (updated.pointsWisdom > 0) {
          newWisdom = perLabel + (remainder > 0 ? 1 : 0);
          if (remainder > 0) remainder--;
        }
        if (updated.pointsSpirit > 0) {
          newSpirit = perLabel + (remainder > 0 ? 1 : 0);
          if (remainder > 0) remainder--;
        }
      }

      habitPointsEarned[updated.id] ??= {};
      habitPointsEarned[updated.id]![day] = {
        'fitness': newFitness,
        'wisdom': newWisdom,
        'spirit': newSpirit,
      };
      // Nếu id không đổi (luôn đúng khi edit) nhưng để an toàn nếu logic
      // tạo id thay đổi trong tương lai, dọn record cũ nếu khác id.
      if (old.id != updated.id) {
        habitPointsEarned[old.id]?.remove(day);
      }

      final newEarnedActual = newFitness + newWisdom + newSpirit;
      final diff = newEarnedActual - oldEarnedTotal;
      weeklyPointsAccumulator =
          (weeklyPointsAccumulator + diff) < 0 ? 0 : (weeklyPointsAccumulator + diff);
    }

    _habits[idx] = updated;
    saveToPrefs();
    notifyListeners();
  }

  void removeHabit(String id) {
    _habits.removeWhere((h) => h.id == id);
    saveToPrefs();
    notifyListeners();
  }

  void toggleHabit(String id, String day, [int penalty = 0]) {
    final idx = _habits.indexWhere((x) => x.id == id);
    if (idx == -1) return;
    final h = _habits[idx];

    final isCompleted = h.completedDays.contains(day);

    int currentFitness = h.pointsFitness;
    int currentWisdom = h.pointsWisdom;
    int currentSpirit = h.pointsSpirit;

    if (penalty > 0) {
      final activeLabelsCount = (currentFitness > 0 ? 1 : 0) +
          (currentWisdom > 0 ? 1 : 0) +
          (currentSpirit > 0 ? 1 : 0);
      final totalRemaining =
          (currentFitness + currentWisdom + currentSpirit - penalty)
              .clamp(0, 999999);

      if (activeLabelsCount > 0) {
        final perLabel = totalRemaining ~/ activeLabelsCount;
        int remainder = totalRemaining % activeLabelsCount;

        if (h.pointsFitness > 0) {
          currentFitness = perLabel + (remainder > 0 ? 1 : 0);
          if (remainder > 0) remainder--;
        }
        if (h.pointsWisdom > 0) {
          currentWisdom = perLabel + (remainder > 0 ? 1 : 0);
          if (remainder > 0) remainder--;
        }
        if (h.pointsSpirit > 0) {
          currentSpirit = perLabel + (remainder > 0 ? 1 : 0);
          if (remainder > 0) remainder--;
        }
      } else {
        currentFitness = 0;
        currentWisdom = 0;
        currentSpirit = 0;
      }
    }

    final pts = currentFitness + currentWisdom + currentSpirit;

    if (!isCompleted) {
      // Mark completed: store earned points and increase weekly accumulator
      h.completedDays = List.from(h.completedDays)..add(day);

      habitPointsEarned[id] ??= {};
      habitPointsEarned[id]![day] = {
        'fitness': currentFitness,
        'wisdom': currentWisdom,
        'spirit': currentSpirit,
      };

      weeklyPointsAccumulator = weeklyPointsAccumulator + pts;
    } else {
      // Uncheck: remove earned record if present and subtract from weekly accumulator
      h.completedDays = List.from(h.completedDays)..remove(day);

      if (habitPointsEarned.containsKey(id) &&
          habitPointsEarned[id]!.containsKey(day)) {
        final earned = habitPointsEarned[id]![day]!;
        final earnedPts = (earned['fitness'] ?? 0) +
            (earned['wisdom'] ?? 0) +
            (earned['spirit'] ?? 0);
        weeklyPointsAccumulator = (weeklyPointsAccumulator - earnedPts) < 0
            ? 0
            : (weeklyPointsAccumulator - earnedPts);
        habitPointsEarned[id]!.remove(day);
        if (habitPointsEarned[id]!.isEmpty) habitPointsEarned.remove(id);
      } else {
        weeklyPointsAccumulator = (weeklyPointsAccumulator - pts) < 0
            ? 0
            : (weeklyPointsAccumulator - pts);
      }
    }

    // FIX: nếu habit vừa được tick/untick đang là habit đang highlight,
    // tắt highlight ngay (không cần chờ hết 5s) — đúng yêu cầu "bấm vào là
    // tắt highlight ngay".
    if (highlightedHabitId == id) {
      _clearHighlightInternal();
    }

    saveToPrefs();
    notifyListeners();
  }

  // Triggers at end of real day: appends calculated step points and resets steps
  void endDay() {
    final earnedPoints = (currentSteps / dailySteps).clamp(0.0, 1.0);
    final int pts = (earnedPoints * 36).ceil();

    pastStepPoints = pastStepPoints + pts;
    weeklyPointsAccumulator = weeklyPointsAccumulator + pts;

    saveToPrefs();
    notifyListeners();

    currentSteps = 0;
  }

  void endWeek() {
    int newLevel = level;

    int fitnessPoints = 0;
    int wisdomPoints = 0;
    int spiritPoints = 0;

    for (final habit in _habits) {
      final weeklyCompletions = habit.completedDays.length;
      fitnessPoints += habit.pointsFitness * weeklyCompletions;
      wisdomPoints += habit.pointsWisdom * weeklyCompletions;
      spiritPoints += habit.pointsSpirit * weeklyCompletions;
    }

    fitnessPoints += pastStepPoints;
    final totalPoints = fitnessPoints + wisdomPoints + spiritPoints;

    final maxPoints = [fitnessPoints, wisdomPoints, spiritPoints]
        .reduce((a, b) => a > b ? a : b);
    final minPoints = [fitnessPoints, wisdomPoints, spiritPoints]
        .reduce((a, b) => a < b ? a : b);
    final spread = maxPoints - minPoints;

    final isWellBalancedOrBetter =
        (totalPoints > 0) && (spread <= (totalPoints * 0.15 + 10));

    if (weeklyPointsAccumulator > 720) {
      newLevel += 1;
    } else if (weeklyPointsAccumulator < 360) {
      newLevel = newLevel - 1 < 0 ? 0 : newLevel - 1;
    }

    if (isWellBalancedOrBetter) newLevel += 1;

    level = newLevel;

    // reset weekly state
    _habits = _habits
        .map((h) => Habit(
              id: h.id,
              name: h.name,
              icon: h.icon,
              time: h.time,
              days: h.days,
              completedDays: [],
              pointsFitness: h.pointsFitness,
              pointsWisdom: h.pointsWisdom,
              pointsSpirit: h.pointsSpirit,
            ))
        .toList();

    pastStepPoints = 0;
    weeklyPointsAccumulator = 0;

    saveToPrefs();
    notifyListeners();
  }

  void setDailySteps(int s) {
    dailySteps = s;
    saveToPrefs();
    notifyListeners();
  }

  void setSelectedDay(String d) {
    selectedDay = d;
    notifyListeners();
  }

  // FIX: token tăng dần mỗi lần setHighlightedHabit được gọi với 1 id
  // (không null). Dùng để RootLayout phân biệt được "đây là 1 lần bấm
  // thông báo MỚI" dù habitId trùng với lần bấm trước đó (ví dụ bấm 2 lần
  // liên tiếp vào cùng 1 thông báo trong vòng 5s) — nếu chỉ so sánh theo
  // id sẽ không phát hiện được sự khác biệt.
  int highlightToken = 0;

  // FIX: setHighlightedHabit giờ tự khởi động (hoặc hủy) timer 5s để tự xoá
  // highlight. Mỗi lần gọi với 1 id mới sẽ reset lại đồng hồ 5s.
  void setHighlightedHabit(String? id) {
    highlightedHabitId = id;
    _highlightTimer?.cancel();

    if (id != null) {
      highlightToken++;
      _highlightTimer = Timer(_highlightDuration, () {
        _clearHighlightInternal();
      });
    }

    notifyListeners();
  }

  // FIX: hàm nội bộ để xoá highlight (dùng chung cho cả timer hết hạn và
  // việc tick/edit sớm hơn 5s), tránh lặp code.
  void _clearHighlightInternal() {
    _highlightTimer?.cancel();
    _highlightTimer = null;
    if (highlightedHabitId != null) {
      highlightedHabitId = null;
      notifyListeners();
    }
  }

  // FIX: cho phép màn hình khác (vd EditHabitScreen) gọi clear sớm khi
  // người dùng mở edit habit đang được highlight.
  void clearHighlightedHabit() {
    _clearHighlightInternal();
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _positionSubscription?.cancel(); // FIX: tránh leak khi provider huỷ
    super.dispose();
  }

  // Earned points calculations used by the Stats screen
  Map<String, int> earnedPointsForDay(String day) {
    int fitness = 0, wisdom = 0, spirit = 0;
    for (final h in _habits) {
      if (h.days.contains(day) && h.completedDays.contains(day)) {
        fitness += h.pointsFitness;
        wisdom += h.pointsWisdom;
        spirit += h.pointsSpirit;
      }
    }
    return {'fitness': fitness, 'wisdom': wisdom, 'spirit': spirit};
  }

  int totalEarnedForDay(String day) {
    final m = earnedPointsForDay(day);
    return (m['fitness'] ?? 0) + (m['wisdom'] ?? 0) + (m['spirit'] ?? 0);
  }

  List<int> earnedPointsForLast7Days() {
    final now = DateTime.now();
    final dayNames = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
    final res = <int>[];
    for (int i = 6; i >= 0; i--) {
      final dt = now.subtract(Duration(days: i));
      final abbrev = dayNames[dt.weekday % 7];
      res.add(totalEarnedForDay(abbrev));
    }
    return res;
  }

  Map<String, int> earnedCategoryBreakdownForLast7Days() {
    final now = DateTime.now();
    final dayNames = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
    int fitness = 0, wisdom = 0, spirit = 0;
    for (int i = 6; i >= 0; i--) {
      final dt = now.subtract(Duration(days: i));
      final abbrev = dayNames[dt.weekday % 7];
      final m = earnedPointsForDay(abbrev);
      fitness += (m['fitness'] ?? 0);
      wisdom += (m['wisdom'] ?? 0);
      spirit += (m['spirit'] ?? 0);
    }
    return {'fitness': fitness, 'wisdom': wisdom, 'spirit': spirit};
  }

  int todayHabitsCount(String day) =>
      _habits.where((h) => h.days.contains(day)).length;

  int todayCompletedCount(String day) => _habits
      .where((h) => h.days.contains(day) && h.completedDays.contains(day))
      .length;

  double completionRateForDay(String day) {
    final total = todayHabitsCount(day);
    if (total == 0) return 0.0;
    return todayCompletedCount(day) / total;
  }

  Future<bool> hasSeenAlert(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('habit_tracker_seen_alerts');
    if (raw == null) return false;
    try {
      final parsed = jsonDecode(raw) as Map<String, dynamic>;
      final List<dynamic> seen = parsed['seenIds'] ?? [];
      return seen.contains(id);
    } catch (e) {
      return false;
    }
  }

  Future<void> markAlertSeen(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('habit_tracker_seen_alerts');
    Map<String, dynamic> parsed = {'seenIds': []};
    if (raw != null) {
      try {
        parsed = jsonDecode(raw) as Map<String, dynamic>;
      } catch (e) {
        parsed = {'seenIds': []};
      }
    }
    final List<dynamic> seen = parsed['seenIds'] ?? [];
    if (!seen.contains(id)) {
      seen.add(id);
      parsed['seenIds'] = seen;
      prefs.setString('habit_tracker_seen_alerts', jsonEncode(parsed));
    }
  }

  Future<void> saveToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    prefs.setString(
        'habits_data', jsonEncode(_habits.map((h) => h.toMap()).toList()));
    prefs.setInt('daily_steps', dailySteps);
    prefs.setInt('current_steps', currentSteps);
    prefs.setString('habit_pts_earned', jsonEncode(habitPointsEarned));
    prefs.setInt('user_level', level);
    prefs.setInt('weekly_pts', weeklyPointsAccumulator);
    prefs.setInt('past_step_pts', pastStepPoints);
  }

  Future<void> loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('habits_data');
    if (data != null) {
      final parsed = jsonDecode(data) as List<dynamic>;
      _habits = parsed.map((e) => Habit.fromMap(e)).toList();
    } else {
      // Seed with example habits
      _habits = [
        Habit(
            id: '1',
            name: 'Morning Run',
            icon: 'footprints',
            time: '07:00 - 08:00',
            days: ['Mo', 'Tu', 'We', 'Th', 'Fr'],
            pointsFitness: 2),
        Habit(
            id: '2',
            name: 'Read',
            icon: 'book',
            time: '20:00 - 21:00',
            days: ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'],
            pointsWisdom: 1),
        Habit(
            id: '3',
            name: 'Meditate',
            icon: 'feather',
            time: '06:00 - 06:20',
            days: ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'],
            pointsSpirit: 1),
      ];
    }
    dailySteps = prefs.getInt('daily_steps') ?? dailySteps;
    currentSteps = prefs.getInt('current_steps') ?? currentSteps;
    try {
      final raw = prefs.getString('habit_pts_earned');
      if (raw != null) {
        final parsed = jsonDecode(raw) as Map<String, dynamic>;
        habitPointsEarned = parsed.map((key, value) => MapEntry(
            key,
            Map<String, Map<String, int>>.from((value as Map).map((k, v) =>
                MapEntry(k as String, Map<String, int>.from(v as Map))))));
      }
    } catch (e) {
      habitPointsEarned = {};
    }
    level = prefs.getInt('user_level') ?? level;
    weeklyPointsAccumulator =
        prefs.getInt('weekly_pts') ?? weeklyPointsAccumulator;
    pastStepPoints = prefs.getInt('past_step_pts') ?? pastStepPoints;
    notifyListeners();
  }
}