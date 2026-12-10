import '../database/app_database.dart';
import '../database/daos/fitness_dao.dart';

class FitnessRepository {
  FitnessRepository(AppDatabase database) : _dao = database.fitnessDao;

  final FitnessDao _dao;

  Future<List<WorkoutPlan>> getWorkoutPlans({bool activeOnly = false}) =>
      _dao.getWorkoutPlans(activeOnly: activeOnly);

  Future<int> addWorkoutPlan(WorkoutPlansCompanion plan) =>
      _dao.saveWorkoutPlan(plan);

  Future<int> updateWorkoutPlan(WorkoutPlan plan) =>
      _dao.updateWorkoutPlan(plan);

  Future<List<WorkoutExercise>> getWorkoutExercises(int planId) =>
      _dao.getWorkoutExercises(planId);

  Future<int> addWorkoutExercise(WorkoutExercisesCompanion exercise) =>
      _dao.addWorkoutExercise(exercise);

  Future<int> removeWorkoutExercise(int id) =>
      _dao.removeWorkoutExercise(id);

  Future<List<DietPlan>> getDietPlans({bool activeOnly = false}) =>
      _dao.getDietPlans(activeOnly: activeOnly);

  Future<int> addDietPlan(DietPlansCompanion plan) =>
      _dao.saveDietPlan(plan);

  Future<List<DietMeal>> getDietMeals(int planId) =>
      _dao.getDietMeals(planId);

  Future<int> addDietMeal(DietMealsCompanion meal) =>
      _dao.addDietMeal(meal);

  Future<int> assignPlans(MemberFitnessPlansCompanion assignment) =>
      _dao.assignFitnessPlans(assignment);

  Future<List<MemberFitnessPlan>> getMemberPlans(int memberId) =>
      _dao.getMemberFitnessPlans(memberId);

  Future<int> setPlanStatus(int id, String status) =>
      _dao.setFitnessPlanStatus(id, status);

  Future<int> addProgress(FitnessProgressRecordsCompanion record) =>
      _dao.addProgressRecord(record);

  Future<List<FitnessProgressRecord>> getProgressHistory(int memberId) =>
      _dao.getProgressHistory(memberId);
}
