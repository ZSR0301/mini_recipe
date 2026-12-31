import 'package:flutter_test/flutter_test.dart';
import 'package:how_to_cook/main.dart';
import 'package:how_to_cook/services/cook_log_store.dart';
import 'package:how_to_cook/services/favorites_store.dart';
import 'package:how_to_cook/services/history_store.dart';
import 'package:how_to_cook/services/meal_plan_store.dart';
import 'package:how_to_cook/services/recipe_repository.dart';
import 'package:how_to_cook/services/user_recipe_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await RecipeRepository.instance.load();
  });

  testWidgets('Shell shows home title', (tester) async {
    final fav = FavoritesStore();
    await fav.load();
    final history = HistoryStore();
    await history.load();
    final userRecipes = UserRecipeStore();
    await userRecipes.load();
    final cookLogs = CookLogStore();
    await cookLogs.load();
    final mealPlan = MealPlanStore();
    await mealPlan.load();
    await tester.pumpWidget(HowToCookApp(
      favorites: fav,
      history: history,
      userRecipes: userRecipes,
      cookLogs: cookLogs,
      mealPlan: mealPlan,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('mini食谱'), findsWidgets);
    expect(find.text('分类浏览'), findsOneWidget);
    expect(find.text('最近浏览'), findsOneWidget);
  });
}
