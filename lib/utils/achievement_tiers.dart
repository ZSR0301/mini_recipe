import 'package:flutter/material.dart';

/// 打卡次数 → 勋章档次。按单道菜的打卡次数计算，次数越多档次越高。
enum AchievementTier { bronze, silver, gold, diamond }

class AchievementTierInfo {
  final AchievementTier tier;
  final String label;
  final String emoji;
  final Color color;

  const AchievementTierInfo({
    required this.tier,
    required this.label,
    required this.emoji,
    required this.color,
  });
}

const _diamond = AchievementTierInfo(
  tier: AchievementTier.diamond,
  label: '大师',
  emoji: '💎',
  color: Color(0xFF4FC3F7),
);
const _gold = AchievementTierInfo(
  tier: AchievementTier.gold,
  label: '精通',
  emoji: '🥇',
  color: Color(0xFFFFC107),
);
const _silver = AchievementTierInfo(
  tier: AchievementTier.silver,
  label: '熟练',
  emoji: '🥈',
  color: Color(0xFFB0BEC5),
);
const _bronze = AchievementTierInfo(
  tier: AchievementTier.bronze,
  label: '入门',
  emoji: '🥉',
  color: Color(0xFFCD7F32),
);

/// 次数阈值：1次解锁入门，3次熟练，6次精通，11次大师。
const tierThresholds = <int>[1, 3, 6, 11];

/// 按打卡次数返回对应档次信息；0次返回 null（还没有勋章）。
AchievementTierInfo? tierForCount(int count) {
  if (count >= 11) return _diamond;
  if (count >= 6) return _gold;
  if (count >= 3) return _silver;
  if (count >= 1) return _bronze;
  return null;
}

/// 距离下一档还差几次（用于UI提示"再打卡N次升级"）；已经满级返回 null。
int? nextTierGap(int count) {
  for (final t in tierThresholds) {
    if (count < t) return t - count;
  }
  return null;
}
