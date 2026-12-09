import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/member_repository.dart';
import 'package:gym_management_flutter/ui/views/startup/startup_view.dart';
import 'package:stacked/stacked_annotations.dart';
import 'package:stacked_services/stacked_services.dart';

@StackedApp(
  routes: [
    MaterialRoute(page: StartupView, initial: true),
  ],
  dependencies: [
    LazySingleton(classType: NavigationService),
    LazySingleton(classType: AppDatabase),
    LazySingleton(classType: LocalMemberRepository),
  ],
)
class App {}
