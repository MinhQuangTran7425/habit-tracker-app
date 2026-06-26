import 'dart:async';
import 'package:flutter/material.dart';

/// FIX: Widget banner thông báo trôi xuống từ mép trên màn hình, thay thế
/// cho ScaffoldMessenger.showSnackBar (vốn hiện ở DƯỚI và che mất thanh
/// điều hướng bottom nav).
///
/// Hành vi:
/// - Trôi xuống từ trên (slide + fade) khi xuất hiện
/// - Tự ẩn sau vài giây (mặc định 4s)
/// - Chạm vào bất kỳ đâu trên banner -> gọi `onTap` rồi tự đóng ngay
/// - Style mô phỏng banner notification thật của iOS/Android: nền trắng,
///   bo góc lớn, icon tròn bên trái, đổ bóng nhẹ, có thanh "app name" nhỏ
///   phía trên tiêu đề.
class NotificationBanner extends StatefulWidget {
  final String appName;
  final String title;
  final String description;
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final VoidCallback? onTap;
  final VoidCallback onDismissed;
  final Duration displayDuration;

  const NotificationBanner({
    Key? key,
    this.appName = 'Habit Tracker',
    required this.title,
    required this.description,
    this.icon = Icons.notifications_rounded,
    this.iconColor = const Color(0xFFF43F5E),
    this.iconBg = const Color(0xFFFFF1F2),
    this.onTap,
    required this.onDismissed,
    this.displayDuration = const Duration(seconds: 4),
  }) : super(key: key);

  @override
  State<NotificationBanner> createState() => _NotificationBannerState();
}

class _NotificationBannerState extends State<NotificationBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _slide;
  late Animation<double> _fade;
  Timer? _autoDismissTimer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);

    _controller.forward();

    _autoDismissTimer = Timer(widget.displayDuration, _dismiss);
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_dismissing) return;
    _dismissing = true;
    _autoDismissTimer?.cancel();
    await _controller.reverse();
    if (mounted) widget.onDismissed();
  }

  void _handleTap() {
    widget.onTap?.call();
    _dismiss();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _slide,
      child: FadeTransition(
        opacity: _fade,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: GestureDetector(
              onTap: _handleTap,
              onVerticalDragEnd: (details) {
                // Vuốt lên để đóng sớm, giống thao tác thật trên notification
                if ((details.primaryVelocity ?? 0) < -200) _dismiss();
              },
              child: Material(
                color: Colors.transparent,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F7F9),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: widget.iconBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(widget.icon,
                            color: widget.iconColor, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.appName.toUpperCase(),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                      color: Color(0xFF9CA3AF),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const Text(
                                  'now',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF9CA3AF),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.title,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF111827),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              widget.description,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: Color(0xFF4B5563),
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// FIX: Controller đơn giản (không cần Overlay) để quản lý 1 banner hiện
/// tại trong cây widget của RootLayout. Vì RootLayout cần hiển thị banner
/// đè lên TOÀN BỘ nội dung (kể cả trên thanh nav), banner được đặt trong
/// Stack ở RootLayout và điều khiển qua ValueNotifier này.
class BannerNotificationController extends ValueNotifier<BannerData?> {
  BannerNotificationController() : super(null);

  void show({
    required String title,
    required String description,
    IconData icon = Icons.notifications_rounded,
    VoidCallback? onTap,
  }) {
    value = BannerData(
      title: title,
      description: description,
      icon: icon,
      onTap: onTap,
    );
  }

  void dismiss() {
    value = null;
  }
}

class BannerData {
  final String title;
  final String description;
  final IconData icon;
  final VoidCallback? onTap;

  const BannerData({
    required this.title,
    required this.description,
    required this.icon,
    this.onTap,
  });
}