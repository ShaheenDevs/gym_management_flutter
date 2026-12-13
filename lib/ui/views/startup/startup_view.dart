// ignore_for_file: deprecated_member_use

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:stacked/stacked.dart';

import '../../common/app_theme.dart';
import '../auth/auth_gate_view.dart';
import '../dashboard/dashboard_view.dart';
import '../auth/password_change_view.dart';
import 'startup_viewmodel.dart';

class StartupView extends StackedView<StartupViewModel> {
  const StartupView({super.key});

  @override
  Widget builder(
    BuildContext context,
    StartupViewModel viewModel,
    Widget? child,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    if (viewModel.takeDashboardRedirect()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => viewModel.mustChangePassword
                ? const PasswordChangeView(forced: true)
                : const DashboardView(),
          ),
        );
      });
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          'Gym Management System',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Stack(
        children: [
          const _GradientBackdrop(),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
                  child: _GlassPanel(
                    isDark: isDark,
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 26),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'WELCOME TO YOUR GYM',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: isDark
                                          ? Colors.white60
                                          : AppTheme.mutedInk,
                                      letterSpacing: 1.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 9),
                                  Text(
                                    'Your gym, managed offline.',
                                    style: theme.textTheme.headlineSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          height: 1.12,
                                          color: isDark
                                              ? Colors.white
                                              : AppTheme.ink,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const _AnimatedFitnessIllustration(),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'The application foundation is ready for the member, '
                          'membership, attendance, and finance modules. '
                          'Core business data will be stored locally on this device.',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: isDark ? Colors.white70 : AppTheme.mutedInk,
                            height: 1.55,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Container(
                          height: 1,
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : AppTheme.lavender.withValues(alpha: 0.28),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          'APPLICATION FOUNDATION',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: isDark ? Colors.white60 : AppTheme.mutedInk,
                            letterSpacing: 1.35,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _StatusTile(
                          icon: Icons.storage_rounded,
                          title: 'Local database',
                          subtitle: 'SQLite / Drift',
                          accent: AppTheme.blue,
                          isDark: isDark,
                        ),
                        const SizedBox(height: 12),
                        _StatusTile(
                          icon: Icons.cloud_off_rounded,
                          title: 'Core functionality',
                          subtitle: 'Offline-first',
                          accent: AppTheme.pink,
                          isDark: isDark,
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const AuthGateView(),
                                ),
                              );
                            },
                            icon: const Icon(Icons.dashboard_rounded),
                            label: const Text('Continue to sign in'),
                          ),
                        ),
                      ],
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

  @override
  StartupViewModel viewModelBuilder(BuildContext context) => StartupViewModel();

  @override
  void onViewModelReady(StartupViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

class _GradientBackdrop extends StatelessWidget {
  const _GradientBackdrop();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [
                    Color(0xFF211D3B),
                    Color(0xFF332442),
                    Color(0xFF202D4C),
                  ]
                : const [
                    Color(0xFFD9D2FF),
                    Color(0xFFF4D5F0),
                    Color(0xFFFFD8E8),
                    Color(0xFFD5E3FF),
                  ],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -100,
              left: -70,
              child: _GlowOrb(
                size: 260,
                color: isDark ? AppTheme.lavender : const Color(0xFFB8A8FF),
              ),
            ),
            Positioned(
              right: -95,
              top: 150,
              child: _GlowOrb(
                size: 280,
                color: isDark ? AppTheme.pink : const Color(0xFFF3A9D4),
              ),
            ),
            Positioned(
              bottom: -120,
              left: 70,
              child: _GlowOrb(
                size: 260,
                color: isDark ? AppTheme.blue : const Color(0xFFAFC9FF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 55, sigmaY: 55),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({
    required this.child,
    required this.isDark,
    required this.padding,
  });

  final Widget child;
  final bool isDark;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF302B49).withValues(alpha: 0.66)
                : Colors.white.withValues(alpha: 0.48),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: Colors.white.withValues(alpha: isDark ? 0.18 : 0.72),
              width: 1.25,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7869B8).withValues(alpha: 0.10),
                blurRadius: 34,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.isDark,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.07)
            : Colors.white.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.72),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withValues(alpha: 0.95),
                  accent.withValues(alpha: 0.52),
                ],
              ),
            ),
            child: Icon(icon, color: Colors.white, size: 21),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppTheme.ink,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: isDark ? Colors.white60 : AppTheme.mutedInk,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.check_circle_rounded,
            color: isDark ? const Color(0xFFB9E7D0) : const Color(0xFF69B99B),
            size: 20,
          ),
        ],
      ),
    );
  }
}

class _AnimatedFitnessIllustration extends StatefulWidget {
  const _AnimatedFitnessIllustration();

  @override
  State<_AnimatedFitnessIllustration> createState() =>
      _AnimatedFitnessIllustrationState();
}

class _AnimatedFitnessIllustrationState
    extends State<_AnimatedFitnessIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: SvgPicture.asset(
        'assets/icons/dumbbell_3d.svg',
        width: 142,
        height: 118,
        fit: BoxFit.contain,
        semanticsLabel: 'Decorative three-dimensional dumbbell illustration',
      ),
      builder: (context, child) {
        final value = _controller.value;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0015)
            ..rotateY((value - 0.5) * 0.16)
            ..rotateZ((value - 0.5) * 0.035)
            ..translate(0.0, -5.0 * value, 0.0),
          child: child,
        );
      },
    );
  }
}
