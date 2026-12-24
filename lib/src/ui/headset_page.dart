// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../bluetooth/bluetooth.dart';
import '../headset/client.dart';
import '../state/band_store.dart';
import '../state/headset_controller.dart';
import 'about_section.dart';
import 'equalizer_card.dart';
import 'language_button.dart';
import 'messages.dart';
import 'multipoint_section.dart';
import 'run_change.dart';
import 'settings_section.dart';
import 'status_card.dart';
import 'translate.dart';

/// Everything about one headset. Connects when it opens and hangs up when it
/// closes.
class HeadsetPage extends StatefulWidget {
  const HeadsetPage({
    required this.headset,
    required this.bluetooth,
    required this.store,
    required this.onRetry,
    super.key,
  });

  final PairedHeadset headset;
  final Bluetooth bluetooth;
  final BandStore store;

  /// Called along with every new attempt to connect, as Bluetooth itself may
  /// be the problem.
  final VoidCallback onRetry;

  @override
  State<HeadsetPage> createState() => _HeadsetPageState();
}

class _HeadsetPageState extends State<HeadsetPage> {
  late final AppLifecycleListener _lifecycle;
  late final HeadsetController _controller;

  /// Runs only while the app is on screen.
  Timer? _playbackTimer;

  @override
  void initState() {
    super.initState();
    _controller = HeadsetController(
      headset: widget.headset,
      bluetooth: widget.bluetooth,
      store: widget.store,
    );
    // The headset does not report battery changes, and settings may have been
    // changed from elsewhere.
    _lifecycle = AppLifecycleListener(
      onShow: _watchPlayback,
      onHide: () => _playbackTimer?.cancel(),
      onResume: () => unawaited(
        _controller.status == LinkStatus.connected
            ? _controller.refresh()
            : _controller.connect(),
      ),
    );
    _watchPlayback();
    unawaited(_controller.connect());
  }

  void _watchPlayback() {
    _playbackTimer?.cancel();
    _playbackTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => unawaited(_controller.refreshPlayback()),
    );
  }

  @override
  void dispose() {
    _playbackTimer?.cancel();
    _lifecycle.dispose();
    _controller.dispose();
    super.dispose();
  }

  String get _name => _controller.model.displayName(widget.headset.name);

  void _retry() {
    widget.onRetry();
    unawaited(_controller.connect());
  }

  /// Runs a change and tells the user if it fails.
  Future<void> _run(Future<void> Function() change) async {
    try {
      await change();
    } on ConnectionClosedException {
      // The whole page says so.
    } on HeadsetException catch (error) {
      if (!mounted) return;
      UnaToaster.of(context).show(
        UnaToast(
          variant: UnaToastVariant.destructive,
          title: Text(context.tr('That did not work')),
          description: Text(errorMessage(context, error)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => UnaScaffold(
      appBar: UnaAppBar(
        title: const Text('Šokac'),
        actions: const [LanguageButton()],
      ),
      body: switch (_controller.status) {
        LinkStatus.connected => _Connected(controller: _controller, run: _run),
        LinkStatus.connecting => _Centered(
          child: UnaEmpty(
            icon: const UnaSpinner(),
            title: Text(
              context.tr('Connecting to {headset}', {'headset': _name}),
            ),
            description: Text(context.tr('This can take a few seconds.')),
          ),
        ),
        LinkStatus.disconnected => _Centered(
          child: UnaEmpty(
            icon: const PhosphorIcon(PhosphorIconsRegular.plugs),
            title: Text(
              context.tr('{headset} is not connected', {'headset': _name}),
            ),
            description: Text(errorMessage(context, _controller.error)),
            actions: [
              UnaButton(
                onPressed: _retry,
                child: Text(context.tr('Try again')),
              ),
            ],
          ),
        ),
      },
    ),
  );
}

class _Centered extends StatelessWidget {
  const _Centered({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: UnaPageContainer(alignment: Alignment.center, child: child),
  );
}

class _Connected extends StatelessWidget {
  const _Connected({required this.controller, required this.run});

  final HeadsetController controller;
  final RunChange run;

  @override
  Widget build(BuildContext context) => UnaRefreshIndicator(
    onRefresh: controller.refresh,
    child: SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: UnaPageContainer(
        maxWidth: 560,
        child: UnaColumn(
          gap: GapSize.xl,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StatusCard(controller: controller),
            if (!controller.model.tested)
              UnaAlert(
                variant: UnaAlertVariant.warning,
                title: Text(
                  controller.model.known
                      ? context.tr('Not tested on this model')
                      : context.tr('Unknown model'),
                ),
                description: Text(
                  controller.model.known
                      ? context.tr(
                          'The developer of Šokac has only tested the OpenRun '
                          'Pro 2. Some of these settings may not work on your '
                          'headset.',
                        )
                      : context.tr(
                          'Šokac does not know this headset, and its developer '
                          'has only tested the OpenRun Pro 2. Some of these '
                          'settings may do nothing on yours.',
                        ),
                ),
              ),
            if (controller.equalizer != null)
              EqualizerCard(controller: controller, run: run),
            SettingsSection(controller: controller, run: run),
            if (controller.multipoint != null)
              MultipointSection(controller: controller, run: run),
            AboutSection(firmware: controller.firmware),
          ],
        ),
      ),
    ),
  );
}
