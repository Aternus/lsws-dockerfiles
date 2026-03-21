#!/usr/bin/env bash
set -euo pipefail

LS_FD='/usr/local/lsws'
WEBCF="${LS_FD}/conf/httpd_config.xml"
VHCF="${LS_FD}/conf/templates/docker.xml"
PHP_VER=''

usage() {
    cat <<'USAGE'
Usage:
  setup_docker.sh <lsphpXX|lsphpX.Y>

Example:
  setup_docker.sh lsphp84
USAGE
}

log() {
    printf '%s\n' "$*"
}

error() {
    printf 'Error: %s\n' "$*" >&2
}

normalize_php_version() {
    local raw_version="$1"

    if [[ "$raw_version" =~ ^lsphp([0-9]+)\.([0-9]+)$ ]]; then
        printf 'lsphp%s%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
        return
    fi

    printf '%s\n' "$raw_version"
}

parse_args() {
    if (($# != 1)); then
        error 'setup_docker.sh requires a PHP version argument.'
        usage
        exit 1
    fi

    if [[ "$1" == '-h' || "$1" == '--help' ]]; then
        usage
        exit 0
    fi

    PHP_VER="$(normalize_php_version "$1")"
    if [[ ! "$PHP_VER" =~ ^lsphp[0-9]+$ ]]; then
        error "Unsupported PHP version format: $1"
        error 'Expected values like lsphp84 or lsphp8.4.'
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

cleanup_listener() {
    local first_line_num=''
    local last_line_num=''

    log 'Removing default listeners from server config'

    if ! grep -q '<listener>' "$WEBCF"; then
        log 'Notice: no <listener> block found in server config; skipping removal.'
        return
    fi

    first_line_num="$(grep -n -m 1 '<listener>' "$WEBCF" | cut -d ':' -f 1)"
    last_line_num="$(grep -n '</listener>' "$WEBCF" | tail -n 1 | cut -d ':' -f 1)"

    sed -i "${first_line_num},${last_line_num}d" "$WEBCF"
}

update_listener() {
    sed -i '/<listenerList>/a\
    <listener> \
      <name>HTTP</name> \
      <address>*:80</address> \
      <secure>0</secure> \
    </listener> \
    <listener> \
      <name>HTTPS</name> \
      <address>*:443</address> \
      <reusePort>1</reusePort> \
      <secure>1</secure> \
      <keyFile>/usr/local/lsws/admin/conf/webadmin.key</keyFile> \
      <certFile>/usr/local/lsws/admin/conf/webadmin.crt</certFile> \
    </listener>
' "$WEBCF"
}

update_template() {
    sed -i "/<vhTemplateList>/a\\
    <vhTemplate> \\
      <name>docker</name> \\
      <templateFile>\\\$SERVER_ROOT/conf/templates/docker.xml</templateFile> \\
      <listeners>HTTP, HTTPS</listeners> \\
      <member> \\
        <vhName>localhost</vhName> \\
        <vhDomain>*, localhost</vhDomain> \\
      </member> \\
    </vhTemplate>
" "$WEBCF"
}

update_php_path() {
    if grep -Fq 'lsphpver' "$VHCF"; then
        sed -i "s/lsphpver/${PHP_VER}/" "$VHCF"
        return
    fi

    if grep -Fq '/fcgi-bin/lsphp</path>' "$VHCF"; then
        log "Notice: ${VHCF} uses static /fcgi-bin/lsphp path; no placeholder replacement needed."
        return
    fi

    error "Template does not contain supported PHP path markers (lsphpver or /fcgi-bin/lsphp): ${VHCF}"
    exit 1
}

create_doc_dir() {
    mkdir -p /var/www/vhosts/localhost/{html,logs,certs}
    chown 1000:1000 /var/www/vhosts/localhost/ -R
}

main() {
    parse_args "$@"
    require_file "$WEBCF"
    require_file "$VHCF"
    update_php_path
    cleanup_listener
    update_listener
    update_template
    create_doc_dir
}

main "$@"
