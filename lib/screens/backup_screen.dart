import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';

import '../main.dart';
import '../services/backup_service.dart';
import '../theme/app_theme.dart';

/// 数据备份与恢复页：导出收藏 / 我的菜谱 / 本周菜单 / 历史 / 打卡记录到一个
/// JSON 文件，也可以从之前导出的文件恢复。
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  List<File> _backups = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final files = await BackupService.listBackups();
    if (!mounted) return;
    setState(() {
      _backups = files;
      _loading = false;
    });
  }

  Future<void> _export() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await BackupService.exportData(
        favorites: FavoritesScope.of(context),
        history: HistoryScope.of(context),
        userRecipes: UserRecipeScope.of(context),
        cookLogs: CookLogScope.of(context),
        mealPlan: MealPlanScope.of(context),
      );
      await _refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已导出：${file.path.split(Platform.pathSeparator).last}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导出失败：$e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(File file) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('恢复这份备份？'),
        content: const Text(
          '会用备份里的数据覆盖当前的收藏、我的菜谱、本周菜单、搜索浏览历史和打卡记录，'
          '当前数据会被替换，不能撤销。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.coral),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('恢复'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await BackupService.restoreFrom(
        file: file,
        favorites: FavoritesScope.of(context),
        history: HistoryScope.of(context),
        userRecipes: UserRecipeScope.of(context),
        cookLogs: CookLogScope.of(context),
        mealPlan: MealPlanScope.of(context),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已恢复，数据已更新')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('恢复失败：$e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(File file) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除这份备份？'),
        content: const Text('删除后不能恢复这份备份文件本身（当前 App 内的数据不受影响）。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await BackupService.deleteBackup(file);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        elevation: 0,
        title: const Text('数据备份'),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: AppTheme.logoCard(radius: AppTheme.radius),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '导出收藏、我的菜谱、本周菜单、搜索浏览历史和打卡记录到一个文件，'
                    '方便换机或重装前备份。',
                    style: TextStyle(color: AppTheme.muted, fontSize: 13, height: 1.5),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.coral,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: _busy ? null : _export,
                      icon: const Icon(Icons.upload_rounded),
                      label: Text(_busy ? '处理中…' : '立即导出备份'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              '历史备份',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_backups.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('还没有导出过备份', style: TextStyle(color: AppTheme.muted)),
              )
            else
              ..._backups.map((f) => _BackupTile(
                    file: f,
                    busy: _busy,
                    onRestore: () => _restore(f),
                    onDelete: () => _delete(f),
                    onOpen: () => OpenFilex.open(f.path),
                  )),
          ],
        ),
      ),
    );
  }
}

class _BackupTile extends StatelessWidget {
  final File file;
  final bool busy;
  final VoidCallback onRestore;
  final VoidCallback onDelete;
  final VoidCallback onOpen;

  const _BackupTile({
    required this.file,
    required this.busy,
    required this.onRestore,
    required this.onDelete,
    required this.onOpen,
  });

  String get _name => file.path.split(Platform.pathSeparator).last;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: AppTheme.logoCard(radius: AppTheme.radiusSm),
      child: Row(
        children: [
          const Icon(Icons.description_rounded, color: AppTheme.coral),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                FutureBuilder<FileStat>(
                  future: file.stat(),
                  builder: (context, snap) {
                    final stat = snap.data;
                    if (stat == null) return const SizedBox.shrink();
                    final kb = (stat.size / 1024).toStringAsFixed(1);
                    final t = stat.modified;
                    final ts = '${t.year}-${t.month.toString().padLeft(2, '0')}-'
                        '${t.day.toString().padLeft(2, '0')} '
                        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                    return Text(
                      '$ts · $kb KB',
                      style: const TextStyle(color: AppTheme.muted, fontSize: 11),
                    );
                  },
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '用其他应用打开/分享',
            icon: const Icon(Icons.ios_share_rounded, size: 20, color: AppTheme.muted),
            onPressed: onOpen,
          ),
          IconButton(
            tooltip: '恢复',
            icon: const Icon(Icons.settings_backup_restore_rounded,
                size: 20, color: AppTheme.coral),
            onPressed: busy ? null : onRestore,
          ),
          IconButton(
            tooltip: '删除',
            icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Colors.redAccent),
            onPressed: busy ? null : onDelete,
          ),
        ],
      ),
    );
  }
}
