# mini_recipe

一个基于 Flutter 开发的菜谱 App（Android 优先）。

## 功能

- 浏览内置菜谱（按分类查看，支持份量换算）
- 手动添加「我的菜谱」（结构化录入食材、步骤）
- 按食材查找菜谱（多选常见食材，AND 匹配）
- 每周菜单规划
- 根据菜单自动生成购物清单
- 本地数据导出备份 / 恢复（收藏、我的菜谱、菜单规划、历史记录、打卡记录）
- App 内检查更新（基于 GitHub Releases）

## 致谢与引用

本项目基于 [lixiangyong9131/HowToCook-mobile](https://github.com/lixiangyong9131/HowToCook-mobile) 二次开发，在其基础上新增了「手动添加菜谱」「按食材查找」「每周菜单规划」「购物清单生成」「数据导出备份」等功能。

其内置菜谱数据最初来源于 [Anduin2017/HowToCook](https://github.com/Anduin2017/HowToCook)（程序员做饭指南）。

感谢以上项目作者的开源贡献。

## 技术栈

- Flutter / Dart
- 本地持久化：`shared_preferences`

## 说明

这是一个个人学习 / 自用项目，持续迭代中。
