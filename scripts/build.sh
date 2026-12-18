#!/usr/bin/env bash
# 本项目构建入口：校验设备型号后调用上游 YAOF 的 ImageBuilder 构建脚本。
# 用法：build.sh <TARGET> <SUBTARGET> <PROFILE> <PACKAGES_PROFILE> [VERSION]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# shellcheck source=../config/upstream.env
source "${ROOT_DIR}/config/upstream.env"

TARGET="${1:-}"
SUBTARGET="${2:-}"
PROFILE="${3:-}"
PACKAGES_PROFILE="${4:-}"
VERSION="${5:-}"

log() {
    printf '[%s] %s\n' "$(date +'%T')" "$*"
}

die() {
    printf '[%s] 错误：%s\n' "$(date +'%T')" "$*" >&2
    exit 1
}

if [ -z "${TARGET}" ] || [ -z "${SUBTARGET}" ] || [ -z "${PROFILE}" ] || [ -z "${PACKAGES_PROFILE}" ]; then
    echo "用法：$0 <TARGET> <SUBTARGET> <PROFILE> <PACKAGES_PROFILE> [VERSION]" >&2
    exit 1
fi

[ "${TARGET}" = "rockchip" ] || die "本项目仅支持 rockchip 目标，当前为：${TARGET}"
[ "${SUBTARGET}" = "armv8" ] || die "本项目仅支持 armv8 子目标，当前为：${SUBTARGET}"

case "${PROFILE}" in
    friendlyarm_nanopi-r2s|friendlyarm_nanopi-r4s)
        ;;
    *)
        die "本项目仅支持 NanoPi R2S / R4S，当前 Profile 为：${PROFILE}"
        ;;
esac

[ "${PACKAGES_PROFILE}" = "packages.rockchip" ] || \
    log "警告：软件包清单不是 packages.rockchip，当前为：${PACKAGES_PROFILE}"

YAOF_DIR="${YAOF_WORK_DIR:-${ROOT_DIR}/upstream/${YAOF_DIR_NAME}}"
if [ ! -f "${YAOF_DIR}/scripts/build.sh" ]; then
    log "未找到上游 YAOF 副本，先执行准备流程 ..."
    bash "${ROOT_DIR}/scripts/prepare-yaof.sh"
fi

# 统一使用本项目根目录下的 ImageBuilder 缓存，便于 Actions 缓存复用。
export IB_CACHE_DIR="${IB_CACHE_DIR:-${ROOT_DIR}/.cache/imagebuilder}"

log "调用上游 YAOF 构建脚本：${PROFILE}（OpenWrt ${VERSION:-latest}）"
exec bash "${YAOF_DIR}/scripts/build.sh" \
    "${TARGET}" \
    "${SUBTARGET}" \
    "${PROFILE}" \
    "${PACKAGES_PROFILE}" \
    "${VERSION}"
