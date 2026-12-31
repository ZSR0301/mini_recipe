import 'package:flutter/material.dart';

import 'screens/shell_screen.dart';
import 'services/favorites_store.dart';
import 'services/history_store.dart';
import 'services/process_image_service.dart';
import 'services/recipe_repository.dart';
import 'services/tips_repository.dart';
import 'services/ringtone_settings.dart';
import 'services/timer_alarm_service.dart';
import 'services/cook_log_store.dart';
import 'services/meal_plan_store.dart';
import 'services/user_recipe_store.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RecipeRepository.instance.load();
  await TipsRepository.instance.load();
  await ProcessImageService.instance.ensureLoaded();
  await RingtoneSettings.instance.load();
  await TimerAlarmService.instance.init();
  final favorites = FavoritesStore();
  await favorites.load();
  final history = HistoryStore();
  await history.load();
  final userRecipes = UserRecipeStore();
  await userRecipes.load();
  RecipeRepository.instance.setUserRecipes(userRecipes.recipes);
  userRecipes.addListener(() {
    RecipeRepository.instance.setUserRecipes(userRecipes.recipes);
  });
  final cookLogs = CookLogStore();
  await cookLogs.load();
  final mealPlan = MealPlanStore();
  await mealPlan.load();
  runApp(HowToCookApp(
    favorites: favorites,
    history: history,
    userRecipes: userRecipes,
    cookLogs: cookLogs,
    mealPlan: mealPlan,
  ));
}

class HowToCookApp extends StatelessWidget {
  final FavoritesStore favorites;
  final HistoryStore history;
  final UserRecipeStore userRecipes;
  final CookLogStore cookLogs;
  final MealPlanStore mealPlan;
  const HowToCookApp({
    super.key,
    required this.favorites,
    required this.history,
    required this.userRecipes,
    required this.cookLogs,
    required this.mealPlan,
  });

  @override
  Widget build(BuildContext context) {
    // Do NOT ListenableBuilder-wrap MaterialApp — rebuilding it can drop
    // the Navigator stack and make list taps look "dead" after browse/fav updates.
    return FavoritesScope(
      store: favorites,
      child: HistoryScope(
        store: history,
        child: UserRecipeScope(
          store: userRecipes,
          child: CookLogScope(
            store: cookLogs,
            child: MealPlanScope(
              store: mealPlan,
              child: MaterialApp(
                navigatorKey: appNavigatorKey,
                title: 'mini食谱',
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light(),
                home: const ShellScreen(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FavoritesScope extends InheritedNotifier<FavoritesStore> {
  const FavoritesScope({
    super.key,
    required FavoritesStore store,
    required super.child,
  }) : super(notifier: store);

  static FavoritesStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<FavoritesScope>();
    assert(scope != null, 'FavoritesScope not found');
    return scope!.notifier!;
  }
}

class HistoryScope extends InheritedNotifier<HistoryStore> {
  const HistoryScope({
    super.key,
    required HistoryStore store,
    required super.child,
  }) : super(notifier: store);

  static HistoryStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<HistoryScope>();
    assert(scope != null, 'HistoryScope not found');
    return scope!.notifier!;
  }
}

class UserRecipeScope extends InheritedNotifier<UserRecipeStore> {
  const UserRecipeScope({
    super.key,
    required UserRecipeStore store,
    required super.child,
  }) : super(notifier: store);

  static UserRecipeStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<UserRecipeScope>();
    assert(scope != null, 'UserRecipeScope not found');
    return scope!.notifier!;
  }
}

class CookLogScope extends InheritedNotifier<CookLogStore> {
  const CookLogScope({
    super.key,
    required CookLogStore store,
    required super.child,
  }) : super(notifier: store);

  static CookLogStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<CookLogScope>();
    assert(scope != null, 'CookLogScope not found');
    return scope!.notifier!;
  }
}

class MealPlanScope extends InheritedNotifier<MealPlanStore> {
  const MealPlanScope({
    super.key,
    required MealPlanStore store,
    required super.child,
  }) : super(notifier: store);

  static MealPlanStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<MealPlanScope>();
    assert(scope != null, 'MealPlanScope not found');
    return scope!.notifier!;
  }
}
