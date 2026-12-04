# shellcheck shell=bash

# Every level goes to stderr so stdout stays reserved for return values.
_bk_log() {
    local color="$1"
    local level="$2"
    local message="$3"
    local name="${BK_LOG_NAME:-${0##*/}}"
    local reset=''

    if [[ -t 2 && -z "${NO_COLOR:-}" && "${TERM:-}" != dumb ]]; then
        reset=$'\033[0m'
    else
        color=''
    fi

    printf '%s[%s] %s:%s %s\n' "${color}" "${name%.sh}" "${level}" "${reset}" "${message}" >&2
}

bk_debug() {
    case "${VERBOSE:-}" in
    1 | yes | true) _bk_log $'\033[1;34m' DEBUG "$1" ;;
    esac
}

bk_info() {
    _bk_log $'\033[1;36m' INFO "$1"
}

bk_success() {
    _bk_log $'\033[1;32m' SUCCESS "$1"
}

bk_warn() {
    _bk_log $'\033[1;33m' WARN "$1"
}

bk_error() {
    _bk_log $'\033[1;31m' ERROR "$1"
}

# Usage: bk_die MSG [CODE=1]
bk_die() {
    local code="${2:-1}"

    # A closed stderr or SIGPIPE while reporting the error must preserve its exit code.
    (bk_error "$1") || exit "${code}"
    exit "${code}"
}

# For scripts that accept arguments and provide --help.
bk_die_usage() {
    bk_die "$1 (run with --help for usage)" 2
}
