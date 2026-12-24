// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../headset/model.dart';
import '../state/headset_controller.dart';
import 'gain_slider.dart';
import 'messages.dart';
import 'run_change.dart';
import 'translate.dart';

class EqualizerCard extends StatelessWidget {
  const EqualizerCard({required this.controller, required this.run, super.key});

  final HeadsetController controller;
  final RunChange run;

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final preset = controller.equalizer?.preset;
    return UnaCard(
      title: Text(context.tr('Equalizer')),
      child: UnaColumn(
        gap: GapSize.lg,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          UnaChipGroup<Preset>(
            semanticLabel: context.tr('Preset'),
            value: preset,
            allowDeselection: false,
            onChanged: (preset) {
              if (preset == null) return;
              unawaited(run(() => controller.setPreset(preset)));
            },
            items: [
              for (final preset in controller.model.presets)
                UnaChipGroupItem(
                  value: preset,
                  label: Text(presetName(context, preset)),
                ),
            ],
          ),
          Text(
            preset == null
                ? context.tr('Pick a preset.')
                : presetDescription(context, preset),
            style: theme.textTheme.muted,
          ),
          if (preset == Preset.custom)
            _Bands(
              bands: controller.customBands,
              onChanged: (bands) =>
                  unawaited(run(() => controller.setCustomBands(bands))),
            ),
        ],
      ),
    );
  }
}

/// One slider per band. The headset gets the new gains when a slider is let
/// go, not at every step on the way.
class _Bands extends StatefulWidget {
  const _Bands({required this.bands, required this.onChanged});

  final List<int> bands;
  final ValueChanged<List<int>> onChanged;

  @override
  State<_Bands> createState() => _BandsState();
}

class _BandsState extends State<_Bands> {
  late List<int> _bands = widget.bands;

  @override
  void didUpdateWidget(_Bands oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.bands, widget.bands)) _bands = widget.bands;
  }

  void _set(int band, int gain) => setState(
    () => _bands = [
      for (final (index, old) in _bands.indexed) index == band ? gain : old,
    ],
  );

  void _commit() {
    if (!listEquals(_bands, widget.bands)) widget.onChanged(_bands);
  }

  /// The headset never says which frequencies the bands are.
  String _name(int band) => switch (band) {
    0 => context.tr('Low'),
    _ when band == _bands.length - 1 => context.tr('High'),
    _ => '${band + 1}',
  };

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    return UnaColumn(
      gap: GapSize.none,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, gain) in _bands.indexed)
          UnaRow(
            gap: GapSize.md,
            children: [
              SizedBox(
                width: 36,
                child: ExcludeSemantics(
                  child: Text(_name(index), style: theme.textTheme.muted),
                ),
              ),
              Expanded(
                child: GainSlider(
                  key: ValueKey('band $index'),
                  semanticLabel: context.tr('Band {band} of {count}', {
                    'band': index + 1,
                    'count': _bands.length,
                  }),
                  gain: gain,
                  onChanged: (gain) => _set(index, gain),
                  onChangeEnd: _commit,
                ),
              ),
              SizedBox(
                width: 28,
                child: ExcludeSemantics(
                  child: Text(
                    GainSlider.label(gain),
                    textAlign: TextAlign.end,
                    style: theme.textTheme.small,
                  ),
                ),
              ),
            ],
          ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: UnaButton.ghost(
            onPressed: _bands.every((gain) => gain == 0)
                ? null
                : () => widget.onChanged(List.filled(_bands.length, 0)),
            child: Text(context.tr('Reset')),
          ),
        ),
      ],
    );
  }
}
