#!/usr/bin/env bash
set -euo pipefail

APP_NAME="Negotiated Connections"
EXECUTABLE_NAME="NegotiatedConnections"
BUILD_DIR="build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

rm -rf "${BUILD_DIR}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

swiftc -O \
    -framework AppKit \
    -framework IOKit \
    -framework DiskArbitration \
    -framework ServiceManagement \
    -framework Foundation \
    Sources/*.swift \
    -o "${MACOS_DIR}/${EXECUTABLE_NAME}"

cp Resources/Info.plist "${CONTENTS_DIR}/Info.plist"
cp Resources/AppIcon.icns "${RESOURCES_DIR}/AppIcon.icns"
cp -R Resources/en.lproj "${RESOURCES_DIR}/"
cp -R Resources/es.lproj "${RESOURCES_DIR}/"

xattr -cr "${APP_BUNDLE}"
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "Built: ${APP_BUNDLE}"
