#!/usr/bin/env bash
set -euo pipefail

INSTALL_USER='nobody'
INSTALL_GROUP='nogroup'
ADMIN_PASS='litespeed'
LSDIR='/usr/local/lsws'
LSWS_MAIN='6'
LSWS_VERSION=''
ARCH='x86_64'

usage() {
    cat <<'USAGE'
Usage:
  lsws-install.sh --lsws <version> [--arch x86_64|aarch64]

Options:
  -L, --lsws <version>   LiteSpeed Web Server version (required)
  -a, --arch <arch>      Target package architecture, default: x86_64
  -h, --help             Show this help

Example:
  bash lsws-install.sh --lsws 6.3.4 --arch aarch64
USAGE
}

log() {
    printf '%s\n' "$*"
}

error() {
    printf 'Error: %s\n' "$*" >&2
}

require_command() {
    local command_name="$1"
    if ! command -v "$command_name" >/dev/null 2>&1; then
        error "Required command not found: ${command_name}"
        exit 1
    fi
}

parse_args() {
    if (($# == 0)); then
        error 'Missing required arguments.'
        usage
        exit 1
    fi

    while (($# > 0)); do
        case "$1" in
            -h|-H|-help|--help)
                usage
                exit 0
                ;;
            -l|-L|-lsws|--lsws)
                shift
                if (($# == 0)); then
                    error "--lsws requires a value"
                    usage
                    exit 1
                fi
                LSWS_VERSION="$1"
                ;;
            -a|-A|-arch|--arch)
                shift
                if (($# == 0)); then
                    error "--arch requires a value"
                    usage
                    exit 1
                fi
                ARCH="$1"
                ;;
            *)
                error "Unknown option: $1"
                usage
                exit 1
                ;;
        esac
        shift
    done

    if [[ -z "$LSWS_VERSION" ]]; then
        error "--lsws is required"
        usage
        exit 1
    fi

    if [[ "$ARCH" != 'x86_64' && "$ARCH" != 'aarch64' ]]; then
        error "Unsupported --arch value: ${ARCH}. Use x86_64 or aarch64."
        exit 1
    fi
}

basic_install() {
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y net-tools apt-utils openssl
}

add_trial() {
    wget -q --no-check-certificate 'http://license.litespeedtech.com/reseller/trial.key'
}

del_trial() {
    rm -f "${LSDIR}/conf/trial.key"*
}

get_main_ver() {
    LSWS_MAIN="${LSWS_VERSION%%.*}"
    if [[ -z "$LSWS_MAIN" ]]; then
        error "Unable to derive major version from --lsws ${LSWS_VERSION}"
        exit 1
    fi
}

lsws_download() {
    local archive="lsws-${LSWS_VERSION}-ent-${ARCH}-linux.tar.gz"
    local package_url="https://www.litespeedtech.com/packages/${LSWS_MAIN}.0/${archive}"

    wget -q --no-check-certificate "$package_url"
    tar xzf "$archive"
    rm -f "$archive"

    if [[ ! -d "lsws-${LSWS_VERSION}" ]]; then
        error "Downloaded package does not contain lsws-${LSWS_VERSION} directory"
        exit 1
    fi

    cd "lsws-${LSWS_VERSION}"
    add_trial
}

update_install() {
    sed -i '/^license$/d' install.sh
    sed -i 's/read TMPS/TMPS=0/g' install.sh
    sed -i 's/read TMP_YN/TMP_YN=N/g' install.sh
}

update_function() {
    sed -i '/read [A-Z]/d' functions.sh
    sed -i "s/HTTP_PORT=\\\$TMP_PORT/HTTP_PORT=8080/g" functions.sh
    sed -i "s/ADMIN_PORT=\\\$TMP_PORT/ADMIN_PORT=7080/g" functions.sh

    if ! awk \
        -v admin_pass="$ADMIN_PASS" \
        -v install_user="$INSTALL_USER" \
        -v install_group="$INSTALL_GROUP" '
        /^license\(\)/ && inserted == 0 {
            print "PASS_ONE=" admin_pass
            print "PASS_TWO=" admin_pass
            print "TMP_USER=" install_user
            print "TMP_GROUP=" install_group
            print "TMP_PORT=\"\""
            print "TMP_DEST=\"\""
            print "ADMIN_USER=\"\""
            print "ADMIN_EMAIL=\"\""
            inserted = 1
        }
        { print }
        END {
            if (inserted == 0) {
                exit 1
            }
        }
    ' functions.sh > functions.sh.tmp; then
        rm -f functions.sh.tmp
        error 'Unable to update functions.sh; expected license() function not found.'
        exit 1
    fi

    mv functions.sh.tmp functions.sh
}

gen_selfsigned_cert() {
    local key_name="${LSDIR}/admin/conf/webadmin.key"
    local cert_name="${LSDIR}/admin/conf/webadmin.crt"

    openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
        -keyout "$key_name" \
        -out "$cert_name" <<'CSRCONF'
US
NJ
Virtual
docker
Testing
webadmin
.
.
.
CSRCONF
}

rpm_install() {
    log 'Install LiteSpeed repo ...'
    wget -O - 'http://rpms.litespeedtech.com/debian/enable_lst_debian_repo.sh' | bash >/dev/null 2>&1
}

check_version() {
    local version_file='/usr/local/lsws/VERSION'

    if [[ ! -f "$version_file" ]]; then
        error "LiteSpeed version file not found at ${version_file}"
        exit 1
    fi

    log "Version: $(<"$version_file")"
}

run_install() {
    log 'Main LSWS install ...'
    /bin/bash install.sh >/dev/null 2>&1
    log 'Main LSWS install finished.'
}

lsws_restart() {
    "${LSDIR}/bin/lswsctrl" start
}

main() {
    parse_args "$@"
    require_command apt-get
    require_command wget
    require_command tar
    require_command sed
    require_command awk
    require_command openssl

    basic_install
    get_main_ver
    lsws_download
    update_install
    update_function
    run_install
    lsws_restart
    gen_selfsigned_cert
    rpm_install
    check_version
    del_trial
}

main "$@"
