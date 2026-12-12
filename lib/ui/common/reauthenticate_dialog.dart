import 'package:flutter/material.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_repository.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/database/app_database.dart';

Future<bool> requirePasswordReauthentication(
  BuildContext context, {
  required String action,
}) async {
  final actor = locator<AuthSessionService>().currentUser;
  if (actor == null) return false;
  final controller = TextEditingController();
  final password = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Confirm your identity'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Enter your current password to continue: $action.'),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Current password',
              prefixIcon: Icon(Icons.lock_outline_rounded),
            ),
            onSubmitted: (value) => Navigator.pop(dialogContext, value),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, controller.text),
          child: const Text('Verify and continue'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (password == null || password.isEmpty || !context.mounted) return false;
  try {
    final valid = await AuthRepository(locator<AppDatabase>())
        .verifyCurrentPassword(
      actor: actor,
      password: password,
      action: action,
    );
    if (!valid && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password incorrect. Action cancelled.')),
      );
    }
    return valid;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not verify your password. Action cancelled.')),
      );
    }
    return false;
  }
}
