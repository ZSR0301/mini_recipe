import 'package:flutter/material.dart';

import '../main.dart';
import '../models/recipe.dart';
import '../services/recipe_repository.dart';
import '../theme/app_theme.dart';
import '../utils/recipe_parser.dart';

/// 让用户手动添加一道自己的菜谱，保存后和内置 HowToCook 数据一起展示/搜索。
/// 传入 [existing] 则进入编辑模式：预填数据，保存时覆盖原菜谱（同 id）。
///
/// 原料 / 操作步骤用结构化的一行一项表单填写（而不是让用户自己写 Markdown），
/// 保存时再拼成和内置菜谱一致的 Markdown（`## 原料` + `## 操作`），
/// 这样详情页的 Tab 识别、按食材搜索、份量缩放等逻辑都能直接复用。
class AddRecipeScreen extends StatefulWidget {
  final Recipe? existing;
  const AddRecipeScreen({super.key, this.existing});

  @override
  State<AddRecipeScreen> createState() => _AddRecipeScreenState();
}

class _AddRecipeScreenState extends State<AddRecipeScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  final List<TextEditingController> _ingredientControllers = [];
  final List<TextEditingController> _stepControllers = [];
  String? _categoryId;
  String? _categoryName;
  int _difficulty = 2;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    if (existing != null && existing.categoryId != kUserRecipeCategoryId) {
      _categoryId = existing.categoryId;
      _categoryName = existing.categoryName;
    }
    _difficulty = existing?.difficulty ?? 2;

    final ingredients = <String>[];
    final steps = <String>[];
    if (existing != null && existing.markdown.trim().isNotEmpty) {
      final parsed = parseRecipeMarkdown(existing.markdown);
      for (final s in parsed.sections) {
        if (s.title.contains('原料') || s.title.contains('用料')) {
          ingredients.addAll(s.items);
        } else if (s.isSteps) {
          steps.addAll(s.items);
        }
      }
    }
    for (final i in ingredients) {
      _ingredientControllers.add(TextEditingController(text: i));
    }
    for (final s in steps) {
      _stepControllers.add(TextEditingController(text: s));
    }
    if (_ingredientControllers.isEmpty) {
      _ingredientControllers.add(TextEditingController());
    }
    if (_stepControllers.isEmpty) {
      _stepControllers.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    for (final c in _ingredientControllers) {
      c.dispose();
    }
    for (final c in _stepControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _addIngredient() {
    setState(() => _ingredientControllers.add(TextEditingController()));
  }

  void _removeIngredient(int i) {
    setState(() {
      final c = _ingredientControllers.removeAt(i);
      c.dispose();
      if (_ingredientControllers.isEmpty) {
        _ingredientControllers.add(TextEditingController());
      }
    });
  }

  void _addStep() {
    setState(() => _stepControllers.add(TextEditingController()));
  }

  void _removeStep(int i) {
    setState(() {
      final c = _stepControllers.removeAt(i);
      c.dispose();
      if (_stepControllers.isEmpty) {
        _stepControllers.add(TextEditingController());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final categories = RecipeRepository.instance.db?.categories ?? const [];
    final isEditing = widget.existing != null;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.bg,
        elevation: 0,
        title: Text(isEditing ? '编辑我的菜谱' : '添加我的菜谱'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: '菜名',
                hintText: '例如：番茄炒蛋',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? '请输入菜名' : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _categoryId,
              decoration: const InputDecoration(
                labelText: '归类到已有分类（可选）',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(value: null, child: Text('不选 · 放进"我的菜谱"')),
                ...categories.map(
                  (c) => DropdownMenuItem(value: c.id, child: Text(c.name)),
                ),
              ],
              onChanged: (v) {
                setState(() {
                  _categoryId = v;
                  _categoryName = categories
                      .where((c) => c.id == v)
                      .map((c) => c.name)
                      .firstOrNull;
                });
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text('难度：', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 8),
                ...List.generate(5, (i) {
                  final level = i + 1;
                  return IconButton(
                    icon: Icon(
                      level <= _difficulty ? Icons.star_rounded : Icons.star_border_rounded,
                      color: AppTheme.coral,
                    ),
                    onPressed: () => setState(() => _difficulty = level),
                  );
                }),
              ],
            ),
            const SizedBox(height: 8),
            const _SectionLabel(text: '原料'),
            for (var i = 0; i < _ingredientControllers.length; i++)
              _ListItemField(
                key: ValueKey('ing_$i'),
                controller: _ingredientControllers[i],
                hintText: '例如：鸡蛋 2 个',
                onRemove: _ingredientControllers.length > 1
                    ? () => _removeIngredient(i)
                    : null,
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _addIngredient,
                icon: const Icon(Icons.add_rounded, color: AppTheme.coral),
                label: const Text('添加一行原料', style: TextStyle(color: AppTheme.coral)),
              ),
            ),
            const SizedBox(height: 12),
            const _SectionLabel(text: '操作步骤'),
            for (var i = 0; i < _stepControllers.length; i++)
              _ListItemField(
                key: ValueKey('step_$i'),
                controller: _stepControllers[i],
                hintText: '例如：热锅倒油，下鸡蛋炒散',
                leading: '${i + 1}.',
                onRemove: _stepControllers.length > 1 ? () => _removeStep(i) : null,
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _addStep,
                icon: const Icon(Icons.add_rounded, color: AppTheme.coral),
                label: const Text('添加一步', style: TextStyle(color: AppTheme.coral)),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.coral,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(_saving ? '保存中…' : '保存'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final ingredients = _ingredientControllers
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    final steps = _stepControllers
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    if (ingredients.isEmpty || steps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请至少填写一条原料和一个步骤')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final id = widget.existing?.id ??
          'user_${DateTime.now().millisecondsSinceEpoch}';
      final buf = StringBuffer()..writeln('## 原料');
      for (final i in ingredients) {
        buf.writeln('- $i');
      }
      buf.writeln();
      buf.writeln('## 操作');
      for (var i = 0; i < steps.length; i++) {
        buf.writeln('${i + 1}. ${steps[i]}');
      }

      final recipe = Recipe(
        id: id,
        title: _titleController.text.trim(),
        categoryId: _categoryId ?? kUserRecipeCategoryId,
        categoryName: _categoryName ?? kUserRecipeCategoryName,
        path: '',
        difficulty: _difficulty,
        markdown: buf.toString().trim(),
      );

      final store = UserRecipeScope.of(context);
      await store.add(recipe);
      // store.add() 内部 notifyListeners() 会同步触发 main.dart 里注册的监听
      // （store.addListener(...) → RecipeRepository.setUserRecipes），这里不需要
      // 再手动调用一次，避免重复。

      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('保存失败，请重试，若持续失败请检查设备存储空间')),
        );
      }
    }
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, top: 4),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
      ),
    );
  }
}

class _ListItemField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final String? leading;
  final VoidCallback? onRemove;

  const _ListItemField({
    super.key,
    required this.controller,
    required this.hintText,
    this.leading,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (leading != null) ...[
            SizedBox(
              width: 28,
              child: Text(
                leading!,
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.muted),
              ),
            ),
          ],
          Expanded(
            child: TextFormField(
              controller: controller,
              decoration: InputDecoration(
                hintText: hintText,
                isDense: true,
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),
          IconButton(
            tooltip: '删除这一行',
            icon: const Icon(Icons.remove_circle_outline, size: 20),
            color: onRemove == null ? null : AppTheme.muted,
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
