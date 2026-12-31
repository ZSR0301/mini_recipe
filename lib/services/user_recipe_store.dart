import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/recipe.dart';

/// 用户手动添加的菜谱，和内置 HowToCook 数据（assets/recipes_db.json）分开存储，
/// 保存在本地 SharedPreferences 中，不随 App 更新/重装丢失内置数据。
class UserRecipeStore extends ChangeNotifier {
  static const _key = 'user_recipes_v1';
  final List<Recipe> _recipes = [];
  bool _loaded = false;

  bool get isLoaded => _loaded;
  List<Recipe> get recipes => List.unmodifiable(_recipes);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    _recipes.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        _recipes.addAll(
          list.map((e) => Recipe.fromJson(e as Map<String, dynamic>)),
        );
      } catch (_) {
        // 数据损坏时忽略，避免启动崩溃；相当于清空用户菜谱。
      }
    }
    _loaded = true;
    notifyListeners();
  }

  Recipe? byId(String id) {
    try {
      return _recipes.firstWhere((r) => r.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> add(Recipe recipe) async {
    _recipes.removeWhere((r) => r.id == recipe.id);
    _recipes.insert(0, recipe);
    notifyListeners();
    await _persist();
  }

  Future<void> remove(String id) async {
    _recipes.removeWhere((r) => r.id == id);
    notifyListeners();
    await _persist();
  }

  /// 用备份文件里的菜谱整体替换当前的「我的菜谱」（用于数据恢复）。
  Future<void> restoreAll(List<Recipe> recipes) async {
    _recipes
      ..clear()
      ..addAll(recipes);
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonEncode(_recipes.map((r) => r.toJson()).toList());
    await prefs.setString(_key, raw);
  }
}
