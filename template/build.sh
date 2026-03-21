#!/usr/bin/env bash
set -euo pipefail

LSWS_VERSION=""
PHP_VERSION=""
PUSH=false
TAG=""
BUILDER="litespeedtech"
REPO="litespeed"
ARCHES="linux/amd64"
BUILD_PLATFORM=""
UBUNTU_VERSION="24.04"

usage() {
    cat <<'USAGE'
Usage:
  build.sh --lsws <version> --php <lsphpXX|lsphpX.Y> [options]

Options:
  -L, --lsws <version>   LiteSpeed Web Server version (required)
  -P, --php <version>    PHP package name (required), for example lsphp84 or lsphp8.4
  -a, --arch <list>      Target platform list for push, default: linux/amd64
  -t, --tag <tag>        Override pushed tag (used only with --push)
      --push             Push image to registry after tests
  -h, --help             Show this help

Examples:
  bash build.sh --lsws 6.3.4 --php lsphp84
  bash build.sh --lsws 6.3.4 --php lsphp8.4 --push --arch linux/amd64,linux/arm64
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

normalize_php_version() {
    local raw_version="$1"

    if [[ "$raw_version" =~ ^lsphp([0-9]+)\.([0-9]+)$ ]]; then
        printf 'lsphp%s%s\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
        return
    fi

    printf '%s\n' "$raw_version"
}

parse_args() {
    local raw_php_version=""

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
            -p|-P|-php|--php)
                shift
                if (($# == 0)); then
                    error "--php requires a value"
                    usage
                    exit 1
                fi
                raw_php_version="$1"
                PHP_VERSION="$(normalize_php_version "$raw_php_version")"
                if [[ "$raw_php_version" != "$PHP_VERSION" ]]; then
                    log "Normalize PHP version: ${raw_php_version} -> ${PHP_VERSION}"
                fi
                ;;
            -t|-T|-tag|-TAG|--tag)
                shift
                if (($# == 0)); then
                    error "--tag requires a value"
                    usage
                    exit 1
                fi
                TAG="$1"
                ;;
            -a|-A|-arch|--arch)
                shift
                if (($# == 0)); then
                    error "--arch requires a value"
                    usage
                    exit 1
                fi
                ARCHES="$1"
                ;;
            --push)
                PUSH=true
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

    if [[ -z "$PHP_VERSION" ]]; then
        error "--php is required"
        usage
        exit 1
    fi

    if [[ -n "$TAG" && "$PUSH" != true ]]; then
        log 'Notice: --tag is ignored unless --push is also provided.'
    fi
}

resolve_build_platform() {
    BUILD_PLATFORM="${ARCHES%%,*}"
    if [[ -z "$BUILD_PLATFORM" ]]; then
        error "--arch must include at least one platform"
        exit 1
    fi

    if [[ "$ARCHES" == *,* ]]; then
        log "Notice: local build/test will use ${BUILD_PLATFORM}; --push uses full list ${ARCHES}."
    fi
}

resolve_ubuntu_version() {
    if [[ "$PHP_VERSION" == lsphp7* ]]; then
        UBUNTU_VERSION="22.04"
    else
        UBUNTU_VERSION="24.04"
    fi
}

build_image() {
    log "Build image: ${LSWS_VERSION} ${PHP_VERSION}"
    log "Use platform: ${BUILD_PLATFORM}, Ubuntu: ${UBUNTU_VERSION}"

    docker buildx build . \
        --platform "$BUILD_PLATFORM" \
        --tag "${BUILDER}/${REPO}:${LSWS_VERSION}-${PHP_VERSION}" \
        --build-arg LSWS_VERSION="$LSWS_VERSION" \
        --build-arg PHP_VERSION="$PHP_VERSION" \
        --build-arg UBUNTU_VERSION="$UBUNTU_VERSION" \
        --load
}

test_image() {
    local image_id="${BUILDER}/${REPO}:${LSWS_VERSION}-${PHP_VERSION}"
    local container_id=""
    local http_code=""
    local https_code=""

    container_id="$(docker run -d --platform "$BUILD_PLATFORM" "$image_id")"

    cleanup_test_container() {
        docker rm -f "$container_id" >/dev/null 2>&1 || true
    }
    trap cleanup_test_container EXIT

    sleep 1
    docker exec -i "$container_id" su -c 'mkdir -p /var/www/vhosts/localhost/html/ \
        && echo "<?php phpinfo();" > /var/www/vhosts/localhost/html/index.php \
        && /usr/local/lsws/bin/lswsctrl restart >/dev/null'

    http_code="$(docker exec -i "$container_id" curl -s -o /dev/null -Ik -w '%{http_code}' http://localhost)"
    https_code="$(docker exec -i "$container_id" curl -s -o /dev/null -Ik -w '%{http_code}' https://localhost)"

    if [[ "$http_code" != "200" || "$https_code" != "200" ]]; then
        error 'Test failed.'
        error "http://localhost returned ${http_code}"
        error "https://localhost returned ${https_code}"
        exit 1
    fi

    cleanup_test_container
    trap - EXIT
    log 'Tests passed.'
}

push_image() {
    local push_tag="${LSWS_VERSION}-${PHP_VERSION}"

    if [[ "$PUSH" != true ]]; then
        log 'Notice: skip push (--push not provided).'
        return
    fi

    if [[ -n "$TAG" ]]; then
        push_tag="$TAG"
    fi

    docker buildx build . \
        --platform "$ARCHES" \
        --tag "${BUILDER}/${REPO}:${push_tag}" \
        --build-arg LSWS_VERSION="$LSWS_VERSION" \
        --build-arg PHP_VERSION="$PHP_VERSION" \
        --build-arg UBUNTU_VERSION="$UBUNTU_VERSION" \
        --push
}

main() {
    require_command docker
    parse_args "$@"
    resolve_build_platform
    resolve_ubuntu_version
    build_image
    test_image
    push_image
}

main "$@"
