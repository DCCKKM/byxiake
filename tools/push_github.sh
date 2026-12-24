#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# 把「安卓侠客」工程推送到 GitHub（Termux / 电脑通用）
#
# 用法：
#   ./tools/push_github.sh                                    # 交互式，会提示输入用户名与 Token
#   GITHUB_TOKEN=ghp_xxxxxxxx ./tools/push_github.sh          # 直接带 Token（推荐）
#   GITHUB_USER=DCCKKM GITHUB_TOKEN=ghp_xxx ./tools/push_github.sh
#   REPO=https://github.com/xxx/yyy.git ./tools/push_github.sh
#
# Token 获取： github.com → Settings → Developer settings
#             → Personal access tokens → Tokens(classic) → Generate new token
#             → 勾选 repo 权限 → 复制生成的 ghp_ 开头的字符串
# ---------------------------------------------------------------------------
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

REPO="${REPO:-https://github.com/DCCKKM/byxiake.git}"
GITHUB_USER="${GITHUB_USER:-DCCKKM}"
GITHUB_TOKEN="${GITHUB_TOKEN:-}"

# ---------------------------------------------------------------- 环境检查
if ! command -v git >/dev/null 2>&1; then
  echo "[错误] 找不到 git。"
  echo "  Termux:  pkg install git"
  echo "  Ubuntu:  apt install git"
  exit 1
fi

case "$ROOT" in
  /storage/emulated/0/*|/sdcard/*)
    echo "[警告] 当前目录在手机共享存储上：$ROOT"
    echo "       Android 共享存储不支持文件权限位，git 可能报错或丢失可执行权限。"
    echo "       建议先复制到 Termux 家目录再推送："
    echo "         cp -r \"$ROOT\" ~/byxiake && cd ~/byxiake && ./tools/push_github.sh"
    echo "       继续尝试在当前位置推送……"
    echo
    ;;
esac

# ---------------------------------------------------------------- 账号信息
if [ -z "$GITHUB_TOKEN" ]; then
  echo "需要 GitHub 用户名与 Personal Access Token（输入时不回显）"
  read -rp "GitHub 用户名 [$GITHUB_USER]: " input_user
  GITHUB_USER="${input_user:-$GITHUB_USER}"
  read -rsp "Personal Access Token (ghp_...): " GITHUB_TOKEN
  echo
fi
if [ -z "$GITHUB_TOKEN" ]; then
  echo "[错误] 没有 Token，无法推送。"
  exit 1
fi

git config user.email >/dev/null 2>&1 || git config user.email "${GITHUB_USER}@users.noreply.github.com"
git config user.name  >/dev/null 2>&1 || git config user.name  "$GITHUB_USER"

# ---------------------------------------------------------------- 初始化仓库
if [ ! -d .git ]; then
  echo "==> 初始化本地仓库"
  git init -b main 2>/dev/null || { git init && git symbolic-ref HEAD refs/heads/main; }
fi

# 自动装回 GitHub Actions 工作流（需要 token 带 workflow 权限）
if [ -f tools/github-workflow-build-apk.yml ] && [ ! -f .github/workflows/build-apk.yml ]; then
  mkdir -p .github/workflows
  cp tools/github-workflow-build-apk.yml .github/workflows/build-apk.yml
  echo "==> 已装配 .github/workflows/build-apk.yml"
  echo "    提示：该文件需要 token 具备 workflow 权限；若推送被拒，"
  echo "    请重新生成 token 并额外勾选 workflow，或先把该文件移出后再推。"
fi

# 确保大文件被忽略（GitHub 单文件上限 100MB）
git check-ignore -q assets/builtin/x.apk 2>/dev/null || cat >> .gitignore <<'EOF'

/assets/builtin/*.apk
/android/app/src/main/assets/builtin/*.apk
EOF

echo "==> 检查即将提交的大文件（>50MB）"
BIG=$(find . -path ./.git -prune -o -type f -size +50M -print 2>/dev/null)
if [ -n "$BIG" ]; then
  echo "    以下文件超过 50MB，请确认已在 .gitignore 中："
  echo "$BIG" | sed 's/^/      /'
fi

echo "==> 暂存文件"
git add -A

if git diff --cached --quiet; then
  echo "    没有新的改动，跳过提交"
else
  git commit -m "feat: 安卓侠客 Flutter 分身多开引擎（32/64位 · 无限多开 · 内置APK自动分身）" || exit 1
fi

git branch -M main 2>/dev/null || true

# ---------------------------------------------------------------- 推送
AUTH_REPO="$(printf '%s' "$REPO" | sed "s|https://|https://${GITHUB_USER}:${GITHUB_TOKEN}@|")"
git remote remove origin >/dev/null 2>&1 || true
git remote add origin "$REPO"

echo "==> 推送到 $REPO"
PUSH_OUT=$(git -c credential.helper= push -u "$AUTH_REPO" main 2>&1)
PUSH_STATUS=$?
echo "$PUSH_OUT" | sed "s|${GITHUB_TOKEN}|***|g"

if [ "$PUSH_STATUS" != "0" ]; then
  # 远端可能只有网页上传的 zip（历史无关），用 force 覆盖成真实工程树
  case "$PUSH_OUT" in
    *"non-fast-forward"*|*"fetch first"*|*"unrelated"*|*"rejected"*|*"Updates were rejected"*)
      echo
      echo "==> 远端存在无关历史（多半是网页上传的 zip），改为强制覆盖 main 分支"
      git -c credential.helper= push --force -u "$AUTH_REPO" main 2>&1 | sed "s|${GITHUB_TOKEN}|***|g" \
        && PUSH_STATUS=0
      ;;
  esac
fi

if [ "$PUSH_STATUS" = "0" ]; then
  git branch --set-upstream-to=origin/main main >/dev/null 2>&1 || true
  echo
  echo "✅ 推送成功：https://github.com/${REPO#https://github.com/}"
  echo "   下一步：打开仓库 Actions 页面等待 Build APK 完成，下载 byxiake-apk 制品。"
else
  echo
  echo "❌ 推送失败，常见原因："
  echo "   1) Token 没勾 repo 权限 / 已过期 / 复制时多了空格"
  echo "   2) 仓库所有者不是 $GITHUB_USER（用 GITHUB_USER=xxx 指定）"
  echo "   3) Token 没勾 workflow 权限 → 推不了 .github/workflows/build-apk.yml"
  echo "      解决：重新生成 token 时把 workflow 也勾上；"
  echo "      或临时移出该文件： mv .github /tmp/ && git rm -r --cached .github && 重新推送"
  exit 1
fi
