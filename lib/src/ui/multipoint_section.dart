// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../headset/client.dart';
import '../state/headset_controller.dart';
import 'run_change.dart';
import 'translate.dart';

/// Multipoint, and the phones and computers the headset is paired with.
class MultipointSection extends StatelessWidget {
  const MultipointSection({
    required this.controller,
    required this.run,
    super.key,
  });

  final HeadsetController controller;
  final RunChange run;

  Future<void> _toggle(BuildContext context, bool on) async {
    if (on) return run(controller.multipointOn);
    final keep = controller.thisPhone ?? await _askWhichToKeep(context);
    if (keep == null) return;
    await run(() => controller.multipointOff(keep: keep));
  }

  Future<RememberedDevice?> _askWhichToKeep(BuildContext context) =>
      showUnaActionSheet<RememberedDevice>(
        context: context,
        title: Text(context.tr('Which device stays connected?')),
        cancelLabel: Text(context.tr('Cancel')),
        message: Text(
          context.tr('Without multipoint the headset keeps only one.'),
        ),
        actions: [
          for (final device in controller.devices)
            if (device.connected)
              UnaActionSheetAction(value: device, label: Text(device.name)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final multipoint = controller.multipoint ?? false;
    final thisPhone = controller.thisPhone;
    return UnaListSection(
      header: Text(context.tr('Paired with this headset')),
      children: [
        UnaSwitchListTile(
          title: Text(context.tr('Multipoint')),
          subtitle: Text(context.tr('Stay connected to two devices at once')),
          value: multipoint,
          onChanged: (on) => unawaited(_toggle(context, on)),
        ),
        for (final device in controller.devices)
          _device(
            context,
            device,
            isThisPhone: device == thisPhone,
            canChange: multipoint && device != thisPhone,
          ),
      ],
    );
  }

  /// Another device gets a switch to connect or disconnect it. This phone
  /// doesn't: turning it off would cut the app's own connection.
  Widget _device(
    BuildContext context,
    RememberedDevice device, {
    required bool isThisPhone,
    required bool canChange,
  }) {
    final title = Text(device.name.isEmpty ? device.address : device.name);
    final subtitle = Text(
      isThisPhone
          ? context.tr('This phone')
          : device.connected
          ? context.tr('Connected')
          : context.tr('Not connected'),
    );
    if (!canChange) return UnaListTile(title: title, subtitle: subtitle);
    return UnaSwitchListTile(
      title: title,
      subtitle: subtitle,
      value: device.connected,
      onChanged: (connect) => unawaited(
        run(
          () => connect
              ? controller.connectDevice(device)
              : controller.disconnectDevice(device),
        ),
      ),
    );
  }
}
