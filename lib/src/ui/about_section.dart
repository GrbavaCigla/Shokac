// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

import 'translate.dart';

class AboutSection extends StatelessWidget {
  const AboutSection({required this.firmware, super.key});

  final String? firmware;

  @override
  Widget build(BuildContext context) => UnaListSection(
    header: Text(context.tr('About')),
    footer: Text(
      context.tr(
        'Not affiliated with Shokz. Shokz is a trademark of its owner.',
      ),
    ),
    children: [
      if (firmware case final firmware?)
        UnaListTile(
          title: Text(context.tr('Firmware')),
          subtitle: Text(firmware),
        ),
      UnaListTile(
        title: Text(context.tr('About Šokac')),
        showChevron: true,
        onTap: () => unawaited(_showAbout(context)),
      ),
    ],
  );

  Future<void> _showAbout(BuildContext context) => showUnaDialog<void>(
    context: context,
    builder: (dialog) => UnaDialog(
      title: const Text('Šokac'),
      description: Text(
        context.tr(
          'A free app for Shokz headphones that works in every region.\n\n'
          'The name plays on Shokz and Šokac, a member of the Šokci, a national '
          'minority in Vojvodina.\n\n'
          'Licensed under the GNU GPL, version 3 or later, with no warranty.',
        ),
        textAlign: TextAlign.start,
      ),
      actions: [
        UnaButton.outline(
          onPressed: () {
            Navigator.of(dialog).pop();
            showUnaLicensePage(context: context, applicationName: 'Šokac');
          },
          child: Text(context.tr('Licenses')),
        ),
        UnaButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Text(context.tr('Close')),
        ),
      ],
    ),
  );
}
