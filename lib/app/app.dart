import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/services/app_theme_service.dart';
import 'package:gym_management_flutter/services/local_notification_service.dart';
import 'package:gym_management_flutter/ui/views/startup/startup_view.dart';
import 'package:stacked/stacked_annotations.dart';
import 'package:stacked_services/stacked_services.dart';

@StackedApp(
  routes: [MaterialRoute(page: StartupView, initial: true)],
  dependencies: [
    LazySingleton(classType: NavigationService),
    LazySingleton(classType: AppDatabase),
    LazySingleton(classType: AuthSessionService),
    LazySingleton(classType: LocalNotificationService),
    LazySingleton(
      classType: AppThemeService,
      resolveUsing: AppThemeService.fromLocator,
    ),
  ],
)
class App {}
