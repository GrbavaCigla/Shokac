// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../headset/model.dart';

/// A slider for the gain of one equalizer band. The line fills from zero in
/// the middle, up or down.
///
/// [UnaSlider] handles touch, keyboard and screen readers but is transparent:
/// it always fills from the minimum, and its thumb can't be drawn smaller than
/// the area that reacts to a finger.
class GainSlider extends StatelessWidget {
  const GainSlider({
    required this.gain,
    required this.semanticLabel,
    required this.onChanged,
    required this.onChangeEnd,
    super.key,
  });

  final int gain;
  final String semanticLabel;
  final ValueChanged<int> onChanged;
  final VoidCallback onChangeEnd;

  static const _touchHeight = 40.0;
  static const _touchRadius = 14.0;
  static const _clear = Color(0x00000000);

  static String label(num gain) =>
      gain > 0 ? '+${gain.round()}' : '${gain.round()}';

  @override
  Widget build(BuildContext context) {
    final colors = UnaTheme.of(context).colorScheme;
    return CustomPaint(
      painter: _GainPainter(
        gain: gain,
        rtl: Directionality.of(context) == TextDirection.rtl,
        line: colors.borderStrong,
        fill: colors.primary,
      ),
      child: UnaSlider(
        value: gain.toDouble(),
        min: minGain.toDouble(),
        max: maxGain.toDouble(),
        divisions: maxGain - minGain,
        showDivisionMarks: false,
        semanticLabel: semanticLabel,
        valueLabel: label,
        trackHeight: _touchHeight,
        thumbRadius: _touchRadius,
        thumbColor: _clear,
        thumbBorderColor: _clear,
        activeTrackColor: _clear,
        inactiveTrackColor: _clear,
        onChanged: (gain) => onChanged(gain.round()),
        onChangeEnd: (_) => onChangeEnd(),
      ),
    );
  }
}

class _GainPainter extends CustomPainter {
  const _GainPainter({
    required this.gain,
    required this.rtl,
    required this.line,
    required this.fill,
  });

  final int gain;
  final bool rtl;
  final Color line;
  final Color fill;

  static const _lineWidth = 3.0;
  static const _thumbRadius = 6.0;
  static const _zeroMarkHeight = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    // The thumb's centre stays this far from both ends, as in UnaSlider.
    const inset = GainSlider._touchRadius;
    final y = size.height / 2;
    Offset at(int gain) {
      final fraction = (gain - minGain) / (maxGain - minGain);
      final travel = (size.width - 2 * inset) * fraction;
      return Offset(rtl ? size.width - inset - travel : inset + travel, y);
    }

    final paint = Paint()
      ..strokeWidth = _lineWidth
      ..strokeCap = StrokeCap.round
      ..color = line;
    final zero = at(0);
    final thumb = at(gain.clamp(minGain, maxGain));
    canvas.drawLine(at(minGain), at(maxGain), paint);
    if (gain != 0) canvas.drawLine(zero, thumb, paint..color = fill);
    canvas.drawLine(
      zero.translate(0, -_zeroMarkHeight / 2),
      zero.translate(0, _zeroMarkHeight / 2),
      Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = gain == 0 ? line : fill,
    );
    canvas.drawCircle(thumb, _thumbRadius, Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_GainPainter old) =>
      old.gain != gain ||
      old.rtl != rtl ||
      old.line != line ||
      old.fill != fill;
}
