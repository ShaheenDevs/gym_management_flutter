import 'package:flutter/material.dart';
import 'package:stacked/stacked.dart';

import '../../common/app_theme.dart';
import 'membership_plans_viewmodel.dart';
import '../../../database/app_database.dart';

class MembershipPlansView extends StackedView<MembershipPlansViewModel> {
  const MembershipPlansView({super.key});

  @override
  Widget builder(
    BuildContext context,
    MembershipPlansViewModel viewModel,
    Widget? child,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (!viewModel.canManage) {
      return const Scaffold(
        body: Center(
          child: Text('You do not have permission to manage membership plans.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Membership plans'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: viewModel.isBusy ? null : viewModel.initialise,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showPlanDialog(context, viewModel),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add plan'),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? const [Color(0xFF211D3B), Color(0xFF332442), Color(0xFF202D4C)]
                : const [Color(0xFFD9D2FF), Color(0xFFF4D5F0), Color(0xFFD5E3FF)],
          ),
        ),
        child: SafeArea(
          child: viewModel.isBusy && viewModel.plans.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : viewModel.errorMessage != null
                  ? Center(child: Text(viewModel.errorMessage!))
                  : viewModel.plans.isEmpty
                      ? const _EmptyPlans()
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                          itemCount: viewModel.plans.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final plan = viewModel.plans[index];
                            return Card(
                              elevation: 0,
                              color: isDark
                                  ? const Color(0xFF302B49)
                                      .withValues(alpha: 0.82)
                                  : Colors.white.withValues(alpha: 0.80),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(22),
                                side: BorderSide(
                                  color: Colors.white.withValues(
                                    alpha: isDark ? 0.12 : 0.75,
                                  ),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(16),
                                        gradient: const LinearGradient(
                                          colors: [
                                            AppTheme.lavender,
                                            AppTheme.blue,
                                          ],
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.card_membership_rounded,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            plan.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 16,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${plan.durationDays} days • '
                                            '${plan.currencyCode} '
                                            '${(plan.priceMinorUnits / 100).toStringAsFixed(2)}',
                                          ),
                                          if (plan.description != null &&
                                              plan.description!.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              plan.description!,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                          const SizedBox(height: 7),
                                          Text(
                                            plan.isActive ? 'ACTIVE' : 'INACTIVE',
                                            style: TextStyle(
                                              color: plan.isActive
                                                  ? const Color(0xFF3C9C77)
                                                  : Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 11,
                                              letterSpacing: 0.8,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    PopupMenuButton<String>(
                                      onSelected: (value) async {
                                        if (value == 'edit') {
                                          await _showPlanDialog(
                                            context,
                                            viewModel,
                                            plan: plan,
                                          );
                                        } else if (value == 'toggle') {
                                          await viewModel.setActive(
                                            plan,
                                            !plan.isActive,
                                          );
                                        }
                                      },
                                      itemBuilder: (_) => [
                                        const PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Edit plan'),
                                        ),
                                        PopupMenuItem(
                                          value: 'toggle',
                                          child: Text(
                                            plan.isActive
                                                ? 'Deactivate'
                                                : 'Activate',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
        ),
      ),
    );
  }

  Future<void> _showPlanDialog(
    BuildContext context,
    MembershipPlansViewModel viewModel, {
    MembershipPlan? plan,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _PlanFormDialog(
        viewModel: viewModel,
        plan: plan,
      ),
    );
    if (saved == true) await viewModel.initialise();
  }

  @override
  MembershipPlansViewModel viewModelBuilder(BuildContext context) =>
      MembershipPlansViewModel();

  @override
  void onViewModelReady(MembershipPlansViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

class _EmptyPlans extends StatelessWidget {
  const _EmptyPlans();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.card_membership_rounded, size: 54),
            SizedBox(height: 12),
            Text(
              'No membership plans yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            SizedBox(height: 5),
            Text('Create plans such as monthly, quarterly or yearly.'),
          ],
        ),
      ),
    );
  }
}

class _PlanFormDialog extends StatefulWidget {
  const _PlanFormDialog({
    required this.viewModel,
    this.plan,
  });

  final MembershipPlansViewModel viewModel;
  final MembershipPlan? plan;

  @override
  State<_PlanFormDialog> createState() => _PlanFormDialogState();
}

class _PlanFormDialogState extends State<_PlanFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _duration;
  late final TextEditingController _price;
  late final TextEditingController _description;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    _name = TextEditingController(text: plan?.name ?? '');
    _duration = TextEditingController(
      text: plan?.durationDays.toString() ?? '30',
    );
    _price = TextEditingController(
      text: plan == null
          ? ''
          : (plan.priceMinorUnits / 100).toStringAsFixed(2),
    );
    _description = TextEditingController(text: plan?.description ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _duration.dispose();
    _price.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.plan != null;
    return AlertDialog(
      title: Text(editing ? 'Edit membership plan' : 'Create membership plan'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _input(_name, 'Plan name', required: true),
                _input(
                  _duration,
                  'Duration (days)',
                  required: true,
                  keyboard: TextInputType.number,
                  validator: (value) {
                    final days = int.tryParse(value ?? '');
                    return days == null || days <= 0
                        ? 'Enter a duration greater than zero'
                        : null;
                  },
                ),
                _input(
                  _price,
                  'Price (PKR)',
                  required: true,
                  keyboard:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: (value) {
                    final price = double.tryParse(value ?? '');
                    return price == null || price < 0
                        ? 'Enter a valid non-negative price'
                        : null;
                  },
                ),
                _input(
                  _description,
                  'Description (optional)',
                  maxLines: 3,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(editing ? 'Save changes' : 'Create plan'),
        ),
      ],
    );
  }

  Widget _input(
    TextEditingController controller,
    String label, {
    bool required = false,
    TextInputType keyboard = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label),
        validator: validator ??
            (required
                ? (value) => value == null || value.trim().isEmpty
                    ? '$label is required'
                    : null
                : null),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final days = int.parse(_duration.text.trim());
    final amount = double.parse(_price.text.trim());
    setState(() => _saving = true);
    try {
      final plan = widget.plan;
      if (plan == null) {
        await widget.viewModel.addPlan(
          name: _name.text,
          durationDays: days,
          priceMinorUnits: (amount * 100).round(),
          description: _description.text,
        );
      } else {
        await widget.viewModel.updatePlan(
          plan: plan,
          name: _name.text,
          durationDays: days,
          priceMinorUnits: (amount * 100).round(),
          description: _description.text,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save plan: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
