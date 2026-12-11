#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://github.com/immortalwrt/immortalwrt.git"
BRANCH="openwrt-23.05"
WORK_DIR="${HOME}/immortalwrt"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo ">>> 0. 优化 Git 网络缓冲 (强制 HTTP/1.1)..."
git config --global http.version HTTP/1.1
git config --global http.postBuffer 524288000
git config --global http.lowSpeedLimit 0
git config --global http.lowSpeedTime 999999

echo ">>> 1. 克隆或更新 ImmortalWrt 源码 (${BRANCH})..."
if [ ! -d "${WORK_DIR}/.git" ]; then
  git clone --depth 1 -b "${BRANCH}" "${REPO_URL}" "${WORK_DIR}"
else
  git -C "${WORK_DIR}" pull
fi

cd "${WORK_DIR}"

echo ">>> 2. 添加 PassWall2 软件源..."
if ! grep -q "passwall2" feeds.conf.default; then
  echo "src-git passwall_packages https://github.com/xiaorouji/openwrt-passwall-packages.git;main" >> feeds.conf.default
  echo "src-git passwall2 https://github.com/xiaorouji/openwrt-passwall2.git;main" >> feeds.conf.default
fi

echo ">>> 3. 更新并安装 feeds (带重试)..."
for i in 1 2 3; do
  ./scripts/feeds update -a && break
  echo "feeds update 失败，第 $i 次重试..."
  sleep 5
done
./scripts/feeds install -a

echo ">>> 4. 加载 Cudy TR3000 定制配置..."
cp "${SCRIPT_DIR}/cudy-tr3000.config" .config
make defconfig

echo ">>> 5. 下载编译依赖..."
make download -j"$(nproc)"

echo ">>> 6. 开始编译固件 (首次编译耗时较长)..."
make -j"$(nproc)" || make -j1 V=s

echo ">>> 编译完成！固件输出目录:"
ls -lh "${WORK_DIR}/bin/targets/mediatek/filogic/"
