#!/bin/zsh
# Builds dist/Dramatis-VERSION-arm64.dmg: the menu bar app, with the command-line program inside.
#
#   scripts/build-release.sh
#
# Ad-hoc signed unless DRAMATIS_SIGN_IDENTITY names a Developer ID Application identity. With
# DRAMATIS_NOTARY_PROFILE (a notarytool keychain profile) as well, the app and its disk image go
# to Apple's notary service and get their tickets stapled.
set -euo pipefail

cd "${0:A:h:h}"
VERSION="$(sed -nE 's/^public let version = "(.*)"$/\1/p' Sources/DramatisKit/Version.swift)"
[[ -n "${VERSION}" ]] || { echo "no version in Version.swift" >&2; exit 1; }
IDENTITY="${DRAMATIS_SIGN_IDENTITY:--}"
PROFILE="${DRAMATIS_NOTARY_PROFILE:-}"
[[ -z "${PROFILE}" || "${IDENTITY}" != "-" ]] || { echo "notarization needs DRAMATIS_SIGN_IDENTITY" >&2; exit 1; }

sign() { # identifier, path
  if [[ "${IDENTITY}" == "-" ]]; then codesign --force --sign - --identifier "$1" "$2"
  else codesign --force --sign "${IDENTITY}" --options runtime --timestamp --identifier "$1" "$2"; fi
  codesign --verify --strict "$2"
}

swift build -c release --arch arm64
BIN="$(swift build -c release --arch arm64 --show-bin-path)"

APP="dist/Dramatis.app"
DMG="dist/Dramatis-${VERSION}-arm64.dmg"
rm -rf "${APP}" "${APP}.zip" "${DMG}"

mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
sed "s/VERSION/${VERSION}/" Resources/Info.plist > "${APP}/Contents/Info.plist"
cp Resources/AppIcon.icns LICENSE NOTICE "${APP}/Contents/Resources/"
cp "${BIN}/dramatis" "${BIN}/DramatisMenu" "${APP}/Contents/MacOS/"
sign io.github.maralski.dramatis "${APP}/Contents/MacOS/dramatis"
sign io.github.maralski.dramatis.menu "${APP}"

if [[ -n "${PROFILE}" ]]; then
  ditto -c -k --keepParent "${APP}" "${APP}.zip"
  xcrun notarytool submit "${APP}.zip" --keychain-profile "${PROFILE}" --wait
  rm "${APP}.zip"
  xcrun stapler staple "${APP}"
fi
scripts/build-dmg.sh "${APP}" "${DMG}"
shasum -a 256 "${DMG}"
