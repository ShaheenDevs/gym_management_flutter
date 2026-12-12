import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/services/database_encryption_service.dart';

Future<String?> initializeDatabaseEncryption() async {
  final key = await DatabaseEncryptionService().initialize();
  AppDatabase.configureEncryptionKey(key);
  return key;
}
