import 'package:ferrolog/app_about.dart';
import 'package:ferrolog/language.dart';
import 'package:ferrolog/main.dart' as app;
import 'package:ferrolog/settings.dart';
import 'package:ferrolog/model.dart';
import 'package:ferrolog/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Unreadable version does not hide licenses or sources', (
    tester,
  ) async {
    language.value = const Locale('en');
    addTearDown(() => language.value = null);
    PackageInfo.setMockInitialValues(
      appName: 'FerroLog',
      packageName: 'de.ferrolog',
      version: '',
      buildNumber: '',
      buildSignature: '',
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: AppAbout())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.byTooltip('Copy version'), findsNothing);
    expect(find.text('Open-source licenses'), findsOneWidget);
    expect(find.text('Data & artwork sources'), findsOneWidget);
  });

  testWidgets('Settings show the installed build and all attribution routes', (
    tester,
  ) async {
    language.value = const Locale('de');
    addTearDown(() => language.value = null);
    SharedPreferences.setMockInitialValues({});
    app.prefs = await SharedPreferences.getInstance();
    app.sync = GitHubSync(app.prefs);
    app.store = Store(app.prefs); // the data section asks whether a training runs
    PackageInfo.setMockInitialValues(
      appName: 'FerroLog',
      packageName: 'de.ferrolog',
      version: '2.7.4',
      buildNumber: '105',
      buildSignature: '',
    );
    String? copied;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SyncSettings())),
    );
    final version = find.text('2.7.4 (Build 105)');
    await tester.scrollUntilVisible(find.text('Über FerroLog'), 400);
    await tester.pumpAndSettle();
    expect(version, findsOneWidget);
    await tester.tap(version);
    await tester.pumpAndSettle();
    expect(copied, 'FerroLog 2.7.4 (Build 105)');
    expect(find.text('Version kopiert'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    final licenses = find.text('Open-Source-Lizenzen');
    await tester.ensureVisible(licenses);
    await tester.tap(licenses);
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final sources = find.text('Daten- & Grafikquellen');
    await tester.ensureVisible(sources);
    await tester.tap(sources);
    await tester.pumpAndSettle();
    expect(find.text('wger.de'), findsOneWidget);
    expect(find.text('free-exercise-db'), findsOneWidget);
    expect(find.text('react-native-body-highlighter'), findsOneWidget);
    expect(find.textContaining('CC BY-SA'), findsOneWidget);
    expect(find.textContaining('ELABBASSI Hicham'), findsOneWidget);
  });
}
