import 'package:drift/drift.dart';
import 'package:gym_management_flutter/app/app.locator.dart';
import 'package:gym_management_flutter/auth/auth_session_service.dart';
import 'package:gym_management_flutter/auth/role_permissions.dart';
import 'package:gym_management_flutter/database/app_database.dart';
import 'package:gym_management_flutter/repositories/fitness_repository.dart';
import 'package:stacked/stacked.dart';

class FitnessViewModel extends BaseViewModel {
  FitnessViewModel()
    : _database = locator<AppDatabase>(),
      _session = locator<AuthSessionService>() {
    _repository = FitnessRepository(_database);
  }

  final AppDatabase _database;
  final AuthSessionService _session;
  late final FitnessRepository _repository;

  List<Member> members = [];
  List<WorkoutPlan> workoutPlans = [];
  List<DietPlan> dietPlans = [];
  List<FitnessProgressRecord> progressRecords = [];
  int? selectedMemberId;
  String? errorMessage;
  String? successMessage;

  bool get canManage => _session.can(AppPermission.manageFitnessPlans);

  Future<void> initialise() async {
    if (!canManage) {
      errorMessage = 'You do not have permission to manage fitness plans.';
      notifyListeners();
      return;
    }
    setBusy(true);
    errorMessage = null;
    try {
      members = await _database.memberDao.getAllMembers();
      workoutPlans = await _repository.getWorkoutPlans();
      dietPlans = await _repository.getDietPlans();
      if (selectedMemberId != null) {
        progressRecords = await _repository.getProgressHistory(
          selectedMemberId!,
        );
      }
    } catch (_) {
      errorMessage = 'Fitness data could not be loaded. Please retry.';
    } finally {
      setBusy(false);
    }
  }

  Future<List<WorkoutExercise>> initialiseExercises(int planId) =>
      _repository.getWorkoutExercises(planId);

  Future<List<DietMeal>> initialiseMeals(int planId) =>
      _repository.getDietMeals(planId);

  Future<void> selectMember(int? memberId) async {
    selectedMemberId = memberId;
    progressRecords = memberId == null
        ? []
        : await _repository.getProgressHistory(memberId);
    notifyListeners();
  }

  Future<void> addWorkoutPlan(String name, String description) async {
    _requirePermission();
    await _repository.addWorkoutPlan(
      WorkoutPlansCompanion.insert(
        name: name.trim(),
        description: description.trim().isEmpty
            ? const Value.absent()
            : Value(description.trim()),
      ),
    );
    successMessage = 'Workout plan created.';
    await initialise();
  }

  Future<void> addExercise({
    required int planId,
    required int day,
    required String name,
    required int sets,
    required int reps,
  }) async {
    _requirePermission();
    await _repository.addWorkoutExercise(
      WorkoutExercisesCompanion.insert(
        workoutPlanId: planId,
        dayNumber: day,
        exerciseName: name.trim(),
        sets: sets,
        reps: reps,
      ),
    );
    successMessage = 'Exercise added to workout plan.';
    notifyListeners();
  }

  Future<void> addDietPlan(
    String name,
    String description,
    int? calories,
  ) async {
    _requirePermission();
    await _repository.addDietPlan(
      DietPlansCompanion.insert(
        name: name.trim(),
        description: description.trim().isEmpty
            ? const Value.absent()
            : Value(description.trim()),
        dailyCalorieTarget: calories == null
            ? const Value.absent()
            : Value(calories),
      ),
    );
    successMessage = 'Diet plan created.';
    await initialise();
  }

  Future<void> addMeal({
    required int planId,
    required int day,
    required String type,
    required String name,
    required String description,
    int? calories,
  }) async {
    _requirePermission();
    await _repository.addDietMeal(
      DietMealsCompanion.insert(
        dietPlanId: planId,
        dayNumber: day,
        mealType: type,
        mealName: name.trim(),
        description: description.trim().isEmpty
            ? const Value.absent()
            : Value(description.trim()),
        calories: calories == null ? const Value.absent() : Value(calories),
      ),
    );
    successMessage = 'Meal added to diet plan.';
    notifyListeners();
  }

  Future<void> assignPlans({
    required int memberId,
    int? workoutPlanId,
    int? dietPlanId,
    required DateTime startDate,
  }) async {
    _requirePermission();
    await _repository.assignPlans(
      MemberFitnessPlansCompanion.insert(
        memberId: memberId,
        workoutPlanId: workoutPlanId == null
            ? const Value.absent()
            : Value(workoutPlanId),
        dietPlanId: dietPlanId == null
            ? const Value.absent()
            : Value(dietPlanId),
        startDate: startDate,
      ),
    );
    successMessage = 'Fitness plans assigned to member.';
    notifyListeners();
  }

  Future<void> addProgress({
    required int memberId,
    double? weightKg,
    double? bodyFatPercent,
    double? waistCm,
    String? notes,
  }) async {
    _requirePermission();
    await _repository.addProgress(
      FitnessProgressRecordsCompanion.insert(
        memberId: memberId,
        weightKg: weightKg == null ? const Value.absent() : Value(weightKg),
        bodyFatPercent: bodyFatPercent == null
            ? const Value.absent()
            : Value(bodyFatPercent),
        waistCm: waistCm == null ? const Value.absent() : Value(waistCm),
        notes: notes == null || notes.trim().isEmpty
            ? const Value.absent()
            : Value(notes.trim()),
      ),
    );
    successMessage = 'Fitness progress saved.';
    await selectMember(memberId);
  }

  void _requirePermission() {
    if (!canManage) {
      throw StateError('You do not have permission to manage fitness plans.');
    }
  }
}
