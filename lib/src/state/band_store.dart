// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers each headset's custom equalizer.
///
/// The headset only tells its custom bands while that preset is active, so the
/// app has to keep them to bring them back after a switch to another one.
abstract interface class BandStore {
  Future<List<int>?> load(String address);

  Future<void> save(String address, List<int> bands);
}

class PreferencesBandStore implements BandStore {
  final _preferences = SharedPreferencesAsync();

  String _key(String address) => 'bands/$address';

  @override
  Future<List<int>?> load(String address) async {
    final saved = await _preferences.getStringList(_key(address));
    return saved?.map(int.parse).toList();
  }

  @override
  Future<void> save(String address, List<int> bands) => _preferences
      .setStringList(_key(address), [for (final gain in bands) '$gain']);
}

class MemoryBandStore implements BandStore {
  final _bands = <String, List<int>>{};

  @override
  Future<List<int>?> load(String address) async => _bands[address];

  @override
  Future<void> save(String address, List<int> bands) async =>
      _bands[address] = bands;
}
