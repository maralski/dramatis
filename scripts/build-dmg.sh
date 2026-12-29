#!/bin/zsh
# Packs a finished app into a disk image, beside a link to /Applications to drag it onto.
#
#   scripts/build-dmg.sh Dramatis.app Dramatis.dmg
#
# Signs and notarizes the image with the same two variables as build-release.sh, which calls this.
set -euo pipefail

APP="${1:?usage: build-dmg.sh APP DMG}"
DMG="${2:?usage: build-dmg.sh APP DMG}"
IDENTITY="${DRAMATIS_SIGN_IDENTITY:--}"
PROFILE="${DRAMATIS_NOTARY_PROFILE:-}"

STAGING="$(mktemp -d)"
trap 'rm -rf "${STAGING}"' EXIT
chmod 755 "${STAGING}" # it becomes the top folder of the image
ditto "${APP}" "${STAGING}/${APP:t}"
ln -s /Applications "${STAGING}/Applications"
hdiutil create -quiet -volname "${APP:t:r}" -srcfolder "${STAGING}" -fs HFS+ -format UDZO -ov "${DMG}"

if [[ "${IDENTITY}" != "-" ]]; then codesign --force --sign "${IDENTITY}" --timestamp "${DMG}"; fi
if [[ -n "${PROFILE}" ]]; then
  xcrun notarytool submit "${DMG}" --keychain-profile "${PROFILE}" --wait
  xcrun stapler staple "${DMG}"
fi
