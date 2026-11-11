import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:how_to_cook/models/recipe.dart';
import 'package:how_to_cook/widgets/stacked_category_cards.dart';

void main() {
  List<CategoryInfo> cats() => [
    for (var i = 0; i < 8; i++) CategoryInfo(id: 'c$i', name: '分类$i'),
  ];

  Map<String, int> countsOf(List<CategoryInfo> c) => {
    for (final x in c) x.id: 3,
  };

  testWidgets('folded orbit renders without a PageView', (tester) async {
    final list = cats();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StackedCategoryCards(
              categories: list,
              counts: countsOf(list),
              onOpen: (_) {},
              initiallyExpanded: false,
              showExpandButton: true,
              autoScroll: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PageView), findsNothing);
    expect(find.text('分类浏览'), findsOneWidget);
    expect(find.text('展开'), findsOneWidget);
    expect(find.textContaining('循环甩动'), findsNothing);
  });

  testWidgets('tap opens a category; horizontal drag does not', (tester) async {
    final list = cats();
    final opened = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StackedCategoryCards(
            categories: list,
            counts: countsOf(list),
            onOpen: (c) => opened.add(c.id),
            initiallyExpanded: false,
            showExpandButton: false,
            autoScroll: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('分类0'));
    await tester.pumpAndSettle();
    expect(opened, ['c0']);
    opened.clear();

    await tester.drag(find.text('分类0'), const Offset(-160, 0));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
  });

  testWidgets('expand shows every category in a vertical list', (tester) async {
    final list = cats();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StackedCategoryCards(
              categories: list,
              counts: countsOf(list),
              onOpen: (_) {},
              initiallyExpanded: false,
              showExpandButton: true,
              autoScroll: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('展开'));
    await tester.pumpAndSettle();

    expect(find.text('叠起'), findsOneWidget);
    for (var i = 0; i < list.length; i++) {
      expect(find.text('分类$i'), findsOneWidget);
    }
  });
}
