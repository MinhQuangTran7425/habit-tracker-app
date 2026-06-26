// Conditional export: use web stub for web builds, IO implementation otherwise.
export 'notifications_service_io.dart'
    if (dart.library.html) 'notifications_service_web.dart';
