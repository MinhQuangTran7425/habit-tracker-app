import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:habit_tracker_port/screens/root_layout.dart';
import 'package:habit_tracker_port/state/habits_provider.dart';
import 'package:habit_tracker_port/services/notifications_service.dart';
import 'package:google_fonts/google_fonts.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationsService().init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      // FIX: thêm startGpsStepTracking() để tự xin quyền GPS và bắt đầu
      // theo dõi vị trí ngay khi app khởi động, cộng dồn vào currentSteps
      // bất kể đang ở tab nào (Home/Stats/Alerts/Add/Edit) — đúng theo yêu
      // cầu "tự động theo dõi khi app đang mở". Gọi theo cùng kiểu cascade
      // (..) như loadFromPrefs() đang dùng — không chờ Future hoàn thành ở
      // đây vì `create` cần trả về đồng bộ; cả 2 hàm tự gọi notifyListeners()
      // bên trong khi xong nên UI vẫn cập nhật đúng lúc.
      create: (_) => HabitsProvider()
        ..loadFromPrefs()
        ..startGpsStepTracking(),
      child: MaterialApp(
        title: 'Habit Tracker Port',
        theme: ThemeData(
          primarySwatch: Colors.pink,
          textTheme: GoogleFonts.interTextTheme(),
        ),
        home: const RootLayout(),
      ),
    );
  }
}