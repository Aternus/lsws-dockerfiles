#!/usr/bin/env bash
set -euo pipefail

LSDIR='/usr/local/lsws'

log() {
    printf '%s\n' "$*"
}

error() {
    printf 'Error: %s\n' "$*" >&2
}

require_dir() {
    local dir_path="$1"
    if [[ ! -d "$dir_path" ]]; then
        error "Required directory not found: ${dir_path}"
        exit 1
    fi
}

require_file() {
    local file_path="$1"
    if [[ ! -f "$file_path" ]]; then
        error "Required file not found: ${file_path}"
        exit 1
    fi
}

dir_is_empty() {
    local dir_path="$1"
    [[ -z "$(find "$dir_path" -mindepth 1 -maxdepth 1 -print -quit)" ]]
}

sync_default_configs() {
    if dir_is_empty "${LSDIR}/conf/"; then
        log 'LSWS main config is empty; restoring defaults.'
        cp -R "${LSDIR}/.conf/." "${LSDIR}/conf/"
    fi

    if dir_is_empty "${LSDIR}/admin/conf/"; then
        log 'LSWS admin config is empty; restoring defaults.'
        cp -R "${LSDIR}/admin/.conf/." "${LSDIR}/admin/conf/"
    fi
}

ensure_trial_key() {
    if [[ -e "${LSDIR}/conf/serial.no" || -e "${LSDIR}/conf/license.key" ]]; then
        return
    fi

    log 'No LSWS license key detected; requesting trial key.'
    rm -f "${LSDIR}/conf/trial.key"*
    wget -P "${LSDIR}/conf/" 'http://license.litespeedtech.com/reseller/trial.key'
}

apply_permissions() {
    chown 994:994 "${LSDIR}/conf/" -R
    chown 994:1001 "${LSDIR}/admin/conf/" -R

    mkdir -p "${LSDIR}/admin/tmp"
    chown 994:1001 "${LSDIR}/admin/tmp/" -R
    chmod 770 "${LSDIR}/admin/tmp/"
}

is_lsws_running() {
    "${LSDIR}/bin/lswsctrl" status | grep -qE 'litespeed is running with PID [0-9]+'
}

main() {
    require_dir "${LSDIR}/conf"
    require_dir "${LSDIR}/.conf"
    require_dir "${LSDIR}/admin/conf"
    require_dir "${LSDIR}/admin/.conf"
    require_file "${LSDIR}/bin/lswsctrl"

    sync_default_configs
    ensure_trial_key
    apply_permissions

    "${LSDIR}/bin/lswsctrl" start

    if (($# > 0)); then
        "$@"
    fi

    while is_lsws_running; do
        sleep 60
    done

    error 'LiteSpeed process stopped.'
    exit 1
}

main "$@"
