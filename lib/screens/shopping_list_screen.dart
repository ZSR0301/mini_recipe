import 'package:flutter/material.dart';

import '../models/recipe.dart';
import '../services/recipe_repository.dart';
import '../theme/app_theme.dart';
import '../utils/recipe_parser.dart';

/// 根据选中的菜谱汇总原料生成购物清单。
///
/// 简化处理：同一道菜里完全相同文字的原料行会去重；不同菜谱之间不做
/// 「2 个 + 1 个 = 3 个」这种智能合并（不同写法的用量很难可靠解析），
/// 而是按菜谱分组展示，方便用户知道这条原料是哪道菜需要的。
class ShoppingListScreen extends StatefulWidget {
  final List<String> recipeIds;
  const ShoppingListScreen({super.key, required this.recipeIds});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  final Set<String> _checked = {};
  final List<_RecipeIngredients> _groups = [];
  int _totalItems = 0;

  @override
  void initState() {
    super.initState();
    final seenPerRecipe = <String>{};
    for (final id in widget.recipeIds) {
      final recipe = RecipeRepository.instance.byId(id);
      if (recipe == null) continue;
      final parsed = parseRecipeMarkdown(recipe.markdown);
      final items = <String>[];
      for (final s in parsed.sections) {
        if (s.title.contains('原料') || s.title.contains('用料')) {
          for (final raw in s.items) {
            final t = raw.trim();
            if (t.isEmpty) continue;
            if (seenPerRecipe.add('${recipe.id}::$t')) items.add(t);
          }
        }
      }
      if (items.isNotEmpty) {
        _groups.add(_RecipeIngredients(recipe: recipe, items: items));
      }
    }
    _totalItems = _groups.fold(0, (sum, g) => sum + g.items.length);
  }

  String _keyFor(Recipe r, String item) => '${r.id}::$item';

  @override
  Widget build(BuildContext context) {
    final allChecked = _totalItems > 0 && _checked.length == _totalItems;
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        elevation: 0,
        title: Text('购物清单（已勾 ${_checked.length}/$_totalItems）'),
        actions: [
          if (_totalItems > 0)
            TextButton(
              onPressed: allChecked
                  ? () => setState(_checked.clear)
                  : () => setState(() {
                        for (final g in _groups) {
                          for (final i in g.items) {
                            _checked.add(_keyFor(g.recipe, i));
                          }
                        }
                      }),
              child: Text(
                allChecked ? '清空勾选' : '全选',
                style: const TextStyle(color: AppTheme.coral, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
      body: _groups.isEmpty
          ? const Center(
              child: Text('这些菜谱里没有解析到原料信息', style: TextStyle(color: AppTheme.muted)),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                for (final g in _groups) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 4),
                    child: Text(
                      g.recipe.title,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                    ),
                  ),
                  for (final item in g.items)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _checked.contains(_keyFor(g.recipe, item)),
                      activeColor: AppTheme.coral,
                      title: Text(
                        item,
                        style: TextStyle(
                          decoration: _checked.contains(_keyFor(g.recipe, item))
                              ? TextDecoration.lineThrough
                              : null,
                          color: _checked.contains(_keyFor(g.recipe, item))
                              ? AppTheme.muted
                              : AppTheme.ink,
                        ),
                      ),
                      onChanged: (v) {
                        setState(() {
                          final key = _keyFor(g.recipe, item);
                          if (v == true) {
                            _checked.add(key);
                          } else {
                            _checked.remove(key);
                          }
                        });
                      },
                    ),
                ],
              ],
            ),
    );
  }
}

class _RecipeIngredients {
  final Recipe recipe;
  final List<String> items;
  const _RecipeIngredients({required this.recipe, required this.items});
}
