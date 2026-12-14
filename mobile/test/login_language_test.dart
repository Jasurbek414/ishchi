// The login screen has a language switcher (the profile's language settings are not reachable before
// signing in). Opens the real screen, picks a language and checks the text and the saved choice change.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ishchi/l10n/gen/app_localizations.dart';
import 'package:ishchi/models/region.dart';
import 'package:ishchi/screens/auth/login_screen.dart';
import 'package:ishchi/screens/auth/register_screen.dart';
import 'package:ishchi/state/core_providers.dart';
import 'package:ishchi/state/locale_provider.dart';
import 'package:ishchi/state/location_providers.dart';
import 'package:ishchi/widgets/language_switcher.dart';

class _App extends ConsumerWidget {
  const _App();
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
        locale: ref.watch(localeProvider).locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const LoginScreen(),
      );
}

void main() {
  testWidgets('login screen: switcher is there, offers four languages, switching changes the text and is saved', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const _App(),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    List<String> visibleTexts() => [
          for (final w in tester.widgetList<Text>(find.descendant(of: find.byType(LoginScreen), matching: find.byType(Text))))
            if ((w.data ?? w.textSpan?.toPlainText() ?? '').trim().isNotEmpty) (w.data ?? w.textSpan!.toPlainText())
        ];
    final uz = visibleTexts();
    // ignore: avoid_print
    print('LOGIN (Uzbek) visible texts: $uz');
    expect(uz.where((t) => t.contains("''")), isEmpty, reason: 'doubled apostrophe on the login page: ${uz.where((t) => t.contains("''"))}');
    // ignore: avoid_print
    print('LOGIN apostrophes shown (Uzbek): ${uz.where((t) => t.contains("'")).toList()}');

    expect(find.byType(LanguageSwitcher), findsOneWidget, reason: 'no language switcher on the login screen');
    final before = (tester.widget<Text>(find.byWidgetPredicate((w) => w is Text && w.style?.fontSize == 26)).data);
    // ignore: avoid_print
    print('LOGIN title before: "$before"');

    await tester.tap(find.byType(LanguageSwitcher));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    for (final name in ["O'zbekcha", 'Ўзбекча', 'Русский', 'English']) {
      expect(find.text(name), findsWidgets, reason: 'language "$name" missing from the picker');
    }

    await tester.tap(find.text('Русский'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final after = tester.widget<Text>(find.byWidgetPredicate((w) => w is Text && w.style?.fontSize == 26)).data;
    // ignore: avoid_print
    print('LOGIN title after choosing Русский: "$after"');
    expect(after, isNot(before), reason: 'the screen text did not change after picking a language');
    expect(prefs.getString('app_language'), 'russian', reason: 'the choice was not saved');
  });

  testWidgets('register screen: fits viewport without scroll, shows roomy fields and inline district picker', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    // Standard 392.7 x 800dp Android screen
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        regionsProvider.overrideWith((ref) async => [Region(id: 1, name: 'Namangan viloyati')]),
        districtsProvider(1).overrideWith((ref) async => [District(id: 10, name: 'Namangan tumani', regionId: 1)]),
      ],
      child: const MaterialApp(
        locale: Locale('uz'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: RegisterScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text("Ro'yxatdan o'tish"), findsAtLeastNWidgets(2));
    expect(find.text('Usta, mutaxassis, ijrochi'), findsOneWidget);
    expect(find.text('Buyurtmachi, kompaniya'), findsOneWidget);

    final scrollableState = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scrollableState.position.maxScrollExtent, 0.0, reason: 'RegisterScreen must fit in viewport without scrolling');

    await tester.tap(find.text('Buyurtmachi, kompaniya'));
    await tester.pump();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(2), '+998 90 123 45 67');
    await tester.pump();
    expect(find.byIcon(Icons.check_circle_outline_rounded), findsOneWidget);

    await tester.enterText(fields.at(3), 'StrongPass1!');
    await tester.pump();
    expect(find.text('Kuchli parol'), findsOneWidget);

    // Select a region and confirm District appears inline without introducing page scroll
    await tester.tap(find.byType(DropdownButtonFormField<int>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Namangan viloyati').last);
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<int>), findsNWidgets(2));
    expect(scrollableState.position.maxScrollExtent, 0.0, reason: 'Selecting region should not introduce page scroll');
  });
}
