import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cook_log.dart';

/// 用户"打卡"记录（做过某道菜 + 可选照片/备注），和内置数据分开持久化。
/// 元数据存 SharedPreferences，照片文件实际存在应用文档目录下的
/// `cook_logs/<recipeId>/` 里，SharedPreferences 只记录文件路径字符串。
class CookLogStore extends ChangeNotifier {
  static const _key = 'cook_logs_v1';
  final List<CookLog> _logs = []; // newest first
  bool _loaded = false;

  bool get isLoaded => _loaded;
  List<CookLog> get logs => List.unmodifiable(_logs);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    _logs.clear();
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        _logs.addAll(
          list.map((e) => CookLog.fromJson(e as Map<String, dynamic>)),
        );
      } catch (_) {
        // 数据损坏时忽略，避免启动崩溃；相当于清空打卡记录。
      }
    }
    _loaded = true;
    notifyListeners();
  }

  List<CookLog> logsFor(String recipeId) =>
      _logs.where((l) => l.recipeId == recipeId).toList();

  int countFor(String recipeId) => logsFor(recipeId).length;

  /// 已经打过卡的所有菜谱 id，按最近一次打卡时间倒序（去重）。
  List<String> get checkedRecipeIds {
    final seen = <String>{};
    final ordered = <String>[];
    for (final l in _logs) {
      if (seen.add(l.recipeId)) ordered.add(l.recipeId);
    }
    return ordered;
  }

  /// 新增一次打卡；[photoFiles] 是已经选好的图片临时文件，会被复制保存到
  /// 应用文档目录下，不依赖调用方保留原文件（image_picker 的临时文件可能
  /// 很快被系统清理）。
  Future<void> addCheckIn({
    required String recipeId,
    required String recipeTitle,
    List<File> photoFiles = const [],
    String? note,
  }) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final savedPaths = <String>[];
    if (photoFiles.isNotEmpty) {
      final dir = await _logDir(recipeId);
      for (var i = 0; i < photoFiles.length; i++) {
        final src = photoFiles[i];
        final ext =
            p.extension(src.path).isEmpty ? '.jpg' : p.extension(src.path);
        final dest = File(p.join(dir.path, '${ts}_$i$ext'));
        try {
          // 先尝试压缩（省存储空间），失败则原样复制，保证打卡动作本身不丢照片。
          final saved = await _compressAndSave(src, dest.path) ??
              await _fallbackCopy(src, dest.path);
          if (saved != null) savedPaths.add(saved);
        } catch (_) {
          // 单张图片保存失败不阻断打卡本身。
        }
      }
    }
    final log = CookLog(
      id: 'log_$ts',
      recipeId: recipeId,
      recipeTitle: recipeTitle,
      atMs: ts,
      photoPaths: savedPaths,
      note: (note != null && note.trim().isNotEmpty) ? note.trim() : null,
    );
    _logs.insert(0, log);
    notifyListeners();
    await _persist();
  }

  Future<void> deleteCheckIn(String logId) async {
    final idx = _logs.indexWhere((l) => l.id == logId);
    if (idx == -1) return;
    final log = _logs[idx];
    _logs.removeAt(idx);
    notifyListeners();
    await _persist();
    for (final path in log.photoPaths) {
      try {
        final f = File(path);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  /// 用备份文件里的打卡记录整体替换当前记录（用于数据恢复）。
  /// 注意：只恢复元数据，照片文件本身不在备份范围内，换机后
  /// [CookLog.photoPaths] 指向的文件大概率已经不存在，展示时要自行处理加载失败。
  Future<void> restoreAll(List<CookLog> logs) async {
    _logs
      ..clear()
      ..addAll(logs);
    notifyListeners();
    await _persist();
  }

  Future<Directory> _logDir(String recipeId) async {
    final root = await getApplicationDocumentsDirectory();
    final safe = recipeId.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_');
    final dir = Directory(p.join(root.path, 'cook_logs', safe));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// 压缩成长边 <=1080px、JPEG 质量 80 的版本再落盘；压缩失败返回 null，
  /// 由调用方回退到原图直接复制，保证打卡这个动作本身不会因为压缩失败而丢照片。
  Future<String?> _compressAndSave(File src, String destPath) async {
    try {
      final result = await FlutterImageCompress.compressAndGetFile(
        src.absolute.path,
        destPath,
        quality: 80,
        minWidth: 1080,
        minHeight: 1080,
        keepExif: false,
      );
      return result?.path;
    } catch (_) {
      return null;
    }
  }

  /// 压缩不支持的格式/平台时的兜底：原样复制一份过去，保证打卡不失败。
  Future<String?> _fallbackCopy(File src, String destPath) async {
    try {
      final dest = await src.copy(destPath);
      return dest.path;
    } catch (_) {
      return null;
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonEncode(_logs.map((l) => l.toJson()).toList());
    await prefs.setString(_key, raw);
  }
}
