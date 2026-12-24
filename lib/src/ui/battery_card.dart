// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../state/headset_controller.dart';
import 'theme.dart';

/// The battery, on the headset's own yellow to orange edge.
class BatteryCard extends StatelessWidget {
  const BatteryCard({required this.controller, super.key});

  final HeadsetController controller;

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final battery = controller.battery;
    final charges = [
      if (controller.model.earbuds) ...[
        if (battery != null && battery.length == 2) ...[
          ('Left', battery[0]),
          ('Right', battery[1]),
        ],
        if (controller.caseBattery case final percent?) ('Case', percent),
      ] else if (battery != null && battery.isNotEmpty)
        ('Battery', battery.first),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: Swatch.edge,
        borderRadius: theme.radii.xl2,
      ),
      child: UnaPadding.all(
        5,
        child: UnaRow(
          gap: GapSize.xl,
          children: [
            if (charges.isEmpty)
              const Expanded(child: _Charge(label: 'Battery', percent: null)),
            for (final (label, percent) in charges)
              Expanded(
                child: _Charge(label: label, percent: percent),
              ),
          ],
        ),
      ),
    );
  }
}

class _Charge extends StatelessWidget {
  const _Charge({required this.label, required this.percent});

  final String label;
  final int? percent;

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final percent = this.percent;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: theme.textTheme.small.copyWith(color: Swatch.ink)),
          Text(
            percent == null ? '–' : '$percent%',
            style: theme.textTheme.h1.copyWith(color: Swatch.ink),
          ),
          const Gap.sm(),
          ExcludeSemantics(
            child: UnaProgressBar(
              value: (percent ?? 0) / 100,
              color: Swatch.ink,
              trackColor: Swatch.ink.withValues(alpha: 0.18),
            ),
          ),
        ],
      ),
    );
  }
}
