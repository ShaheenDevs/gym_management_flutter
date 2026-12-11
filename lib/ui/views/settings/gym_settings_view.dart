import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/app_theme.dart';
import 'gym_settings_viewmodel.dart';

class GymSettingsView extends StackedView<GymSettingsViewModel> {
  const GymSettingsView({super.key});

  @override
  Widget builder(
    BuildContext context,
    GymSettingsViewModel viewModel,
    Widget? child,
  ) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'Gym Settings',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Stack(
        children: [
          const _SettingsBackdrop(),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                      child: Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFF302B49).withValues(alpha: 0.78)
                              : Colors.white.withValues(alpha: 0.64),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                        child: Form(
                          key: viewModel.formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'BUSINESS PROFILE',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: dark
                                          ? Colors.white70
                                          : AppTheme.mutedInk,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.2,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'These details are saved locally and can be '
                                'used later on receipts and reports.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 22),
                              _field(
                                controller: viewModel.gymNameController,
                                label: 'Gym name',
                                icon: Icons.fitness_center_rounded,
                                required: true,
                              ),
                              _field(
                                controller: viewModel.phoneController,
                                label: 'Phone number',
                                icon: Icons.phone_rounded,
                                keyboardType: TextInputType.phone,
                              ),
                              _field(
                                controller: viewModel.emailController,
                                label: 'Email address',
                                icon: Icons.email_rounded,
                                keyboardType: TextInputType.emailAddress,
                              ),
                              _field(
                                controller: viewModel.addressController,
                                label: 'Business address',
                                icon: Icons.location_on_rounded,
                                maxLines: 2,
                              ),
                              _field(
                                controller: viewModel.currencyController,
                                label: 'Currency code (e.g. PKR)',
                                icon: Icons.currency_exchange_rounded,
                                required: true,
                              ),
                              const SizedBox(height: 8),
                              if (viewModel.feedbackMessage != null) ...[
                                Text(
                                  viewModel.feedbackMessage!,
                                  style: TextStyle(
                                    color: viewModel.saved
                                        ? const Color(0xFF23845E)
                                        : Theme.of(context).colorScheme.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: viewModel.isBusy
                                      ? null
                                      : viewModel.save,
                                  icon: viewModel.isBusy
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.save_rounded),
                                  label: const Text('Save gym settings'),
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
            ),
          ),
        ],
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool required = false,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        textCapitalization: label == 'Currency code (e.g. PKR)'
            ? TextCapitalization.characters
            : TextCapitalization.sentences,
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        validator: required
            ? (value) => value == null || value.trim().isEmpty
                  ? 'This field is required'
                  : null
            : null,
      ),
    );
  }

  @override
  GymSettingsViewModel viewModelBuilder(BuildContext context) =>
      GymSettingsViewModel();

  @override
  void onViewModelReady(GymSettingsViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

class _SettingsBackdrop extends StatelessWidget {
  const _SettingsBackdrop();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? const [
                    Color(0xFF211D3B),
                    Color(0xFF332442),
                    Color(0xFF202D4C),
                  ]
                : const [
                    Color(0xFFD9D2FF),
                    Color(0xFFF4D5F0),
                    Color(0xFFD5E3FF),
                  ],
          ),
        ),
      ),
    );
  }
}
