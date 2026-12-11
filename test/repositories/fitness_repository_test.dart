import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/fitness_repository.dart';

void main() {
  late AppDatabase database;
  late FitnessRepository repository;
  late int memberId;

  setUp(() async {
    database = AppDatabase.forTesting(NativeDatabase.memory());
    repository = FitnessRepository(database);
    memberId = await database
        .into(database.members)
        .insert(
          MembersCompanion.insert(
            memberCode: 'FIT-001',
            fullName: 'Fitness Test',
            phone: '03000000000',
            registrationDate: DateTime(2026, 1, 1),
          ),
        );
  });

  tearDown(() async => database.close());

  test('creates workout plan and stores ordered exercises', () async {
    final planId = await repository.addWorkoutPlan(
      WorkoutPlansCompanion.insert(name: 'Beginner Strength'),
    );
    await repository.addWorkoutExercise(
      WorkoutExercisesCompanion.insert(
        workoutPlanId: planId,
        dayNumber: 1,
        exerciseName: 'Squat',
        sets: 3,
        reps: 12,
      ),
    );
    await repository.addWorkoutExercise(
      WorkoutExercisesCompanion.insert(
        workoutPlanId: planId,
        dayNumber: 1,
        exerciseName: 'Push-up',
        sets: 3,
        reps: 10,
        sortOrder: const Value(1),
      ),
    );

    final exercises = await repository.getWorkoutExercises(planId);
    expect(exercises.map((item) => item.exerciseName).toList(), [
      'Squat',
      'Push-up',
    ]);
  });

  test('rejects invalid workout exercises', () {
    expect(
      () => repository.addWorkoutExercise(
        WorkoutExercisesCompanion.insert(
          workoutPlanId: 1,
          dayNumber: 8,
          exerciseName: 'Squat',
          sets: 3,
          reps: 12,
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('creates diet plans and stores meals', () async {
    final planId = await repository.addDietPlan(
      DietPlansCompanion.insert(
        name: 'Balanced Plan',
        dailyCalorieTarget: const Value(2200),
      ),
    );
    await repository.addDietMeal(
      DietMealsCompanion.insert(
        dietPlanId: planId,
        dayNumber: 1,
        mealType: 'breakfast',
        mealName: 'Oats and eggs',
        calories: const Value(450),
      ),
    );

    final meals = await repository.getDietMeals(planId);
    expect(meals, hasLength(1));
    expect(meals.single.calories, 450);
  });

  test('assigns workout and diet plans to active members', () async {
    final workoutId = await repository.addWorkoutPlan(
      WorkoutPlansCompanion.insert(name: 'Strength'),
    );
    final dietId = await repository.addDietPlan(
      DietPlansCompanion.insert(name: 'Maintenance'),
    );
    final assignmentId = await repository.assignPlans(
      MemberFitnessPlansCompanion.insert(
        memberId: memberId,
        workoutPlanId: Value(workoutId),
        dietPlanId: Value(dietId),
        startDate: DateTime(2026, 12, 1),
      ),
    );

    final plans = await repository.getMemberPlans(memberId);
    expect(plans.single.id, assignmentId);
    expect(plans.single.workoutPlanId, workoutId);
    expect(plans.single.dietPlanId, dietId);
  });

  test('rejects fitness plan assignment without either plan', () {
    expect(
      () => repository.assignPlans(
        MemberFitnessPlansCompanion.insert(
          memberId: memberId,
          startDate: DateTime(2026, 12, 1),
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test(
    'records progress measurements and returns chronological history',
    () async {
      await repository.addProgress(
        FitnessProgressRecordsCompanion.insert(
          memberId: memberId,
          recordedAt: Value(DateTime(2026, 12, 2)),
          weightKg: const Value(80.0),
          waistCm: const Value(90),
        ),
      );
      await repository.addProgress(
        FitnessProgressRecordsCompanion.insert(
          memberId: memberId,
          recordedAt: Value(DateTime(2026, 12, 9)),
          weightKg: const Value(78.5),
          bodyFatPercent: const Value(19.5),
        ),
      );

      final history = await repository.getProgressHistory(memberId);
      expect(history, hasLength(2));
      expect(history.first.weightKg, 80);
      expect(history.last.weightKg, 78.5);
    },
  );

  test('rejects empty or impossible progress measurements', () {
    expect(
      () => repository.addProgress(
        FitnessProgressRecordsCompanion.insert(memberId: memberId),
      ),
      throwsA(isA<StateError>()),
    );
    expect(
      () => repository.addProgress(
        FitnessProgressRecordsCompanion.insert(
          memberId: memberId,
          bodyFatPercent: const Value(105),
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });
}
