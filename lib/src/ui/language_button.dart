// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import '../state/language.dart';
import 'translate.dart';

/// Makes the language setting available to the screens below.
class LanguageScope extends InheritedNotifier<LanguageSetting> {
  const LanguageScope({
    required LanguageSetting? setting,
    required super.child,
    super.key,
  }) : super(notifier: setting);

  /// Null if the language can't be changed.
  static LanguageSetting? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanguageScope>()?.notifier;
}

/// Picks the language of the app. It sits in the bar of every screen, where it
/// can be found by its icon without reading the current language. It is not
/// there if the language can't be changed.
class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) {
    final setting = LanguageScope.maybeOf(context);
    if (setting == null) return const SizedBox.shrink();
    return UnaIconButton.ghost(
      icon: const PhosphorIcon(PhosphorIconsRegular.globe),
      semanticLabel: context.tr('App language'),
      onPressed: () => unawaited(_choose(context, setting)),
    );
  }

  Future<void> _choose(BuildContext context, LanguageSetting setting) =>
      showUnaActionSheet<void>(
        context: context,
        title: Text(context.tr('App language')),
        cancelLabel: Text(context.tr('Cancel')),
        actions: [
          for (final language in [null, ...AppLanguage.values])
            UnaActionSheetAction(
              isDefault: language == setting.value,
              label: Text(language?.ownName ?? context.tr('Same as the phone')),
              onPressed: () => unawaited(setting.choose(language)),
            ),
        ],
      );
}
