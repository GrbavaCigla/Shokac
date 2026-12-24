# Šokac

An Android app for Shokz bone conduction headphones, without the official app,
an account or a region check. It sets the equalizer, including **Classic mode**
and **Volume Boost**, which the official app shows only to US accounts.

<p>
  <img src="docs/standard.png" width="260" alt="Battery, playback, volume, equalizer presets, settings and paired devices in the light theme">
  <img src="docs/custom.png" width="260" alt="The custom equalizer in the dark theme">
</p>

The settings are stored in the headset, so a change made here also applies on
every other device the headset connects to.

## The name

*Šokac* plays on *Shokz* and on the Šokci, a national minority in Vojvodina. A
Šokac is one of them. In the icon, the caron on the Š is the headset seen from
behind.

## Status

**Early, version 0.1.** On a real OpenRun Pro 2, with a Pixel 6a, connecting,
reading the battery and volume, and changing the voice prompt language are known
to work. The rest has only been tested against a simulated headset. The app
speaks the same protocol as
[shokzctl](https://github.com/GrbavaCigla/shokzctl), which was tested on a real
OpenRun Pro 2, and its messages are checked against the same captured bytes.

| model | what the app offers |
|---|---|
| OpenRun Pro 2 | all presets including Classic and Volume Boost, 5-band custom equalizer, multipoint, voice prompt language |
| OpenSwim Pro | Standard, Vocal and Swimming presets, MP3 player source and order, buttons, multipoint, language |
| OpenFit Pro | presets including Privacy, 10-band custom equalizer, noise cancelling, Dolby Atmos, head tracking, wearing detection, battery of each earbud and the case, multipoint, language |
| other Shokz | every preset, 5-band custom equalizer, multipoint and language, with a warning that some may do nothing. Older models may use a different protocol. |

**Models other than the OpenRun Pro 2 are not tested by me.** It is the only one
I have. What the app does on the others follows what the Gadgetbridge project
found out, and the app shows a warning on them. If you own one, please report
what works.

There is no iPhone version. iOS does not let apps open the kind of Bluetooth
connection these headsets use for their settings.

## Using it

1. Pair the headset in Android's Bluetooth settings.
2. Open Šokac and allow "Nearby devices".

Close the official Shokz app first: it uses the same connection to the headset.

## Building

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or newer
with the Android toolchain, and [Git LFS](https://git-lfs.com) for the images.

```
git lfs install
flutter run                         # on a phone
flutter run -t lib/main_demo.dart   # with a simulated headset, no Bluetooth needed
flutter test
```

Release builds are signed with the debug key for now.

GitHub Actions builds the APKs on every push to `master`. To publish a release,
raise both parts of `version` in `pubspec.yaml`, such as `0.1.0+1` to `0.2.0+2`,
commit, and push a tag with the first part:

```
git tag v0.2.0
git push origin master v0.2.0
```

| folder | contents |
|---|---|
| `lib/src/protocol/` | message format: frames, checksum, command list |
| `lib/src/headset/` | what each model can do, and the client that talks to it |
| `lib/src/bluetooth/` | the phone's Bluetooth, through `flutter_classic_bluetooth` |
| `lib/src/state/` | the last known state of a headset, and changes to it |
| `lib/src/ui/` | the screens, built with [una](https://pub.dev/packages/una) |
| `lib/src/demo/` | the simulated headset used by the demo and the tests |
| `assets/i18n/` | translations, as gettext `.po` files |

The protocol is described in shokzctl's
[PROTOCOL.md](https://github.com/GrbavaCigla/shokzctl/blob/master/docs/PROTOCOL.md).

## Translating

Texts are written in English in the code, as `context.tr('Text')`, and
translated in `assets/i18n/<language>.po`, which any PO editor can open. After
changing texts, bring the translations up to date (needs GNU gettext):

```
tool/i18n.sh
```

The comment at the top of that script says how to add a language.

The app is in English only for now. There is a Serbian translation, but choosing
a language is turned off: see `languageChoiceEnabled` in
`lib/src/state/language.dart`.

## Credits

The protocol knowledge comes from
[Gadgetbridge](https://codeberg.org/Freeyourgadget/Gadgetbridge), whose
developers decoded the official app's traffic. Thank you.

Shokz is a trademark of its owner. This project is not affiliated with or
endorsed by Shokz.

## License

GNU General Public License, version 3 or later. See [LICENSE](LICENSE).
