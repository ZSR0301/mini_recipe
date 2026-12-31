/// 一次"打卡"记录：某道菜在某个时间点被用户标记为"做过了"，
/// 可以附带若干张本地图片路径和一句心得备注。
/// 照片本身不存在这里，只存文件路径（CookLogStore 负责把图片复制到
/// 应用文档目录下再把路径写进来）。
class CookLog {
  final String id; // 'log_<timestamp>'
  final String recipeId;
  final String recipeTitle;
  final int atMs;
  final List<String> photoPaths; // 本地文件路径，不是网络URL
  final String? note;

  const CookLog({
    required this.id,
    required this.recipeId,
    required this.recipeTitle,
    required this.atMs,
    this.photoPaths = const [],
    this.note,
  });

  factory CookLog.fromJson(Map<String, dynamic> j) => CookLog(
        id: j['id'] as String,
        recipeId: j['recipeId'] as String,
        recipeTitle: j['recipeTitle'] as String? ?? '',
        atMs: j['atMs'] as int? ?? 0,
        photoPaths: (j['photoPaths'] as List<dynamic>? ?? const [])
            .map((e) => e as String)
            .toList(),
        note: j['note'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'recipeId': recipeId,
        'recipeTitle': recipeTitle,
        'atMs': atMs,
        'photoPaths': photoPaths,
        if (note != null) 'note': note,
      };
}
