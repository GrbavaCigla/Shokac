// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../bluetooth/bluetooth.dart';
import '../headset/model.dart';
import '../state/band_store.dart';
import 'headset_page.dart';
import 'language_button.dart';
import 'translate.dart';

/// Gets from a cold start to a headset: permission, Bluetooth, pairing. With
/// one headset paired it opens right away.
class HomePage extends StatefulWidget {
  const HomePage({required this.bluetooth, required this.store, super.key});

  final Bluetooth bluetooth;
  final BandStore store;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final AppLifecycleListener _lifecycle;
  BluetoothStatus? _status;
  List<PairedHeadset> _headsets = const [];
  bool _permissionDenied = false;

  @override
  void initState() {
    super.initState();
    // Permission, Bluetooth and pairing can all change in the system settings.
    _lifecycle = AppLifecycleListener(onResume: _check);
    unawaited(_check());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final status = await widget.bluetooth.status();
    final headsets = status == BluetoothStatus.ready
        ? await widget.bluetooth.pairedHeadsets()
        : const <PairedHeadset>[];
    if (!mounted) return;
    setState(() {
      _status = status;
      _headsets = headsets;
    });
  }

  Future<void> _allow() async {
    final allowed = await widget.bluetooth.requestPermission();
    if (!mounted) return;
    setState(() => _permissionDenied = !allowed);
    await _check();
  }

  Future<void> _turnOn() async {
    await widget.bluetooth.turnOn();
    await _check();
  }

  HeadsetPage _page(PairedHeadset headset) => HeadsetPage(
    key: ValueKey(headset.address),
    headset: headset,
    bluetooth: widget.bluetooth,
    store: widget.store,
    onRetry: _check,
  );

  @override
  Widget build(BuildContext context) {
    final bluetooth = widget.bluetooth;
    return switch (_status) {
      null => const UnaScaffold(body: SizedBox.expand()),
      BluetoothStatus.unsupported => _Notice(
        icon: PhosphorIconsRegular.bluetoothSlash,
        title: context.tr('No Bluetooth'),
        description: context.tr(
          'This device has no Bluetooth, so it cannot reach a headset.',
        ),
      ),
      BluetoothStatus.noPermission => _Notice(
        icon: PhosphorIconsRegular.bluetooth,
        title: context.tr('Allow nearby devices'),
        description: _permissionDenied
            ? context.tr(
                'Without this permission Šokac cannot reach your headset. If '
                'Android no longer asks, allow it in the app settings.',
              )
            : context.tr(
                'Šokac needs this permission to talk to your headset. It is not '
                'used for anything else.',
              ),
        actions: [
          UnaButton(onPressed: _allow, child: Text(context.tr('Allow'))),
          if (_permissionDenied)
            UnaButton.outline(
              onPressed: bluetooth.openAppSettings,
              child: Text(context.tr('App settings')),
            ),
        ],
      ),
      BluetoothStatus.off => _Notice(
        icon: PhosphorIconsRegular.bluetoothSlash,
        title: context.tr('Bluetooth is off'),
        description: context.tr('Turn it on to reach your headset.'),
        actions: [
          UnaButton(onPressed: _turnOn, child: Text(context.tr('Turn on'))),
        ],
      ),
      BluetoothStatus.ready => switch (_headsets) {
        [] => _Notice(
          icon: PhosphorIconsRegular.headphones,
          title: context.tr('No Shokz headset paired'),
          description: context.tr(
            'Pair your headset in the Bluetooth settings, then come back '
            'here.',
          ),
          actions: [
            UnaButton(
              onPressed: bluetooth.openBluetoothSettings,
              child: Text(context.tr('Bluetooth settings')),
            ),
          ],
        ),
        [final headset] => _page(headset),
        _ => _HeadsetList(headsets: _headsets, pageFor: _page),
      },
    };
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.description,
    this.actions = const [],
  });

  final IconData icon;
  final String title;
  final String description;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => UnaScaffold(
    appBar: const UnaAppBar(title: Text('Šokac'), actions: [LanguageButton()]),
    body: Center(
      child: UnaPageContainer(
        alignment: Alignment.center,
        child: UnaEmpty(
          icon: PhosphorIcon(icon),
          title: Text(title),
          description: Text(description),
          actions: actions,
        ),
      ),
    ),
  );
}

class _HeadsetList extends StatelessWidget {
  const _HeadsetList({required this.headsets, required this.pageFor});

  final List<PairedHeadset> headsets;
  final HeadsetPage Function(PairedHeadset headset) pageFor;

  @override
  Widget build(BuildContext context) => UnaScaffold(
    appBar: const UnaAppBar(title: Text('Šokac'), actions: [LanguageButton()]),
    body: UnaPageContainer(
      scrollable: true,
      child: UnaListSection(
        header: Text(context.tr('Your headsets')),
        children: [
          for (final headset in headsets)
            UnaListTile(
              leading: const PhosphorIcon(PhosphorIconsRegular.headphones),
              title: Text(
                HeadsetModel.forName(headset.name).displayName(headset.name),
              ),
              showChevron: true,
              onTap: () => Navigator.of(context)
                  .push(UnaPageRoute<void>(builder: (_) => pageFor(headset))),
            ),
        ],
      ),
    ),
  );
}
