#!/bin/zsh
# Builds dist/dramatis-VERSION-macos-arm64.zip: the command-line tool with LICENSE, NOTICE
# and README.
#
#   scripts/build-release.sh VERSION
#
# The binary is ad-hoc signed unless DRAMATIS_SIGN_IDENTITY names a Developer ID Application
# identity. With DRAMATIS_NOTARY_PROFILE (a notarytool keychain profile) as well, the zip is
# submitted to Apple's notary service. A bare executable cannot carry a stapled ticket, so
# Gatekeeper looks the notarization up online the first time the tool runs.
set -euo pipefail

VERSION="${1:?usage: build-release.sh VERSION}"
PROJECT_DIRECTORY="${0:A:h:h}"
NAME="dramatis-${VERSION}-macos-arm64"
STAGE="${PROJECT_DIRECTORY}/dist/${NAME}"
ZIP_ARCHIVE="${PROJECT_DIRECTORY}/dist/${NAME}.zip"
IDENTITY="${DRAMATIS_SIGN_IDENTITY:--}"

cd "${PROJECT_DIRECTORY}"
grep -q "let version = \"${VERSION}\"" Sources/dramatis/main.swift || { echo "main.swift has another version" >&2; exit 1; }
swift build -c release --arch arm64 --product dramatis
BIN_DIRECTORY="$(swift build -c release --arch arm64 --show-bin-path)"

rm -rf "${STAGE}" "${ZIP_ARCHIVE}"
mkdir -p "${STAGE}"
cp "${BIN_DIRECTORY}/dramatis" LICENSE NOTICE README.md "${STAGE}/"
chmod 755 "${STAGE}/dramatis"

if [[ "${IDENTITY}" == "-" ]]; then
  codesign --force --sign - "${STAGE}/dramatis"
else
  codesign --force --sign "${IDENTITY}" --options runtime --timestamp \
    --identifier io.github.maralski.dramatis "${STAGE}/dramatis"
fi
codesign --verify --strict "${STAGE}/dramatis"
ditto -c -k --keepParent "${STAGE}" "${ZIP_ARCHIVE}"

if [[ -n "${DRAMATIS_NOTARY_PROFILE:-}" ]]; then
  [[ "${IDENTITY}" != "-" ]] || { echo "notarization needs DRAMATIS_SIGN_IDENTITY" >&2; exit 1; }
  xcrun notarytool submit "${ZIP_ARCHIVE}" --keychain-profile "${DRAMATIS_NOTARY_PROFILE}" --wait
fi

echo "Built ${ZIP_ARCHIVE}"
shasum -a 256 "${ZIP_ARCHIVE}"
