import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/cook_log.dart';
import '../models/recipe.dart';
import 'cook_log_store.dart';
import 'favorites_store.dart';
import 'history_store.dart';
import 'meal_plan_store.dart';
import 'user_recipe_store.dart';

/// 本地数据导出 / 备份：把收藏、我的菜谱、本周菜单规划、搜索与浏览历史、
/// 打卡记录打包成一个 JSON 文件，存在 App 文档目录下的 `backups/` 里，
/// 方便换机或重装前备份，也可以从之前导出的文件恢复。
///
/// 没有引入新的分享 / 文件选择库：文件就放在 App 自己的目录里，列表里可以
/// 用「其他应用打开」（复用项目里已有的 open_filex）转发出去，恢复则是从
/// 这里列出的历史备份里选一个，而不是去系统任意位置挑文件。
///
/// 已知限制：打卡记录里的照片文件本身不在备份范围内（只备份路径等元数据），
/// 换机后 [CookLog.photoPaths] 指向的文件大概率已经不存在。
class BackupService {
  static const _formatVersion = 1;

  static Future<Directory> _backupDir() async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory('${root.path}/backups');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static String _timestampName() {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_'
        '${two(now.hour)}${two(now.minute)}${two(now.second)}';
  }

  /// 导出当前数据到一个新的备份文件，返回这个文件。
  static Future<File> exportData({
    required FavoritesStore favorites,
    required HistoryStore history,
    required UserRecipeStore userRecipes,
    required CookLogStore cookLogs,
    required MealPlanStore mealPlan,
  }) async {
    final data = <String, dynamic>{
      'formatVersion': _formatVersion,
      'exportedAtMs': DateTime.now().millisecondsSinceEpoch,
      'favorites': favorites.ids.toList(),
      'searchHistory': history.searches,
      'browseHistory': history.browses.map((e) => e.toJson()).toList(),
      'userRecipes': userRecipes.recipes.map((r) => r.toJson()).toList(),
      'cookLogs': cookLogs.logs.map((l) => l.toJson()).toList(),
      'mealPlan': mealPlan.toJson(),
    };
    final dir = await _backupDir();
    final file = File('${dir.path}/howtocook_backup_${_timestampName()}.json');
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    return file;
  }

  /// 列出已经导出过的备份文件，按文件名（即时间戳）从新到旧排序。
  static Future<List<File>> listBackups() async {
    final dir = await _backupDir();
    if (!await dir.exists()) return const [];
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  static Future<void> deleteBackup(File file) async {
    if (await file.exists()) await file.delete();
  }

  /// 从备份文件恢复数据，整体覆盖当前的收藏 / 我的菜谱 / 历史 / 打卡 / 菜单规划。
  static Future<void> restoreFrom({
    required File file,
    required FavoritesStore favorites,
    required HistoryStore history,
    required UserRecipeStore userRecipes,
    required CookLogStore cookLogs,
    required MealPlanStore mealPlan,
  }) async {
    final raw = await file.readAsString();
    final data = jsonDecode(raw) as Map<String, dynamic>;

    final favIds = (data['favorites'] as List<dynamic>? ?? const [])
        .map((e) => e as String);
    await favorites.restoreIds(favIds);

    final searches = (data['searchHistory'] as List<dynamic>? ?? const [])
        .map((e) => e as String)
        .toList();
    await history.restoreSearches(searches);

    final browses = (data['browseHistory'] as List<dynamic>? ?? const [])
        .map((e) => BrowseEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    await history.restoreBrowses(browses);

    final recipes = (data['userRecipes'] as List<dynamic>? ?? const [])
        .map((e) => Recipe.fromJson(e as Map<String, dynamic>))
        .toList();
    await userRecipes.restoreAll(recipes);

    final logs = (data['cookLogs'] as List<dynamic>? ?? const [])
        .map((e) => CookLog.fromJson(e as Map<String, dynamic>))
        .toList();
    await cookLogs.restoreAll(logs);

    final plan =
        (data['mealPlan'] as Map<String, dynamic>?) ?? const <String, dynamic>{};
    await mealPlan.restoreFromJson(plan);
  }
}
