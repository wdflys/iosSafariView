#!/bin/bash
#
# 在 mac 上运行，生成一个"未签名"的 ipa。
# 用法：
#   chmod +x build_ipa.sh
#   ./build_ipa.sh
# 结果：当前目录下 WebFullScreen-unsigned.ipa
#
# 说明：这个 ipa 还没有签名，手机上装不了，
#       要拿到 Windows 上用 Sideloadly 用自己的 Apple ID 签名后再装。
#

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
  -derivedDataPath "${BUILD_DIR}/dd" \
  SYMROOT="${BUILD_DIR}" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP_PATH="${BUILD_DIR}/Release-iphoneos/${APP_NAME}.app"
if [ ! -d "${APP_PATH}" ]; then
  echo "!! 没找到编译产物：${APP_PATH}"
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
echo ""
echo "下一步：把这个 ipa 拷到 Windows，用 Sideloadly + 你的 Apple ID 签名装进 iPad。"
