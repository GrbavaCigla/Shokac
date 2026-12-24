#!/bin/sh
# Collects the messages from the code into assets/i18n/shokac.pot and brings
# the translations up to date with it. Needs GNU gettext.
#
# Start a new language with:
#   msginit -i assets/i18n/shokac.pot -o assets/i18n/<language>.po -l <language>
# then add it to pubspec.yaml and to the AppLanguage enum.
set -eu
cd "$(dirname "$0")/.."

src=$(mktemp -d)
trap 'rm -rf "$src"' EXIT

# xgettext does not know Dart, but reads its calls and string literals right as
# Python once the comments are Python comments too.
find lib -name '*.dart' | while read -r file; do
  mkdir -p "$src/$(dirname "$file")"
  sed 's|^\( *\)///*|\1#|' "$file" > "$src/$file"
done

root=$PWD
pot=assets/i18n/shokac.pot
(cd "$src" && find lib -name '*.dart' | sort | xgettext --files-from=- \
  --language=Python --from-code=UTF-8 --add-location=file \
  --keyword --keyword=tr --keyword=trn:1,2 --add-comments=Translators: \
  --package-name=Šokac --copyright-holder='The Šokac authors' \
  --output="$src/new.pot")

# Leave the template alone if only its creation date would change.
if [ ! -f "$pot" ] || ! diff -q -I '^"POT-Creation-Date' "$src/new.pot" "$root/$pot" > /dev/null; then
  cp "$src/new.pot" "$pot"
fi

for po in assets/i18n/*.po; do
  [ -f "$po" ] || continue
  # No guesses: the app would show them as they are.
  msgmerge --quiet --no-fuzzy-matching --update --backup=none "$po" "$pot"
  msgfmt --check --statistics --output-file=/dev/null "$po"
done
