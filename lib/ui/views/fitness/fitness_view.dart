import 'package:flutter/material.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:stacked/stacked.dart';

import '../../common/preference_tab_bar.dart';
import 'fitness_viewmodel.dart';

class FitnessView extends StackedView<FitnessViewModel> {
  const FitnessView({super.key});

  @override
  Widget builder(BuildContext context, FitnessViewModel vm, Widget? child) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: const Text('Workout, Diet & Progress'),
          bottom: const PreferenceTabBar(
            isScrollable: true,
            tabs: [
              PreferenceTab(label: 'Workout', icon: Icons.fitness_center),
              PreferenceTab(label: 'Diet', icon: Icons.restaurant_menu),
              PreferenceTab(label: 'Progress', icon: Icons.monitor_weight),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: vm.isBusy ? null : vm.initialise,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: Stack(
          children: [
            const _FitnessBackdrop(),
            SafeArea(
              child: vm.isBusy && vm.members.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : Column(
                      children: [
                        if (vm.errorMessage != null)
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              vm.errorMessage!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ),
                        if (vm.successMessage != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            child: Text(
                              vm.successMessage!,
                              style: TextStyle(
                                color: dark ? Colors.greenAccent : Colors.green,
                              ),
                            ),
                          ),
                        Expanded(
                          child: TabBarView(
                            children: [
                              _workoutTab(context, vm),
                              _dietTab(context, vm),
                              _progressTab(context, vm),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _workoutTab(BuildContext context, FitnessViewModel vm) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionHeader(
          title: 'Workout plans',
          action: FilledButton.icon(
            onPressed: () => _createWorkout(context, vm),
            icon: const Icon(Icons.add),
            label: const Text('New plan'),
          ),
        ),
        if (vm.workoutPlans.isEmpty)
          const _EmptyFitnessState(
            message: 'No workout plans yet. Create your first plan.',
          )
        else
          ...vm.workoutPlans.map(
            (plan) => Card(
              child: ExpansionTile(
                title: Text(
                  plan.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(plan.description ?? 'Workout schedule'),
                children: [
                  FutureBuilder<List<WorkoutExercise>>(
                    future: vm.initialiseExercises(plan.id),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: LinearProgressIndicator(),
                        );
                      }
                      if (snapshot.data!.isEmpty) {
                        return const ListTile(
                          title: Text('No exercises added yet.'),
                        );
                      }
                      return Column(
                        children: snapshot.data!
                            .map(
                              (exercise) => ListTile(
                                dense: true,
                                title: Text(exercise.exerciseName),
                                subtitle: Text(
                                  'Day ${exercise.dayNumber} • ${exercise.sets} sets × ${exercise.reps} reps • ${exercise.restSeconds}s rest',
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: OutlinedButton.icon(
                      onPressed: () => _addExercise(context, vm, plan),
                      icon: const Icon(Icons.add),
                      label: const Text('Add exercise'),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _dietTab(BuildContext context, FitnessViewModel vm) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _SectionHeader(
          title: 'Diet plans',
          action: FilledButton.icon(
            onPressed: () => _createDiet(context, vm),
            icon: const Icon(Icons.add),
            label: const Text('New plan'),
          ),
        ),
        if (vm.dietPlans.isEmpty)
          const _EmptyFitnessState(
            message: 'No diet plans yet. Create a meal plan.',
          )
        else
          ...vm.dietPlans.map(
            (plan) => Card(
              child: ExpansionTile(
                title: Text(
                  plan.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  plan.dailyCalorieTarget == null
                      ? (plan.description ?? 'Meal plan')
                      : '${plan.dailyCalorieTarget} kcal/day',
                ),
                children: [
                  FutureBuilder<List<DietMeal>>(
                    future: vm.initialiseMeals(plan.id),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: LinearProgressIndicator(),
                        );
                      }
                      if (snapshot.data!.isEmpty) {
                        return const ListTile(
                          title: Text('No meals added yet.'),
                        );
                      }
                      return Column(
                        children: snapshot.data!
                            .map(
                              (meal) => ListTile(
                                dense: true,
                                title: Text(meal.mealName),
                                subtitle: Text(
                                  'Day ${meal.dayNumber} • ${meal.mealType} • ${meal.calories ?? '—'} kcal',
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: OutlinedButton.icon(
                      onPressed: () => _addMeal(context, vm, plan),
                      icon: const Icon(Icons.add),
                      label: const Text('Add meal'),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _progressTab(BuildContext context, FitnessViewModel vm) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Member progress',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: vm.selectedMemberId,
          decoration: const InputDecoration(labelText: 'Select member'),
          items: vm.members
              .where((m) => m.status == 'active')
              .map(
                (member) => DropdownMenuItem(
                  value: member.id,
                  child: Text(member.fullName),
                ),
              )
              .toList(),
          onChanged: vm.selectMember,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: vm.selectedMemberId == null
                  ? null
                  : () => _recordProgress(context, vm),
              icon: const Icon(Icons.add_chart),
              label: const Text('Record progress'),
            ),
            OutlinedButton.icon(
              onPressed: vm.selectedMemberId == null
                  ? null
                  : () => _assignPlans(context, vm),
              icon: const Icon(Icons.assignment_turned_in),
              label: const Text('Assign plans'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (vm.selectedMemberId == null)
          const _EmptyFitnessState(
            message: 'Select a member to view progress and assign plans.',
          )
        else if (vm.progressRecords.isEmpty)
          const _EmptyFitnessState(
            message: 'No progress measurements recorded for this member.',
          )
        else
          ...vm.progressRecords.reversed.map(
            (record) => Card(
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.monitor_weight_outlined),
                ),
                title: Text(
                  record.weightKg == null
                      ? 'Measurement'
                      : '${record.weightKg!.toStringAsFixed(1)} kg',
                ),
                subtitle: Text(
                  [
                    _measurement('Body fat', record.bodyFatPercent, '%'),
                    _measurement('Waist', record.waistCm, ' cm'),
                    if (record.notes != null && record.notes!.isNotEmpty)
                      record.notes!,
                  ].where((value) => value.isNotEmpty).join(' • '),
                ),
                trailing: Text(
                  '${record.recordedAt.day}/${record.recordedAt.month}/${record.recordedAt.year}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _measurement(String label, double? value, String unit) =>
      value == null ? '' : '$label: ${value.toStringAsFixed(1)}$unit';

  Future<void> _createWorkout(BuildContext context, FitnessViewModel vm) async {
    final name = TextEditingController();
    final description = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New workout plan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Plan name'),
            ),
            TextField(
              controller: description,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await vm.addWorkoutPlan(name.text, description.text);
    }
  }

  Future<void> _addExercise(
    BuildContext context,
    FitnessViewModel vm,
    WorkoutPlan plan,
  ) async {
    final name = TextEditingController();
    final day = TextEditingController(text: '1');
    final sets = TextEditingController(text: '3');
    final reps = TextEditingController(text: '12');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Add exercise • ${plan.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Exercise name'),
            ),
            TextField(
              controller: day,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Day (1–7)'),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: sets,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Sets'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: reps,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Reps'),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await vm.addExercise(
        planId: plan.id,
        day: int.tryParse(day.text) ?? 0,
        name: name.text,
        sets: int.tryParse(sets.text) ?? 0,
        reps: int.tryParse(reps.text) ?? 0,
      );
      await vm.initialise();
    }
  }

  Future<void> _createDiet(BuildContext context, FitnessViewModel vm) async {
    final name = TextEditingController();
    final description = TextEditingController();
    final calories = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New diet plan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(labelText: 'Plan name'),
            ),
            TextField(
              controller: description,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            TextField(
              controller: calories,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Daily calorie target (optional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await vm.addDietPlan(
        name.text,
        description.text,
        int.tryParse(calories.text),
      );
    }
  }

  Future<void> _addMeal(
    BuildContext context,
    FitnessViewModel vm,
    DietPlan plan,
  ) async {
    final name = TextEditingController();
    final day = TextEditingController(text: '1');
    final calories = TextEditingController();
    String type = 'breakfast';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('Add meal • ${plan.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Meal name'),
              ),
              TextField(
                controller: day,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Day (1–7)'),
              ),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Meal type'),
                items: const ['breakfast', 'lunch', 'dinner', 'snack']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (value) =>
                    setState(() => type = value ?? 'breakfast'),
              ),
              TextField(
                controller: calories,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Calories (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      await vm.addMeal(
        planId: plan.id,
        day: int.tryParse(day.text) ?? 0,
        type: type,
        name: name.text,
        description: '',
        calories: int.tryParse(calories.text),
      );
      await vm.initialise();
    }
  }

  Future<void> _recordProgress(
    BuildContext context,
    FitnessViewModel vm,
  ) async {
    final weight = TextEditingController();
    final fat = TextEditingController();
    final waist = TextEditingController();
    final notes = TextEditingController();
    final memberId = vm.selectedMemberId!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Record fitness progress'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: weight,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Weight (kg)'),
              ),
              TextField(
                controller: fat,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Body fat (%)'),
              ),
              TextField(
                controller: waist,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Waist (cm)'),
              ),
              TextField(
                controller: notes,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await vm.addProgress(
        memberId: memberId,
        weightKg: double.tryParse(weight.text),
        bodyFatPercent: double.tryParse(fat.text),
        waistCm: double.tryParse(waist.text),
        notes: notes.text,
      );
    }
  }

  Future<void> _assignPlans(BuildContext context, FitnessViewModel vm) async {
    int? workoutId;
    int? dietId;
    final memberId = vm.selectedMemberId!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Assign fitness plans'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int?>(
                initialValue: workoutId,
                decoration: const InputDecoration(labelText: 'Workout plan'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('No workout plan'),
                  ),
                  ...vm.workoutPlans.map(
                    (p) => DropdownMenuItem<int?>(
                      value: p.id,
                      child: Text(p.name),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() => workoutId = value),
              ),
              DropdownButtonFormField<int?>(
                initialValue: dietId,
                decoration: const InputDecoration(labelText: 'Diet plan'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('No diet plan'),
                  ),
                  ...vm.dietPlans.map(
                    (p) => DropdownMenuItem<int?>(
                      value: p.id,
                      child: Text(p.name),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() => dietId = value),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Assign'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && (workoutId != null || dietId != null)) {
      await vm.assignPlans(
        memberId: memberId,
        workoutPlanId: workoutId,
        dietPlanId: dietId,
        startDate: DateTime.now(),
      );
    }
  }

  @override
  FitnessViewModel viewModelBuilder(BuildContext context) => FitnessViewModel();

  @override
  void onViewModelReady(FitnessViewModel viewModel) {
    viewModel.initialise();
    super.onViewModelReady(viewModel);
  }
}

class _FitnessBackdrop extends StatelessWidget {
  const _FitnessBackdrop();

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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.action});
  final String title;
  final Widget action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        action,
      ],
    ),
  );
}

class _EmptyFitnessState extends StatelessWidget {
  const _EmptyFitnessState({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Center(child: Text(message, textAlign: TextAlign.center)),
    ),
  );
}
