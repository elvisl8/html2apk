// Regression test for the blank-form bug (2026-12-01): main.dart set
// MaterialApp.locale + supportedLocales for 15 languages but forgot
// localizationsDelegates. MaterialApp then falls back to
// DefaultMaterialLocalizations, which is English-only, so in any other
// language TextField throws "No MaterialLocalizations found" and the
// form renders blank on every platform (web, Windows, ...).
// The existing page tests never caught it: they pump GeneratorPage
// directly inside a bare MaterialApp in English, never the real app
// wrapper in a non-English locale. This test pumps the real app in
// Chinese and asserts the whole form is there.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:html2apk/main.dart';

void main() {
  testWidgets('full app in Chinese shows the whole form', (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'zh'});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(Html2ApkApp(prefs: prefs));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('name-field')), findsOneWidget);
    expect(find.byKey(const Key('url-field')), findsOneWidget);
    expect(find.byKey(const Key('source-switch')), findsOneWidget);
    // The Generate button sits at the bottom of a scrolling form; the
    // sliver only builds it once it is scrolled into view. Drag the
    // form's ListView until the button exists.
    for (
      var i = 0;
      i < 10 && find.byKey(const Key('generate')).evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump();
    }
    expect(find.byKey(const Key('generate')), findsOneWidget);
    expect(find.byKey(const Key('package-tile')), findsOneWidget);
    expect(find.byKey(const Key('advanced-settings')), findsOneWidget);
  });
}
