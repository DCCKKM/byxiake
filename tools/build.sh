#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# 安卓侠客 一键构建脚本
#
#   ./tools/build.sh            通用包（32 位 + 64 位，推荐）
#   ./tools/build.sh --abi32    32 位宿主包（用来跑仅 32 位的应用）
#   ./tools/build.sh --abi64    64 位宿主包
#   ./tools/build.sh --prep     只做预处理（同步内置 APK + 生成图标），不要求 Flutter
#
# 注意：本脚本第 3 步起需要 Flutter SDK（flutter 命令）。
#       手机上（MT 管理器 / Termux）通常没有 Flutter SDK，
#       可以先用 --prep 完成预处理，再按 README「没有电脑怎么出包」用
#       GitHub Actions 云端构建，或把整个目录拷到电脑上执行。
# ---------------------------------------------------------------------------
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

MODE="${1:-universal}"

# --------------------------------------------------------------- 1 内置 APK
echo "==> 1/5 同步内置 APK"
mkdir -p android/app/src/main/assets/builtin
COUNT=0
shopt -s nullglob nocaseglob 2>/dev/null || true
for f in assets/builtin/*.apk; do
  [ -f "$f" ] || continue
  cp -f "$f" android/app/src/main/assets/builtin/
  COUNT=$((COUNT + 1))
  echo "    + $(basename "$f")"
done
if [ "$COUNT" = "0" ]; then
  echo "    (assets/builtin/ 下暂无 APK，可随时放入，重新构建即生效)"
else
  echo "    共 $COUNT 个内置 APK 已同步到 android/app/src/main/assets/builtin/"
fi

# --------------------------------------------------------------- 2 桌面图标
echo "==> 2/5 检查桌面图标"
if [ ! -f android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png ]; then
  if command -v perl >/dev/null 2>&1; then
    perl tools/gen_icons.pl || echo "    图标生成失败，可改用 Android Studio 打开工程"
  else
    echo "    未找到 perl，跳过（图标已随工程提供，一般无需重新生成）"
  fi
fi
if [ -f custom_icon.png ]; then
  echo "    检测到 custom_icon.png，构建时会自动覆盖桌面图标"
fi

if [ "$MODE" = "--prep" ] || [ "$MODE" = "prep" ]; then
  echo "==> 预处理完成（--prep：不执行 flutter 构建）"
  echo "    下一步请在装有 Flutter SDK 的环境执行：flutter build apk --release"
  exit 0
fi

# --------------------------------------------------------------- 3 Flutter 环境
echo "==> 3/5 检查 Flutter 环境"
if ! command -v flutter >/dev/null 2>&1; then
  cat <<'MSG'

[错误] 当前环境找不到 flutter 命令（exit 127）。

本脚本后面的步骤需要 Flutter SDK，而手机系统本身不提供 flutter。
三种出包方式，任选其一：

  A. 电脑出包（最稳）
     装 Flutter SDK 3.16+ / JDK 17 / Android SDK 34，然后：
         cd byxiake && ./tools/build.sh

  B. 云端出包，不需要电脑（推荐给纯手机用户）
     把整个 byxiake 目录推到 GitHub 仓库，
     工程里已带 .github/workflows/build-apk.yml，
     推上去后到仓库 Actions 页面下载 byxiake-apk 制品即可。
     详见 README.md「没有电脑怎么出包」。

  C. 先做预处理（手机上就能跑）
         ./tools/build.sh --prep
     会完成「同步内置 APK + 生成桌面图标」，
     之后把目录丢给电脑或云端直接构建即可。

MSG
  exit 127
fi

echo "    $(flutter --version 2>/dev/null | head -1)"

# --------------------------------------------------------------- 4 依赖
echo "==> 4/5 拉取依赖"
if ! flutter pub get; then
  echo "[错误] flutter pub get 失败：请检查网络，或试试设置国内镜像："
  echo "  export PUB_HOSTED_URL=https://pub.flutter-io.cn"
  echo "  export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn"
  exit 1
fi

# --------------------------------------------------------------- 5 构建
echo "==> 5/5 构建 APK"
case "$MODE" in
  --abi32|abi32)
    flutter build apk --release --target-platform android-arm || exit 1
    ;;
  --abi64|abi64)
    flutter build apk --release --target-platform android-arm64 || exit 1
    ;;
  *)
    flutter build apk --release || exit 1
    ;;
esac

OUT="build/app/outputs/flutter-apk/app-release.apk"
if [ -f "$OUT" ]; then
  ls -lh "$OUT"
  echo "APK 路径：$ROOT/$OUT"
else
  echo "[提示] 构建结束但未找到 $OUT，请检查上面的日志"
  exit 1
fi
