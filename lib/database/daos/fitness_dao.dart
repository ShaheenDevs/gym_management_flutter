import 'package:drift/drift.dart';

import '../app_database.dart';

part 'fitness_dao.g.dart';

@DriftAccessor(
  tables: [
    Members,
    WorkoutPlans,
    WorkoutExercises,
    DietPlans,
    DietMeals,
    MemberFitnessPlans,
    FitnessProgressRecords,
  ],
)
class FitnessDao extends DatabaseAccessor<AppDatabase> with _$FitnessDaoMixin {
  FitnessDao(super.db);

  Future<List<WorkoutPlan>> getWorkoutPlans({bool activeOnly = false}) {
    final query = select(workoutPlans);
    if (activeOnly) query.where((row) => row.isActive.equals(true));
    query.orderBy([(row) => OrderingTerm.asc(row.name)]);
    return query.get();
  }

  Future<int> saveWorkoutPlan(WorkoutPlansCompanion plan) {
    if (plan.name.value.trim().isEmpty) {
      throw StateError('Workout plan name is required.');
    }
    return into(workoutPlans).insert(plan);
  }

  Future<int> updateWorkoutPlan(WorkoutPlan plan) {
    if (plan.name.trim().isEmpty) {
      throw StateError('Workout plan name is required.');
    }
    return update(
      workoutPlans,
    ).replace(plan).then((updated) => updated ? plan.id : 0);
  }

  Future<List<WorkoutExercise>> getWorkoutExercises(int planId) =>
      (select(workoutExercises)
            ..where((row) => row.workoutPlanId.equals(planId))
            ..orderBy([
              (row) => OrderingTerm.asc(row.dayNumber),
              (row) => OrderingTerm.asc(row.sortOrder),
            ]))
          .get();

  Future<int> addWorkoutExercise(WorkoutExercisesCompanion exercise) {
    if (exercise.exerciseName.value.trim().isEmpty ||
        exercise.dayNumber.value < 1 ||
        exercise.dayNumber.value > 7 ||
        exercise.sets.value <= 0 ||
        exercise.reps.value <= 0 ||
        (exercise.restSeconds.present && exercise.restSeconds.value < 0)) {
      throw StateError(
        'Exercise name, day (1–7), sets and reps must be valid.',
      );
    }
    return into(workoutExercises).insert(exercise);
  }

  Future<int> removeWorkoutExercise(int id) =>
      (delete(workoutExercises)..where((row) => row.id.equals(id))).go();

  Future<List<DietPlan>> getDietPlans({bool activeOnly = false}) {
    final query = select(dietPlans);
    if (activeOnly) query.where((row) => row.isActive.equals(true));
    query.orderBy([(row) => OrderingTerm.asc(row.name)]);
    return query.get();
  }

  Future<int> saveDietPlan(DietPlansCompanion plan) {
    if (plan.name.value.trim().isEmpty) {
      throw StateError('Diet plan name is required.');
    }
    if (plan.dailyCalorieTarget.present &&
        (plan.dailyCalorieTarget.value ?? 0) <= 0) {
      throw StateError('Daily calorie target must be greater than zero.');
    }
    return into(dietPlans).insert(plan);
  }

  Future<List<DietMeal>> getDietMeals(int planId) =>
      (select(dietMeals)
            ..where((row) => row.dietPlanId.equals(planId))
            ..orderBy([
              (row) => OrderingTerm.asc(row.dayNumber),
              (row) => OrderingTerm.asc(row.sortOrder),
            ]))
          .get();

  Future<int> addDietMeal(DietMealsCompanion meal) {
    const mealTypes = {'breakfast', 'lunch', 'dinner', 'snack'};
    if (meal.mealName.value.trim().isEmpty ||
        meal.dayNumber.value < 1 ||
        meal.dayNumber.value > 7 ||
        !mealTypes.contains(meal.mealType.value) ||
        (meal.calories.present && (meal.calories.value ?? 0) < 0)) {
      throw StateError('Meal details are invalid.');
    }
    return into(dietMeals).insert(meal);
  }

  Future<int> assignFitnessPlans(MemberFitnessPlansCompanion assignment) async {
    if (!assignment.workoutPlanId.present && !assignment.dietPlanId.present) {
      throw StateError('Select a workout plan, diet plan, or both.');
    }
    if (assignment.endDate.present &&
        assignment.endDate.value != null &&
        assignment.endDate.value!.isBefore(assignment.startDate.value)) {
      throw StateError('Plan end date cannot be before its start date.');
    }
    final member =
        await (select(members)
              ..where((row) => row.id.equals(assignment.memberId.value)))
            .getSingleOrNull();
    if (member == null) throw StateError('Member was not found.');
    if (member.status != 'active') {
      throw StateError('Fitness plans can only be assigned to active members.');
    }
    return into(memberFitnessPlans).insert(assignment);
  }

  Future<List<MemberFitnessPlan>> getMemberFitnessPlans(int memberId) =>
      (select(memberFitnessPlans)
            ..where((row) => row.memberId.equals(memberId))
            ..orderBy([(row) => OrderingTerm.desc(row.startDate)]))
          .get();

  Future<int> setFitnessPlanStatus(int id, String status) {
    if (!const {'active', 'completed', 'cancelled'}.contains(status)) {
      throw StateError('Invalid fitness plan status.');
    }
    return (update(memberFitnessPlans)..where((row) => row.id.equals(id)))
        .write(MemberFitnessPlansCompanion(status: Value(status)));
  }

  Future<int> addProgressRecord(FitnessProgressRecordsCompanion record) {
    final measurements = [
      record.weightKg,
      record.bodyFatPercent,
      record.chestCm,
      record.waistCm,
      record.hipsCm,
      record.armsCm,
      record.thighsCm,
    ];
    if (!measurements.any((value) => value.present && value.value != null)) {
      throw StateError('Enter at least one fitness measurement.');
    }
    for (final value in measurements) {
      if (value.present &&
          value.value != null &&
          (!value.value!.isFinite || value.value! <= 0)) {
        throw StateError(
          'Fitness measurements must be positive valid numbers.',
        );
      }
    }
    if (record.bodyFatPercent.present &&
        (record.bodyFatPercent.value ?? 0) > 100) {
      throw StateError('Body fat percentage cannot exceed 100.');
    }
    return into(fitnessProgressRecords).insert(record);
  }

  Future<List<FitnessProgressRecord>> getProgressHistory(int memberId) =>
      (select(fitnessProgressRecords)
            ..where((row) => row.memberId.equals(memberId))
            ..orderBy([(row) => OrderingTerm.asc(row.recordedAt)]))
          .get();
}
