// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// StackedLocatorGenerator
// **************************************************************************

// ignore_for_file: public_member_api_docs, implementation_imports, depend_on_referenced_packages

import 'package:stacked_services/src/navigation/navigation_service.dart';
import 'package:stacked_shared/stacked_shared.dart';

import '../auth/auth_session_service.dart';
import '../database/app_database.dart';
import '../services/app_theme_service.dart';
import '../services/local_notification_service.dart';

final locator = StackedLocator.instance;

Future<void> setupLocator({
  String? environment,
  EnvironmentFilter? environmentFilter,
}) async {
  // Register environments
  locator.registerEnvironment(
    environment: environment,
    environmentFilter: environmentFilter,
  );

  // Register dependencies
  locator.registerLazySingleton(() => NavigationService());
  locator.registerLazySingleton(() => AppDatabase());
  locator.registerLazySingleton(() => AuthSessionService());
  locator.registerLazySingleton(() => LocalNotificationService());
  locator.registerLazySingleton(() => AppThemeService.fromLocator());
}
