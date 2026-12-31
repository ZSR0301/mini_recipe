import 'package:flutter/material.dart';

import '../main.dart';
import '../models/recipe.dart';
import '../routes/recipe_nav.dart';
import '../services/meal_plan_store.dart';
import '../services/recipe_repository.dart';
import '../theme/app_theme.dart';
import 'shopping_list_screen.dart';

const _kWeekdayNames = ['一', '二', '三', '四', '五', '六', '日'];

/// 本周菜单规划：未来 7 天（从今天开始），每天可以安排几道菜；
/// 可以从这里一键把这 7 天安排的菜汇总生成购物清单。
class MealPlanScreen extends StatefulWidget {
  const MealPlanScreen({super.key});

  @override
  State<MealPlanScreen> createState() => _MealPlanScreenState();
}

class _MealPlanScreenState extends State<MealPlanScreen> {
  late final List<DateTime> _days;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    _days = List.generate(7, (i) => start.add(Duration(days: i)));
  }

  @override
  Widget build(BuildContext context) {
    final plan = MealPlanScope.of(context);
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        elevation: 0,
        title: const Text('本周菜单'),
        actions: [
          TextButton.icon(
            onPressed: () => _generateShoppingList(context, plan),
            icon: const Icon(Icons.shopping_cart_outlined, color: AppTheme.coral),
            label: const Text('购物清单', style: TextStyle(color: AppTheme.coral)),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: plan,
        builder: (context, _) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            itemCount: _days.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) => _DayCard(day: _days[i], plan: plan),
          );
        },
      ),
    );
  }

  void _generateShoppingList(BuildContext context, MealPlanStore plan) {
    final ids = plan.recipeIdsInRange(_days.first, _days.last);
    if (ids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('本周还没安排菜谱，先加几道菜吧')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ShoppingListScreen(recipeIds: ids)),
    );
  }
}

class _DayCard extends StatelessWidget {
  final DateTime day;
  final MealPlanStore plan;
  const _DayCard({required this.day, required this.plan});

  bool get _isToday {
    final now = DateTime.now();
    return day.year == now.year && day.month == now.month && day.day == now.day;
  }

  @override
  Widget build(BuildContext context) {
    final ids = plan.recipeIdsFor(day);
    final recipes = ids
        .map((id) => RecipeRepository.instance.byId(id))
        .whereType<Recipe>()
        .toList();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.logoCard(radius: AppTheme.radius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '${day.month}月${day.day}日 · 周${_kWeekdayNames[day.weekday - 1]}',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: _isToday ? AppTheme.coral : AppTheme.ink,
                ),
              ),
              if (_isToday) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.coral,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    '今天',
                    style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
              const Spacer(),
              IconButton(
                tooltip: '添加菜谱',
                icon: const Icon(Icons.add_circle_outline, color: AppTheme.coral),
                onPressed: () => _pickRecipe(context, day, plan),
              ),
            ],
          ),
          if (recipes.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 2),
              child: Text('还没安排，点右上角加一道菜', style: TextStyle(color: AppTheme.muted, fontSize: 13)),
            )
          else
            ...recipes.map((r) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(r.categoryName, style: const TextStyle(fontSize: 12, color: AppTheme.muted)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    color: AppTheme.muted,
                    onPressed: () => plan.removeRecipe(day, r.id),
                  ),
                  onTap: () => openRecipeDetail(context, recipe: r),
                )),
        ],
      ),
    );
  }

  Future<void> _pickRecipe(BuildContext context, DateTime day, MealPlanStore plan) async {
    final controller = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final q = controller.text.trim();
            final results = q.isEmpty ? const <Recipe>[] : RecipeRepository.instance.search(q);
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.7,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '给 ${day.month}月${day.day}日 加一道菜',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: controller,
                      autofocus: true,
                      decoration: const InputDecoration(
                        hintText: '搜索菜名或原料…',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (_) => setSheetState(() {}),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: results.isEmpty
                          ? Center(
                              child: Text(
                                q.isEmpty ? '输入菜名或原料开始搜索' : '没有搜到相关菜谱',
                                style: const TextStyle(color: AppTheme.muted),
                              ),
                            )
                          : ListView.builder(
                              itemCount: results.length,
                              itemBuilder: (context, i) {
                                final r = results[i];
                                return ListTile(
                                  title: Text(r.title),
                                  subtitle: Text(r.categoryName),
                                  onTap: () async {
                                    await plan.addRecipe(day, r.id);
                                    if (context.mounted) Navigator.of(context).pop();
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
