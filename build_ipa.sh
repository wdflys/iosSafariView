#!/bin/bash
set -e
cd "$(dirname "$0")"

APP_NAME="WebFullScreen"
BUILD_DIR="build"

echo "==> 1/3 编译（不签名，任何 Apple 账号都能编）"
xcodebuild \
  -project "${APP_NAME}.xcodeproj" \
  -target "${APP_NAME}" \
  -configuration Release \
  -sdk iphoneos \
  SYMROOT="${BUILD_DIR}" \
  OBJROOT="${BUILD_DIR}/obj" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP_PATH="${BUILD_DIR}/Release-iphoneos/${APP_NAME}.app"
if [ ! -d "${APP_PATH}" ]; then
  echo "!! 没找到编译产物：${APP_PATH}"
  ls -R "${BUILD_DIR}" || true
  exit 1
fi

echo "==> 2/3 打 Payload 目录"
rm -rf Payload "${APP_NAME}-unsigned.ipa"
mkdir -p Payload
cp -R "${APP_PATH}" Payload/

echo "==> 3/3 压成 ipa"
zip -qry "${APP_NAME}-unsigned.ipa" Payload
rm -rf Payload

echo ""
echo "完成： $(pwd)/${APP_NAME}-unsigned.ipa"
ls -lh "${APP_NAME}-unsigned.ipa"
