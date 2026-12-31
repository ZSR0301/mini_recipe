import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 每周菜单规划：日期（`yyyy-MM-dd`）→ 当天计划做的菜谱 id 列表。
/// 用真实日期而不是「周一/周二」这种标签，跨周也不会错乱；
/// 纯本地持久化，和收藏 / 我的菜谱走一样的 SharedPreferences 模式。
class MealPlanStore extends ChangeNotifier {
  static const _key = 'meal_plan_v1';
  final Map<String, List<String>> _plan = {};
  bool _loaded = false;

  bool get isLoaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    _plan.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        map.forEach((k, v) {
          _plan[k] = (v as List<dynamic>).map((e) => e as String).toList();
        });
      } catch (_) {
        // 数据损坏时忽略，避免启动崩溃；相当于清空菜单规划。
      }
    }
    _loaded = true;
    notifyListeners();
  }

  static String keyFor(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  List<String> recipeIdsFor(DateTime day) =>
      List.unmodifiable(_plan[keyFor(day)] ?? const []);

  Future<void> addRecipe(DateTime day, String recipeId) async {
    final key = keyFor(day);
    final list = _plan.putIfAbsent(key, () => []);
    if (!list.contains(recipeId)) list.add(recipeId);
    notifyListeners();
    await _persist();
  }

  Future<void> removeRecipe(DateTime day, String recipeId) async {
    final key = keyFor(day);
    _plan[key]?.remove(recipeId);
    if (_plan[key]?.isEmpty ?? false) _plan.remove(key);
    notifyListeners();
    await _persist();
  }

  /// 给定日期范围内全部已安排的菜谱 id（去重，保持首次出现的顺序），
  /// 用于「生成购物清单」一次性汇总这一周要用到的原料。
  List<String> recipeIdsInRange(DateTime start, DateTime end) {
    final seen = <String>{};
    final ordered = <String>[];
    for (var d = start; !d.isAfter(end); d = d.add(const Duration(days: 1))) {
      for (final id in recipeIdsFor(d)) {
        if (seen.add(id)) ordered.add(id);
      }
    }
    return ordered;
  }

  /// 导出整个菜单规划（日期 → 菜谱 id 列表），用于数据备份。
  Map<String, List<String>> toJson() =>
      _plan.map((k, v) => MapEntry(k, List<String>.from(v)));

  /// 用备份文件里的菜单规划整体替换当前规划（用于数据恢复）。
  Future<void> restoreFromJson(Map<String, dynamic> data) async {
    _plan.clear();
    data.forEach((k, v) {
      _plan[k] = (v as List<dynamic>).map((e) => e as String).toList();
    });
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_plan));
  }
}
