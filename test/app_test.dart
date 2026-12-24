// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shokac/src/bluetooth/bluetooth.dart';
import 'package:shokac/src/demo/demo_bluetooth.dart';
import 'package:shokac/src/headset/model.dart';
import 'package:shokac/src/state/band_store.dart';
import 'package:shokac/src/state/language.dart';
import 'package:shokac/src/ui/app.dart';
import 'package:una/una.dart';

void main() {
  Future<void> open(
    WidgetTester tester,
    DemoBluetooth bluetooth, {
    double textScale = 1,
    AppLanguage? language,
    bool languageChoice = true,
  }) async {
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ShokacApp(
        bluetooth: bluetooth,
        store: MemoryBandStore(),
        language: languageChoice ? LanguageSetting(language) : null,
      ),
    );
    await settle(tester);
  }

  DemoBluetooth demo({List<String> names = const ['OpenRun Pro 2 by Shokz']}) =>
      DemoBluetooth(names: names, replyDelay: Duration.zero);

  testWidgets('opens the only headset and switches to Classic', (tester) async {
    final bluetooth = demo();
    await open(tester, bluetooth);
    expect(find.text('Šokac'), findsOneWidget);
    expect(find.text('OpenRun Pro 2'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);

    await tester.tap(find.text('Classic'));
    await settle(tester);
    expect(bluetooth.headset!.preset, Preset.classic.code);
    expect(find.textContaining('Bone conduction only'), findsOneWidget);
    expect(find.byType(UnaSlider), findsNothing);
  });

  testWidgets('follows volume and playback while open', (tester) async {
    final bluetooth = demo();
    await open(tester, bluetooth);
    expect(find.text('Playing · 2 devices connected'), findsOneWidget);
    expect(find.text('13/16'), findsOneWidget);

    bluetooth.headset!
      ..volume = 9
      ..playing = false;
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(find.textContaining('Paused'), findsOneWidget);
    expect(find.text('9/16'), findsOneWidget);
  });

  testWidgets('does not ask for playback in the background', (tester) async {
    final bluetooth = demo();
    await open(tester, bluetooth);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    final asked = bluetooth.headset!.received.length;
    await tester.pump(const Duration(seconds: 10));
    expect(bluetooth.headset!.received, hasLength(asked));
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
  });

  testWidgets('a custom band is sent when its slider is let go', (
    tester,
  ) async {
    final bluetooth = demo();
    await open(tester, bluetooth);
    await tester.tap(find.text('Custom'));
    await settle(tester);
    expect(find.byType(UnaSlider), findsNWidgets(5));

    final slider = find.byKey(const ValueKey('band 0'));
    final sent = bluetooth.headset!.received.length;
    final gesture = await tester.startGesture(tester.getCenter(slider));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.moveBy(const Offset(400, 0));
    await tester.pump();
    expect(bluetooth.headset!.received, hasLength(sent));
    await gesture.up();
    await settle(tester);
    expect(bluetooth.headset!.bands, [5, 0, 0, 0, 0]);
    expect(find.text('+5'), findsOneWidget);
  });

  testWidgets('a vertical swipe over a slider scrolls the page', (
    tester,
  ) async {
    final bluetooth = demo();
    await open(tester, bluetooth);
    await tester.tap(find.text('Custom'));
    await settle(tester);
    final slider = find.byKey(const ValueKey('band 2'));
    final before = tester.getTopLeft(slider);
    // On the track, beside the thumb: una's thumb takes hold on contact.
    await tester.dragFrom(
      tester.getCenter(slider) - const Offset(60, 0),
      const Offset(0, -200),
    );
    await settle(tester);
    expect(tester.getTopLeft(slider).dy, lessThan(before.dy - 100));
    expect(bluetooth.headset!.bands, [0, 0, 0, 0, 0]);
  });

  testWidgets('changes the voice prompt language', (tester) async {
    final bluetooth = demo();
    await open(tester, bluetooth);
    await tester.ensureVisible(find.text('Voice prompts'));
    await tester.tap(find.text('Voice prompts'));
    await settle(tester);
    await tester.tap(find.text('Japanese'));
    await settle(tester);
    expect(bluetooth.headset!.settings[Setting.language], 2);
    expect(find.text('Japanese'), findsOneWidget);
  });

  testWidgets('shows a value it does not know as unknown', (tester) async {
    // Button mappings count from 1, and the simulated headset starts at 0.
    await open(tester, demo(names: ['OpenSwim Pro by Shokz']));
    expect(tester.takeException(), isNull);
    expect(find.text('Unknown'), findsOneWidget);
  });

  testWidgets('says why it cannot connect', (tester) async {
    final bluetooth = demo()..reachable = false;
    await open(tester, bluetooth);
    expect(find.text('OpenRun Pro 2 is not connected'), findsOneWidget);
    bluetooth.reachable = true;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('80%'), findsOneWidget);
  });

  testWidgets('asks for permission, then connects', (tester) async {
    final bluetooth = demo()..current = BluetoothStatus.noPermission;
    await open(tester, bluetooth);
    await tester.tap(find.text('Allow'));
    await settle(tester);
    expect(find.text('80%'), findsOneWidget);
  });

  testWidgets('explains what to do with nothing paired', (tester) async {
    await open(tester, demo(names: []));
    expect(find.text('No Shokz headset paired'), findsOneWidget);
  });

  testWidgets('lists several headsets', (tester) async {
    await open(
      tester,
      demo(names: ['OpenRun Pro 2 by Shokz', 'OpenFit Pro by Shokz']),
    );
    await tester.tap(find.text('OpenFit Pro'));
    await settle(tester);
    expect(find.text('Case'), findsOneWidget);
    expect(find.text('Noise cancelling'), findsOneWidget);
  });

  for (final (name, warning) in [
    ('OpenRun Pro 2 by Shokz', null),
    ('OpenSwim Pro by Shokz', 'Not tested on this model'),
    ('OpenFit Pro by Shokz', 'Not tested on this model'),
    ('OpenMove by Shokz', 'Unknown model'),
  ]) {
    testWidgets('$name ${warning ?? 'has no warning'}', (tester) async {
      await open(tester, demo(names: [name]));
      expect(
        find.byType(UnaAlert),
        warning == null ? findsNothing : findsOneWidget,
      );
      if (warning != null) expect(find.text(warning), findsOneWidget);
    });
  }

  testWidgets('changes the language of the app', (tester) async {
    await open(tester, demo());
    await tester.tap(find.bySemanticsLabel('App language'));
    await settle(tester);
    await tester.tap(find.text('Srpski'));
    await settle(tester);
    expect(find.text('Ekvilajzer'), findsOneWidget);
    expect(find.textContaining('2 povezana uređaja'), findsOneWidget);
    expect(find.text('Equalizer'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Jezik aplikacije'));
    await settle(tester);
    expect(find.text('Otkaži'), findsOneWidget);
    await tester.tap(find.text('English'));
    await settle(tester);
    expect(find.text('Equalizer'), findsOneWidget);
  });

  testWidgets('stays in English without a language choice', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('sr', 'RS')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await open(tester, demo(), languageChoice: false);
    expect(find.text('Equalizer'), findsOneWidget);
    expect(find.bySemanticsLabel('App language'), findsNothing);
  });

  testWidgets('follows the language of the phone', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('sr', 'RS')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await open(tester, demo());
    expect(find.text('Ekvilajzer'), findsOneWidget);
  });

  for (final name in [
    'OpenRun Pro 2 by Shokz',
    'OpenSwim Pro by Shokz',
    'OpenFit Pro by Shokz',
  ]) {
    for (final language in AppLanguage.values) {
      testWidgets('$name fits with large text in ${language.name}', (
        tester,
      ) async {
        await open(
          tester,
          demo(names: [name]),
          textScale: 2,
          language: language,
        );
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -1500),
        );
        await settle(tester);
        expect(tester.takeException(), isNull);
      });
    }
  }
}

/// Not pumpAndSettle: that never returns while a spinner is on screen.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
