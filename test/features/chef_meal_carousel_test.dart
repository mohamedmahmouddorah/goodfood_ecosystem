import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goodfood_ecosystem/core/localization/goodfood_localizations.dart';
import 'package:goodfood_ecosystem/features/chef_bot/chef_meal_carousel.dart';
import 'package:goodfood_ecosystem/features/menu/data/models/meal_model.dart';
import 'package:goodfood_ecosystem/features/menu/presentation/widgets/meal_image.dart';

const _first = MealModel(
  id: 'first',
  name: 'Garden Burger with a very long name that should wrap to two lines',
  description: '   N/A   ',
  category: MealCategory.burgers,
  price: 110.25,
  customizationConfigured: true,
  imageUrl: '',
  ratingAverage: 4.8,
  ratingCount: 12,
);
final _second = _first.copyWith(
  id: 'second',
  name: 'Spicy Burger',
  price: 150,
  description: 'Roasted peppers and spicy sauce',
);
final _third = _first.copyWith(id: 'third', name: 'Cheese Burger', price: 170);
const _scrollKey = PageStorageKey<String>('recommendations');

Future<void> _mount(
  WidgetTester tester, {
  required List<MealModel> meals,
  required ValueChanged<MealModel> onAdd,
  Locale locale = const Locale('en'),
  bool dark = false,
  bool cached = false,
  double width = 320,
  double textScale = 1,
  ValueNotifier<bool>? enabled,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 700);
  addTearDown(tester.view.reset);
  Widget body(bool canAdd) => ChefMealCarousel(
    scrollKey: _scrollKey,
    meals: meals,
    cached: cached,
    accent: dark ? const Color(0xFF8BE5BB) : const Color(0xFF17684E),
    onAdd: canAdd ? onAdd : null,
    onDetails: (_) {},
  );
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: GoodFoodLocalizations.supportedLocales,
      localizationsDelegates: const [
        GoodFoodLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: dark
          ? ThemeData.dark(useMaterial3: true)
          : ThemeData.light(useMaterial3: true),
      home: Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (enabled == null)
                  body(true)
                else
                  ValueListenableBuilder(
                    valueListenable: enabled,
                    builder: (_, value, _) => body(value),
                  ),
                const SizedBox(height: 800),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _horizontal => find.descendant(
  of: find.byKey(_scrollKey),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable &&
        axisDirectionToAxis(widget.axisDirection) == Axis.horizontal,
  ),
);

void main() {
  testWidgets(
    'single compact card preserves data and uses thumbnail fallback',
    (tester) async {
      final added = <MealModel>[];
      await _mount(
        tester,
        meals: [_first],
        onAdd: added.add,
        textScale: 1.6,
        cached: true,
      );
      final image = find.byType(MealImage);
      expect(tester.getSize(image), const Size(80, 80));
      expect(find.byIcon(Icons.restaurant), findsOneWidget);
      expect(tester.widget<Text>(find.text(_first.name)).maxLines, 2);
      expect(find.text('110.25'), findsOneWidget);
      expect(
        find.textContaining('4.8 (12)', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('N/A'), findsNothing);
      expect(find.text('Unconfirmed'), findsOneWidget);
      expect(_horizontal, findsNothing);
      expect(
        tester.getSize(find.byType(ChefMealCarousel)).height,
        lessThan(265),
      );
      await tester.tap(find.text('Add to Cart'));
      expect(added.single, same(_first));
      expect(tester.takeException(), isNull);
    },
  );

  for (final language in ['en', 'ar']) {
    testWidgets(
      'three recommendations swipe in $language and keep position on rebuild',
      (tester) async {
        final enabled = ValueNotifier(true);
        addTearDown(enabled.dispose);
        final added = <MealModel>[];
        final rtl = language == 'ar';
        await _mount(
          tester,
          meals: [_first, _second, _third],
          onAdd: added.add,
          locale: Locale(language),
          dark: rtl,
          enabled: enabled,
        );
        final position = tester.state<ScrollableState>(_horizontal).position;
        final viewport = tester.getRect(find.byKey(_scrollKey));
        final first = tester.getRect(find.text(_first.name));
        final second = tester.getRect(find.text(_second.name));
        expect(first.center.dy, lessThan(viewport.bottom));
        expect(
          rtl ? second.right : second.left,
          rtl ? lessThan(first.left) : greaterThan(first.right),
        );
        expect(position.maxScrollExtent, greaterThan(0));
        final gesture = await tester.startGesture(
          tester.getCenter(
            find.text(rtl ? 'أضف إلى السلة' : 'Add to Cart').first,
          ),
          kind: PointerDeviceKind.touch,
        );
        await gesture.moveBy(Offset(rtl ? 28 : -28, 0));
        await tester.pump(const Duration(milliseconds: 20));
        await gesture.moveBy(Offset(rtl ? 112 : -112, 0));
        await tester.pump(const Duration(milliseconds: 180));
        await gesture.up();
        await tester.pumpAndSettle();
        final offset = position.pixels;
        expect(offset, greaterThan(0));
        enabled.value = false;
        await tester.pumpAndSettle();
        expect(
          tester.state<ScrollableState>(_horizontal).position.pixels,
          closeTo(offset, .01),
        );
        expect(added, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'desktop mouse drag and horizontal wheel work with a vertical chat scroll',
    (tester) async {
      final added = <MealModel>[];
      await _mount(
        tester,
        meals: [_first, _second],
        onAdd: added.add,
        width: 500,
        dark: true,
      );
      final viewport = tester.getRect(find.byKey(_scrollKey));
      final position = tester.state<ScrollableState>(_horizontal).position;
      final mouse = await tester.startGesture(
        viewport.center,
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveBy(const Offset(-70, 0));
      await tester.pump(const Duration(milliseconds: 200));
      await mouse.up();
      await tester.pumpAndSettle();
      final afterDrag = position.pixels;
      expect(afterDrag, greaterThan(0));
      position.jumpTo(0);
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: viewport.center,
          kind: PointerDeviceKind.mouse,
          scrollDelta: const Offset(64, 0),
        ),
      );
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0));
      final vertical = find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable &&
            axisDirectionToAxis(widget.axisDirection) == Axis.vertical,
      );
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: viewport.center,
          kind: PointerDeviceKind.mouse,
          scrollDelta: const Offset(0, 75),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(vertical).position.pixels,
        greaterThan(0),
      );
      expect(added, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}
