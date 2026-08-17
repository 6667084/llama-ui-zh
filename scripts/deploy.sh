#!/usr/bin/env bash
# llama-ui-zh 一键部署：拉上游 → 应用汉化补丁 → 构建 → 资产名对齐 → 部署
#
# 适用：已通过 brew/自编译运行 llama-server 的 macOS / Linux。
# 产物目录供 llama-server 以 `--path <dir>` 提供，替换内置英文 WebUI。
#
# 用法:
#   ./scripts/deploy.sh                 # 默认 TAG=b10450
#   LLAMA_TAG=b10523 ./scripts/deploy.sh
#
# 可调环境变量:
#   LLAMA_TAG     上游 llama.cpp tag（默认 b10450，须与补丁基线兼容）
#   DEPLOY_DIR    部署目录（默认 ~/llama-ui-zh-dist）
#   PROXY         http 代理（大陆网络克隆 GitHub 用，默认 http://127.0.0.1:1666）
#   NPROC         npm 并发度提示用，无需设置
set -euo pipefail

cd "$(dirname "$0")/.."
REPO_DIR=$(pwd)
LLAMA_TAG=${LLAMA_TAG:-b10450}
DEPLOY_DIR=${DEPLOY_DIR:-$HOME/llama-ui-zh-dist}
PROXY=${PROXY:-http://127.0.0.1:1666}
WORK=$(mktemp -d /tmp/llama-ui-zh.XXXXXX)
LLAMA_SERVER_BIN=${LLAMA_SERVER_BIN:-$(command -v llama-server || echo /opt/homebrew/bin/llama-server)}

echo "==> [1/6] 克隆 llama.cpp ${LLAMA_TAG} ..."
if ! https_proxy="$PROXY" http_proxy="$PROXY" \
     git clone --quiet --depth 1 --branch "$LLAMA_TAG" \
     https://github.com/ggml-org/llama.cpp "$WORK/llama.cpp"; then
  echo "    直连重试（无代理）..."
  git clone --quiet --depth 1 --branch "$LLAMA_TAG" \
    https://github.com/ggml-org/llama.cpp "$WORK/llama.cpp"
fi

echo "==> [2/6] 应用汉化补丁 ..."
cd "$WORK/llama.cpp/tools/ui"
# 基线 = 补丁所基于的上游版本；跨版本应用可能有少量冲突，按提示手工处理
git apply --check "$REPO_DIR/patches/0001-zh-CN-translate-llama-ui-b10450.patch" 2>/dev/null \
  || { echo "ERROR: 补丁不能干净应用于 ${LLAMA_TAG}（版本差异）。可尝试: git apply --3way"; exit 1; }
git apply "$REPO_DIR/patches/0001-zh-CN-translate-llama-ui-b10450.patch"

echo "==> [3/6] 安装依赖并构建（Node >= 20）..."
export PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1
npm ci --no-audit --no-fund
npm run build

echo "==> [4/6] 探测 llama-server 内嵌 UI 资产名 ..."
PROBE_PORT=18099
"$LLAMA_SERVER_BIN" --host 127.0.0.1 --port $PROBE_PORT > "$WORK/probe.log" 2>&1 &
PROBE_PID=$!
for i in 1 2 3 4 5 6; do sleep 1; curl -s -o /dev/null "http://127.0.0.1:$PROBE_PORT/" && break; done
EMBED_JS=$(curl -s --compressed -H 'Accept-Encoding: gzip' "http://127.0.0.1:$PROBE_PORT/" \
  | grep -oE '_app/immutable/bundle\.[A-Za-z0-9_-]+\.js' | head -1 | xargs basename)
kill $PROBE_PID 2>/dev/null || true
[[ -n "$EMBED_JS" ]] || { echo "ERROR: 探测失败，见 $WORK/probe.log"; exit 1; }
echo "    内嵌 bundle: $EMBED_JS"

echo "==> [5/6] 资产名对齐（绕过 --api-key 白名单按名匹配）..."
python3 "$REPO_DIR/scripts/rename-webui-assets.py" "$WORK/llama.cpp/tools/ui/dist" "$EMBED_JS"

echo "==> [6/6] 部署到 $DEPLOY_DIR ..."
mkdir -p "$DEPLOY_DIR"
rsync -a --delete "$WORK/llama.cpp/tools/ui/dist/" "$DEPLOY_DIR/"
rm -rf "$WORK"

cat <<TIP

✅ 部署完成。下一步：
  1) 启动 llama-server 时加参数:  --path $DEPLOY_DIR
     （已在运行的请修改启动配置后重启；注意 --path 会完全取代内置 UI）
  2) 浏览器打开 llama-server 地址（如 http://127.0.0.1:8080/），
     若配了 --api-key 请在界面右上"服务器连接错误"卡片粘贴密钥。
  3) 若此前访问过英文版，请强制刷新（⌘⇧R / Ctrl+Shift+R）刷新 service worker 缓存。

llama.cpp 升级后：重新执行本脚本并指定新 tag（补丁冲突时按 README 的升级章节处理）。
TIP
