import 'dart:io';

import 'package:flutter/material.dart';

import '../main.dart';
import '../theme/app_theme.dart';
import '../utils/achievement_tiers.dart';
import 'cook_log_timeline_screen.dart';

/// "我的成就"：按菜谱分组展示打卡次数 + 当前勋章 + 最近一次打卡照片。
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = CookLogScope.of(context);
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        elevation: 0,
        title: const Text('我的成就'),
      ),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final ids = store.checkedRecipeIds;
          if (ids.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  '还没有打卡记录\n去菜谱详情页点"打卡"按钮，记录你做过的菜吧',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.muted),
                ),
              ),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.82,
            ),
            itemCount: ids.length,
            itemBuilder: (context, i) {
              final recipeId = ids[i];
              final logs = store.logsFor(recipeId);
              final count = logs.length;
              final tier = tierForCount(count);
              final latest = logs.first;
              final title = latest.recipeTitle;
              final thumbPath =
                  latest.photoPaths.isNotEmpty ? latest.photoPaths.first : null;

              return InkWell(
                borderRadius: BorderRadius.circular(AppTheme.radius),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => CookLogTimelineScreen(
                        recipeId: recipeId,
                        recipeTitle: title,
                      ),
                    ),
                  );
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppTheme.radius),
                    boxShadow: AppTheme.softShadow(opacity: 0.08),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: thumbPath != null
                            ? Image.file(File(thumbPath),
                                fit: BoxFit.cover, width: double.infinity)
                            : Container(
                                color: AppTheme.purple.withValues(alpha: 0.08),
                                alignment: Alignment.center,
                                child: Text(tier?.emoji ?? '🍳',
                                    style: const TextStyle(fontSize: 40)),
                              ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 14),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text(tier?.emoji ?? '⬜',
                                    style: const TextStyle(fontSize: 14)),
                                const SizedBox(width: 4),
                                Text(
                                  '${tier?.label ?? '未解锁'} · 打卡$count次',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.muted,
                                      fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
