#!/usr/bin/env bash
# 拉取上游 YAOF 源码，并把本项目的精简配置动态覆盖到上游副本。
# 用法：prepare-yaof.sh [上游分支/标签/提交]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# shellcheck source=../config/upstream.env
source "${ROOT_DIR}/config/upstream.env"

REQUESTED_REF="${1:-${YAOF_REF}}"
WORK_DIR="${YAOF_WORK_DIR:-${ROOT_DIR}/upstream/${YAOF_DIR_NAME}}"

log() {
    printf '[%s] %s\n' "$(date +'%T')" "$*"
}

die() {
    printf '[%s] 错误：%s\n' "$(date +'%T')" "$*" >&2
    exit 1
}

command -v git >/dev/null 2>&1 || die "未找到 git，请先安装 git"

mkdir -p "$(dirname "${WORK_DIR}")"

clone_upstream() {
    log "克隆上游 YAOF：${YAOF_REPO}（引用：${REQUESTED_REF:-默认分支}）"
    if [ -z "${REQUESTED_REF}" ] || [ "${REQUESTED_REF}" = "latest" ]; then
        git clone --depth 1 "${YAOF_REPO}" "${WORK_DIR}"
        return
    fi

    if git clone --depth 1 --branch "${REQUESTED_REF}" "${YAOF_REPO}" "${WORK_DIR}"; then
        return
    fi

    log "无法按分支或标签克隆，改为按提交检出：${REQUESTED_REF}"
    rm -rf "${WORK_DIR}"
    git clone --filter=blob:none --no-checkout "${YAOF_REPO}" "${WORK_DIR}"
    git -C "${WORK_DIR}" checkout -q -f "${REQUESTED_REF}"
}

if [ -d "${WORK_DIR}/.git" ]; then
    log "检测到已有上游副本，更新到 ${REQUESTED_REF:-默认分支} ..."
    if [ -z "${REQUESTED_REF}" ] || [ "${REQUESTED_REF}" = "latest" ]; then
        git -C "${WORK_DIR}" fetch --depth 1 origin HEAD
        git -C "${WORK_DIR}" checkout -q -f FETCH_HEAD
    elif git -C "${WORK_DIR}" fetch --depth 1 origin "${REQUESTED_REF}"; then
        git -C "${WORK_DIR}" checkout -q -f FETCH_HEAD
    else
        log "更新失败，重新克隆上游副本。"
        rm -rf "${WORK_DIR}"
        clone_upstream
    fi
else
    clone_upstream
fi

[ -f "${WORK_DIR}/scripts/build.sh" ] || die "上游 YAOF 中找不到 scripts/build.sh"
[ -d "${WORK_DIR}/profiles" ] || die "上游 YAOF 中找不到 profiles 目录"

log "覆盖本项目的 profiles/ 与 files/ ..."
mkdir -p "${WORK_DIR}/profiles" "${WORK_DIR}/files"
cp -af "${ROOT_DIR}/profiles/." "${WORK_DIR}/profiles/"
cp -af "${ROOT_DIR}/files/." "${WORK_DIR}/files/"

# 动态替换固件文件名前缀，避免与上游 YAOF 固件混淆。
BUILD_SH="${WORK_DIR}/scripts/build.sh"
if grep -q 'out_name="YAOF-' "${BUILD_SH}"; then
    sed -i 's/out_name="YAOF-/out_name="NanoPi-YAOF-/' "${BUILD_SH}"
    log "已修改固件文件名前缀：YAOF- -> NanoPi-YAOF-"
else
    log "未找到固件文件名前缀，跳过替换（上游脚本可能已调整）"
fi

UPSTREAM_COMMIT="$(git -C "${WORK_DIR}" rev-parse --short HEAD)"
{
    echo "YAOF_REPO=${YAOF_REPO}"
    echo "YAOF_REF=${REQUESTED_REF:-latest}"
    echo "YAOF_COMMIT=${UPSTREAM_COMMIT}"
    echo "PREPARED_AT=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "${WORK_DIR}/.prepare-info"

log "上游 YAOF 已准备完成，提交：${UPSTREAM_COMMIT}"
log "构建目录：${WORK_DIR}"
