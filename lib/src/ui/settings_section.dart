// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../headset/model.dart';
import '../state/headset_controller.dart';
import 'run_change.dart';
import 'translate.dart';

/// The settings this model has and the headset answered for.
class SettingsSection extends StatelessWidget {
  const SettingsSection({
    required this.controller,
    required this.run,
    super.key,
  });

  final HeadsetController controller;
  final RunChange run;

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final setting in Setting.values)
        if (controller.setting(setting) case final value?)
          ?_row(context, setting, value),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return UnaListSection(header: Text(context.tr('Settings')), children: rows);
  }

  void _set(Setting setting, int value) =>
      unawaited(run(() => controller.setSetting(setting, value)));

  Widget? _row(
    BuildContext context,
    Setting setting,
    int value,
  ) => switch (setting) {
    Setting.language => _choice(setting, value, context.tr('Voice prompts'), [
      context.tr('English'),
      context.tr('Chinese'),
      context.tr('Japanese'),
      context.tr('Korean'),
    ]),
    Setting.noiseCancelling => _toggle(
      setting,
      value,
      context.tr('Noise cancelling'),
    ),
    // Nothing to set while noise cancelling is off.
    Setting.noiseCancellingLevel =>
      controller.setting(Setting.noiseCancelling) == 1
          ? _LevelRow(level: value, onChanged: (level) => _set(setting, level))
          : null,
    Setting.dolbyAtmos => _toggle(setting, value, context.tr('Dolby Atmos')),
    Setting.headTracking => _toggle(
      setting,
      value,
      context.tr('Head tracking'),
      subtitle: context.tr('Needs Dolby Atmos'),
      enabled: controller.setting(Setting.dolbyAtmos) == 1,
    ),
    Setting.wearingDetection => _toggle(
      setting,
      value,
      context.tr('Wearing detection'),
      subtitle: context.tr('Notices when you take the earbuds out'),
    ),
    Setting.mediaSource => _choice(setting, value, context.tr('Play from'), [
      context.tr('Bluetooth'),
      context.tr('MP3 player'),
    ]),
    Setting.mp3PlaybackMode => _choice(
      setting,
      value,
      context.tr('MP3 order'),
      [context.tr('Normal'), context.tr('Shuffle'), context.tr('Repeat')],
    ),
    Setting.controls => _choice(setting, value, context.tr('Buttons'), [
      context.tr('Hold for assistant, volume + and − for source'),
      context.tr('Hold for source, volume + and − for assistant'),
      context.tr('Both switch the source'),
      context.tr('Both call the assistant'),
    ], first: 1),
  };

  Widget _toggle(
    Setting setting,
    int value,
    String title, {
    String? subtitle,
    bool enabled = true,
  }) => UnaSwitchListTile(
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    enabled: enabled,
    value: value == 1,
    onChanged: (on) => _set(setting, on ? 1 : 0),
  );

  /// A row with one option per value, counting up from [first].
  Widget _choice(
    Setting setting,
    int value,
    String title,
    List<String> labels, {
    int first = 0,
  }) => _ChoiceRow(
    title: title,
    labels: labels,
    selected: value - first,
    onSelected: (index) => _set(setting, first + index),
  );
}

/// Shows the current choice, and all of them when tapped.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.title,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });

  final String title;
  final List<String> labels;

  /// May be out of range, if the headset reports something new.
  final int selected;
  final ValueChanged<int> onSelected;

  Future<void> _choose(BuildContext context) async {
    final index = await showUnaActionSheet<int>(
      context: context,
      title: Text(title),
      cancelLabel: Text(context.tr('Cancel')),
      actions: [
        for (final (index, label) in labels.indexed)
          UnaActionSheetAction(
            value: index,
            isDefault: index == selected,
            label: Text(label),
          ),
      ],
    );
    if (index != null && index != selected) onSelected(index);
  }

  @override
  Widget build(BuildContext context) => UnaListTile(
    title: Text(title),
    value: Text(labels.asMap()[selected] ?? context.tr('Unknown')),
    showChevron: true,
    onTap: () => unawaited(_choose(context)),
  );
}

class _LevelRow extends StatefulWidget {
  const _LevelRow({required this.level, required this.onChanged});

  final int level;
  final ValueChanged<int> onChanged;

  @override
  State<_LevelRow> createState() => _LevelRowState();
}

class _LevelRowState extends State<_LevelRow> {
  double? _dragged;

  @override
  Widget build(BuildContext context) => UnaListTile(
    title: ExcludeSemantics(child: Text(context.tr('Strength'))),
    subtitle: UnaSlider(
      semanticLabel: context.tr('Noise cancelling strength'),
      value: _dragged ?? widget.level.clamp(0, 100).toDouble(),
      min: 0,
      max: 100,
      onChanged: (level) => setState(() => _dragged = level),
      onChangeEnd: (level) {
        widget.onChanged(level.round());
        setState(() => _dragged = null);
      },
    ),
  );
}
