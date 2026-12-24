// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../headset/client.dart';
import '../state/headset_controller.dart';
import 'theme.dart';
import 'translate.dart';

/// The headset and how it is doing, on its own yellow to orange edge.
class StatusCard extends StatelessWidget {
  const StatusCard({required this.controller, super.key});

  final HeadsetController controller;

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final connected = controller.devices.where((d) => d.connected).length;
    final status = [
      if (controller.playing case final playing?)
        playing ? context.tr('Playing') : context.tr('Paused'),
      if (connected > 0)
        context.trn(
          '{count} device connected',
          '{count} devices connected',
          connected,
        ),
    ];
    final gauges = _gauges(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: Swatch.edge,
        borderRadius: theme.radii.xl2,
      ),
      child: UnaPadding.all(
        5,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              controller.model.displayName(controller.headset.name),
              style: theme.textTheme.h1.copyWith(
                color: Swatch.ink,
                fontSize: 34,
                height: 1.1,
              ),
            ),
            if (status.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                status.join(' · '),
                style: theme.textTheme.p.copyWith(color: Swatch.ink),
              ),
            ],
            const SizedBox(height: 28),
            // Two in a row: earbuds have four.
            for (var i = 0; i < gauges.length; i += 2) ...[
              if (i > 0) const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(child: gauges[i]),
                  if (i + 1 < gauges.length) ...[
                    const SizedBox(width: 24),
                    Expanded(child: gauges[i + 1]),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _gauges(BuildContext context) {
    final battery = controller.battery;
    return [
      if (controller.model.earbuds) ...[
        if (battery != null && battery.length == 2) ...[
          _Gauge.percent(context.tr('Left'), battery[0]),
          _Gauge.percent(context.tr('Right'), battery[1]),
        ],
        if (controller.caseBattery case final percent?)
          _Gauge.percent(context.tr('Case'), percent),
      ] else
        _Gauge.percent(context.tr('Battery'), battery?.firstOrNull),
      if (controller.volume case final volume?)
        _Gauge(
          label: context.tr('Volume'),
          value: '$volume/$maxVolume',
          level: volume / maxVolume,
        ),
    ];
  }
}

/// A level with its name and value over a thin line.
class _Gauge extends StatelessWidget {
  const _Gauge({required this.label, required this.value, required this.level});

  const _Gauge.percent(this.label, int? percent)
    : value = percent == null ? '–' : '$percent%',
      level = (percent ?? 0) / 100;

  final String label;
  final String value;

  /// From 0 to 1.
  final double level;

  @override
  Widget build(BuildContext context) {
    final style = UnaTheme.of(context).textTheme.small
        .copyWith(color: Swatch.ink);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Under each other when large text leaves no room.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(label, style: style.copyWith(fontWeight: FontWeight.w400)),
              Text(value, style: style.copyWith(fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: UnaProgressBar(
              value: level.clamp(0, 1).toDouble(),
              height: 4,
              color: Swatch.ink,
              trackColor: Swatch.ink.withValues(alpha: 0.18),
            ),
          ),
        ],
      ),
    );
  }
}
