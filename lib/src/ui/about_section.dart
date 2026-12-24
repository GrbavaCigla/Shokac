// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

class AboutSection extends StatelessWidget {
  const AboutSection({required this.firmware, super.key});

  final String? firmware;

  @override
  Widget build(BuildContext context) => UnaListSection(
    header: const Text('About'),
    footer: const Text(
      'Not affiliated with Shokz. Shokz is a trademark of its owner.',
    ),
    children: [
      if (firmware case final firmware?)
        UnaListTile(title: const Text('Firmware'), subtitle: Text(firmware)),
      UnaListTile(
        title: const Text('About Šokac'),
        showChevron: true,
        onTap: () => unawaited(_showAbout(context)),
      ),
    ],
  );

  Future<void> _showAbout(BuildContext context) => showUnaDialog<void>(
    context: context,
    builder: (dialog) => UnaDialog(
      title: const Text('Šokac'),
      description: const Text(
        'A free app for Shokz headphones that works in every region.\n\n'
        'The name plays on Shokz and Šokac, a member of the Šokci, a national '
        'minority in Vojvodina.\n\n'
        'Licensed under the GNU GPL, version 3 or later, with no warranty.',
        textAlign: TextAlign.start,
      ),
      actions: [
        UnaButton.outline(
          onPressed: () {
            Navigator.of(dialog).pop();
            showUnaLicensePage(context: context, applicationName: 'Šokac');
          },
          child: const Text('Licenses'),
        ),
        UnaButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
