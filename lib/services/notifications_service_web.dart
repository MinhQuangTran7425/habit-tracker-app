// Web stub for NotificationsService. Does nothing but keeps the same API.
class NotificationsService {
  static final NotificationsService _instance =
      NotificationsService._internal();
  factory NotificationsService() => _instance;
  NotificationsService._internal();

  Future<void> init() async {
    // No-op on web
    return;
  }

  Future<void> showNotification(int id, String title, String body,
      {String? payload}) async {
    // No-op on web
    return;
  }
}
