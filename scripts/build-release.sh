#!/bin/zsh
# Builds the two downloads in dist/, each with LICENSE, NOTICE and README:
#   dramatis-VERSION-macos-arm64.zip   the command-line program
#   Dramatis-app-VERSION-arm64.zip     the menu bar app, with the command-line program inside
#
#   scripts/build-release.sh
#
# Ad-hoc signed unless DRAMATIS_SIGN_IDENTITY names a Developer ID Application identity. With
# DRAMATIS_NOTARY_PROFILE (a notarytool keychain profile) as well, both go to Apple's notary
# service. The app gets its ticket stapled. A bare program can't carry one, so Gatekeeper looks
# it up online the first time.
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
notarize() { [[ -z "${PROFILE}" ]] || xcrun notarytool submit "$1" --keychain-profile "${PROFILE}" --wait; }

swift build -c release --arch arm64
BIN="$(swift build -c release --arch arm64 --show-bin-path)"

TOOL="dist/dramatis-${VERSION}-macos-arm64"
FOLDER="dist/Dramatis-app-${VERSION}-arm64"
APP="${FOLDER}/Dramatis.app"
rm -rf "${TOOL}" "${TOOL}.zip" "${FOLDER}" "${FOLDER}.zip"

mkdir -p "${TOOL}"
cp "${BIN}/dramatis" LICENSE NOTICE README.md "${TOOL}/"
sign io.github.maralski.dramatis "${TOOL}/dramatis"

mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
sed "s/VERSION/${VERSION}/" Resources/Info.plist > "${APP}/Contents/Info.plist"
cp Resources/AppIcon.icns LICENSE NOTICE "${APP}/Contents/Resources/"
cp "${TOOL}/dramatis" "${BIN}/DramatisMenu" "${APP}/Contents/MacOS/"
cp LICENSE NOTICE README.md "${FOLDER}/"
sign io.github.maralski.dramatis.menu "${APP}"

ditto -c -k --keepParent "${TOOL}" "${TOOL}.zip"
ditto -c -k --keepParent "${APP}" "${FOLDER}.zip"
notarize "${TOOL}.zip" & 
notarize "${FOLDER}.zip"
wait $!
if [[ -n "${PROFILE}" ]]; then xcrun stapler staple "${APP}"; fi
rm "${FOLDER}.zip"
ditto -c -k --keepParent "${FOLDER}" "${FOLDER}.zip"
shasum -a 256 "${TOOL}.zip" "${FOLDER}.zip"
