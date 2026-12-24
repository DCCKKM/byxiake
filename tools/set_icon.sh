#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# 设置应用自定义图标
#
#   ./tools/set_icon.sh 我的图标.png
#
# 会把图片放到工程根目录的 custom_icon.png，
# 之后每次构建都会自动生成全部密度的桌面图标
# (ic_launcher / ic_launcher_round)。
# ---------------------------------------------------------------------------
set -euo pipefail

if [ $# -lt 1 ]; then
  echo "用法: ./tools/set_icon.sh <图标文件.png>"
  exit 1
fi

SRC="$1"
if [ ! -f "$SRC" ]; then
  echo "找不到文件: $SRC"
  exit 1
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cp -f "$SRC" "$ROOT/custom_icon.png"
echo "已设置自定义图标: $ROOT/custom_icon.png"
echo "下次执行 ./tools/build.sh 或 flutter build apk 时会自动生成全部密度的桌面图标。"

# 立刻生成一份（有 ImageMagick 就用，没有就等 Gradle 处理）
if command -v convert >/dev/null 2>&1; then
  RES="$ROOT/android/app/src/main/res"
  for entry in "mdpi:48" "hdpi:72" "xhdpi:96" "xxhdpi:144" "xxxhdpi:192"; do
    D="${entry%%:*}"; S="${entry##*:}"
    mkdir -p "$RES/mipmap-$D"
    convert "$SRC" -resize "${S}x${S}!" "$RES/mipmap-$D/ic_launcher.png"
  done
  echo "已用 ImageMagick 立即生成桌面图标。"
fi
