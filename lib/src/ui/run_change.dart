// SPDX-License-Identifier: GPL-3.0-or-later

/// Runs a change to the headset and tells the user if it fails.
typedef RunChange = Future<void> Function(Future<void> Function() change);
