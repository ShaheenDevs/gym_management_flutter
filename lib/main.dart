import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/app/app.router.dart';
import 'package:gym_management_flutter/repositories/member_repository.dart';
import 'package:gym_management_flutter/repositories/membership_plan_repository.dart';
import 'package:gym_management_flutter/repositories/subscription_repository.dart';
import 'package:gym_management_flutter/repositories/payment_repository.dart';
import 'package:gym_management_flutter/services/local_notification_service.dart';
import 'package:gym_management_flutter/services/app_theme_service.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/database/app_database_connection.dart';
import 'package:gym_management_flutter/database/database_encryption_bootstrap.dart';
import 'package:gym_management_flutter/ui/common/app_theme.dart';
import 'package:stacked_services/stacked_services.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final encryptionKey = await initializeDatabaseEncryption();
  try {
    await applyPendingDatabaseRestore(
      currentSchemaVersion: AppDatabase.currentSchemaVersion,
      encryptionKey: encryptionKey,
    );
  } catch (error) {
    debugPrint('Pending database restore was not applied: $error');
  }
  await setupLocator();
  await locator<AppThemeService>().initialise();
  await locator<LocalNotificationService>().initialize();
  locator.registerLazySingleton<LocalMemberRepository>(
    () => LocalMemberRepository(locator<AppDatabase>()),
  );
  locator.registerLazySingleton<LocalMembershipPlanRepository>(
    () => LocalMembershipPlanRepository(locator<AppDatabase>()),
  );
  locator.registerLazySingleton<LocalSubscriptionRepository>(
    () => LocalSubscriptionRepository(locator<AppDatabase>()),
  );
  locator.registerLazySingleton<LocalPaymentRepository>(
    () => LocalPaymentRepository(locator<AppDatabase>()),
  );
  runApp(const GymManagementApp());
}

class GymManagementApp extends StatelessWidget {
  const GymManagementApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeService = locator<AppThemeService>();
    return AnimatedBuilder(
      animation: themeService,
      builder: (context, _) => MaterialApp(
        title: 'Gym Management System',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeService.themeMode,
        initialRoute: Routes.startupView,
        onGenerateRoute: StackedRouter().onGenerateRoute,
        navigatorKey: StackedService.navigatorKey,
        navigatorObservers: [StackedService.routeObserver],
      ),
    );
  }
}
