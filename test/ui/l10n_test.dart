@TestOn('vm')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:html2apk/src/apk/signing_key.dart';
import 'package:html2apk/src/l10n.dart';
import 'package:html2apk/src/saved_apps.dart';
import 'package:html2apk/src/ui/generator_page.dart';

import 'fakes.dart';

void main() {
  late SigningKey key;
  setUpAll(() => key = SigningKey.generate());

  Future<(SharedPreferences, SavedAppsStore)> pumpPage(
    WidgetTester tester, {
    String? language,
  }) async {
    SharedPreferences.setMockInitialValues(
      language == null ? {} : {languagePrefKey: language},
    );
    final prefs = await SharedPreferences.getInstance();
    final store = SavedAppsStore(prefs);
    // Mirrors main.dart: L10n wraps MaterialApp so pushed routes and
    // dialogs see the chosen language too.
    await tester.pumpWidget(
      L10n(
        prefs: prefs,
        child: MaterialApp(
          home: GeneratorPage(
            actions: FakeActions(),
            savedApps: store,
            loadKey: () async => key,
            replaceKey: (_) async {},
          ),
        ),
      ),
    );
    return (prefs, store);
  }

  // The Generate button sits at the bottom of a scrolling form; the sliver
  // only builds it once it is scrolled into view. Drag the form's ListView
  // until the button exists (scrollUntilVisible cannot target it: the page
  // has two Scrollables, and a ListView is not itself a Scrollable).
  Future<void> scrollToGenerate(WidgetTester tester) async {
    for (
      var i = 0;
      i < 10 && find.byKey(const Key('generate')).evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump();
    }
  }

  testWidgets('Chinese preference renders Chinese UI', (tester) async {
    await pumpPage(tester, language: 'zh');
    // The preview reuses the app-name label as its title while the field
    // is empty, so type a name first to leave exactly one '应用名称'.
    await tester.enterText(find.byKey(const Key('name-field')), '测试应用');
    await tester.pump();
    // Check the top of the form before scrolling: the sliver unmounts it
    // once the Generate button is scrolled into view.
    expect(find.text('应用名称'), findsOneWidget);
    expect(find.text('网址'), findsOneWidget);
    expect(find.byTooltip('我的应用'), findsOneWidget);
    expect(find.byKey(const Key('language-menu')), findsOneWidget);
    await scrollToGenerate(tester);
    expect(find.text('生成'), findsOneWidget);
    expect(find.text('Generate'), findsNothing);
  });

  testWidgets('English preference renders English UI', (tester) async {
    await pumpPage(tester, language: 'en');
    // The preview reuses the app-name label as its title while the field
    // is empty, so type a name first to leave exactly one 'App name'.
    await tester.enterText(find.byKey(const Key('name-field')), 'Test App');
    await tester.pump();
    // Check the top of the form before scrolling: the sliver unmounts it
    // once the Generate button is scrolled into view.
    expect(find.text('App name'), findsOneWidget);
    expect(find.byKey(const Key('language-menu')), findsOneWidget);
    expect(find.text('生成'), findsNothing);
    await scrollToGenerate(tester);
    expect(find.text('Generate'), findsOneWidget);
  });

  testWidgets('language menu switches and persists the choice',
      (tester) async {
    final (prefs, _) = await pumpPage(tester, language: 'zh');
    await tester.tap(find.byKey(const Key('language-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    await scrollToGenerate(tester);
    expect(find.text('Generate'), findsOneWidget);
    expect(prefs.getString(languagePrefKey), 'en');

    await tester.tap(find.byKey(const Key('language-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('简体中文'));
    await tester.pumpAndSettle();
    await scrollToGenerate(tester);
    expect(find.text('生成'), findsOneWidget);
    expect(prefs.getString(languagePrefKey), 'zh');
  });

  test('every language has a translation for every sampled key', () {
    const keys = [
      'webKeyNotice',
      'appName',
      'generate',
      'cancel',
      'ok',
      'advancedSettings',
      'deleteApp',
      'noSavedApps',
      'switchLanguage',
      'urlEmpty',
      'imageNotSupported',
      'signingKey',
      'fullscreen',
    ];
    for (final language in AppLanguage.values) {
      final strings = AppStrings(language);
      for (final key in keys) {
        final text = strings.t(key);
        expect(text, isNotEmpty, reason: '$language/$key');
        expect(text, isNot(key), reason: '$language/$key missing');
      }
    }
  });

  test('fromCode and fromLocale map every language', () {
    for (final language in AppLanguage.values) {
      expect(AppLanguage.fromCode(language.name), language);
      expect(
        AppLanguage.fromLocale(Locale(language.name)),
        language,
      );
    }
    expect(AppLanguage.fromCode('xx'), AppLanguage.en);
    expect(AppLanguage.fromCode(null), AppLanguage.en);
    expect(
      AppLanguage.fromLocale(const Locale('xx')),
      AppLanguage.en,
    );
  });

  testWidgets('advanced settings follow the chosen language',
      (tester) async {
    await pumpPage(tester, language: 'zh');
    await tester.tap(find.byKey(const Key('advanced-settings')));
    await tester.pumpAndSettle();
    expect(find.text('屏幕方向'), findsOneWidget);
    expect(find.text('显示'), findsOneWidget);
    expect(find.text('Screen orientation'), findsNothing);
  });

  testWidgets('without a provider the UI falls back to the system locale',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      MaterialApp(
        home: GeneratorPage(
          actions: FakeActions(),
          savedApps: SavedAppsStore(prefs),
          loadKey: () async => key,
          replaceKey: (_) async {},
        ),
      ),
    );
    // The test environment reports an English locale.
    await scrollToGenerate(tester);
    expect(find.text('Generate'), findsOneWidget);
  });
}
