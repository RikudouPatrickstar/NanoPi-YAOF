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
REMOVE_FILE="${ROOT_DIR}/config/removed-components.txt"

log() {
    printf '[%s] %s\n' "$(date +'%T')" "$*"
}

die() {
    printf '[%s] 错误：%s\n' "$(date +'%T')" "$*" >&2
    exit 1
}

[ -f "${REMOVE_FILE}" ] || die "找不到组件移除规则：${REMOVE_FILE}"
command -v git >/dev/null 2>&1 || die "未找到 git，请先安装 git"
command -v awk >/dev/null 2>&1 || die "未找到 awk，请先安装 gawk"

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

# 读取组件移除规则，忽略空行与注释。
REMOVE_PATTERNS=()
while IFS= read -r line; do
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [ -z "${line}" ] && continue
    case "${line}" in
        \#*) continue ;;
    esac
    REMOVE_PATTERNS+=("${line}")
done < "${REMOVE_FILE}"

[ "${#REMOVE_PATTERNS[@]}" -gt 0 ] || die "组件移除规则为空：${REMOVE_FILE}"
COMBINED_PATTERN="$(IFS='|'; echo "${REMOVE_PATTERNS[*]}")"

log "按规则过滤上游软件包清单 ..."
shopt -s nullglob
for profile in "${WORK_DIR}"/profiles/packages.*; do
    before_count="$(wc -l < "${profile}")"
    temp_file="$(mktemp)"
    awk -v pattern="${COMBINED_PATTERN}" '
        /^[[:space:]]*#/ || /^[[:space:]]*$/ { print; next }
        tolower($0) ~ tolower(pattern) { next }
        { print }
    ' "${profile}" > "${temp_file}"
    mv -f "${temp_file}" "${profile}"
    after_count="$(wc -l < "${profile}")"
    log "过滤 $(basename "${profile}")：移除 $((before_count - after_count)) 行"
done
shopt -u nullglob

# 再次确认软件包清单中不包含被移除的组件。
shopt -s nullglob
for profile in "${WORK_DIR}"/profiles/packages.*; do
    if awk -v pattern="${COMBINED_PATTERN}" '
        /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
        tolower($0) ~ tolower(pattern) { found = 1; exit }
        END { exit(found ? 0 : 1) }
    ' "${profile}"; then
        die "软件包清单中仍存在被移除的组件：${profile}"
    fi
done
shopt -u nullglob

# 动态替换固件文件名前缀，避免与上游 YAOF 固件混淆。
BUILD_SH="${WORK_DIR}/scripts/build.sh"
if grep -q 'out_name="YAOF-' "${BUILD_SH}"; then
    sed -i 's/out_name="YAOF-/out_name="NanoPi-YAOF-/' "${BUILD_SH}"
    log "已修改固件文件名前缀：YAOF- -> NanoPi-YAOF-"
else
    log "未找到固件文件名前缀，跳过替换（上游脚本可能已调整）"
fi

# 移除上游 files/ 中与被移除组件同名的配置目录。
for name in homeproxy honk dae daeuniverse wireguard zerotier ddns upnp 3cat; do
    rm -rf "${WORK_DIR}/files/etc/config/${name}"
done

UPSTREAM_COMMIT="$(git -C "${WORK_DIR}" rev-parse --short HEAD)"
{
    echo "YAOF_REPO=${YAOF_REPO}"
    echo "YAOF_REF=${REQUESTED_REF:-latest}"
    echo "YAOF_COMMIT=${UPSTREAM_COMMIT}"
    echo "PREPARED_AT=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "${WORK_DIR}/.prepare-info"

log "上游 YAOF 已准备完成，提交：${UPSTREAM_COMMIT}"
log "构建目录：${WORK_DIR}"
