import 'dart:io';

import 'package:flutter/material.dart';

import '../main.dart';
import '../theme/app_theme.dart';
import '../utils/achievement_tiers.dart';

/// 单道菜的打卡时间线：每次打卡的时间、照片、备注，可删除。
class CookLogTimelineScreen extends StatelessWidget {
  final String recipeId;
  final String recipeTitle;

  const CookLogTimelineScreen({
    super.key,
    required this.recipeId,
    required this.recipeTitle,
  });

  String _formatTime(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final store = CookLogScope.of(context);
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        elevation: 0,
        title: Text(recipeTitle),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final logs = store.logsFor(recipeId);
          final count = logs.length;
          final tier = tierForCount(count);
          final gap = nextTierGap(count);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                  boxShadow: AppTheme.softShadow(opacity: 0.08),
                ),
                child: Row(
                  children: [
                    Text(tier?.emoji ?? '⬜', style: const TextStyle(fontSize: 32)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${tier?.label ?? '未解锁'} · 已打卡 $count 次',
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          if (gap != null)
                            Text('再打卡$gap次升级下一档',
                                style: const TextStyle(
                                    fontSize: 12, color: AppTheme.muted))
                          else if (tier != null)
                            const Text('已经是最高档位啦',
                                style:
                                    TextStyle(fontSize: 12, color: AppTheme.muted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (logs.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Text('还没有打卡记录',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.muted)),
                )
              else
                for (final log in logs) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(AppTheme.radius),
                      border:
                          Border.all(color: AppTheme.purple.withValues(alpha: 0.10)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _formatTime(log.atMs),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                            ),
                            IconButton(
                              tooltip: '删除',
                              icon: const Icon(Icons.delete_outline,
                                  size: 20, color: AppTheme.muted),
                              onPressed: () => store.deleteCheckIn(log.id),
                            ),
                          ],
                        ),
                        if (log.note != null && log.note!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(log.note!, style: const TextStyle(fontSize: 13)),
                        ],
                        if (log.photoPaths.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 84,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: log.photoPaths.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, i) => ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.file(
                                  File(log.photoPaths[i]),
                                  width: 84,
                                  height: 84,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
            ],
          );
        },
      ),
    );
  }
}
