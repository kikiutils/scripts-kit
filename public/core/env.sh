# shellcheck shell=bash

# Reports every unset or empty variable at once.
bk_require_env() {
    local _bk_name
    local _bk_missing=()

    for _bk_name in "$@"; do
        if [[ -z "${!_bk_name:-}" ]]; then
            _bk_missing+=("${_bk_name}")
        fi
    done

    if ((${#_bk_missing[@]} > 0)); then
        local IFS=' '
        bk_die "Missing required environment variables: ${_bk_missing[*]}"
    fi
}

# Usage: bk_env_bool NAME [DEFAULT=false]
# Succeeds for 1/true/yes/on, fails for 0/false/no/off/empty; exits on any other value.
bk_env_bool() {
    local value="${!1-${2:-false}}"

    case "${value,,}" in
    1 | true | yes | on) return 0 ;;
    0 | false | no | off | '') return 1 ;;
    esac

    bk_die "Invalid boolean in $1: ${value}"
}

# Usage: bk_path_prepend DIR [VAR=PATH]
# Prepends DIR unless already present, and exports VAR.
bk_path_prepend() {
    local -n _bk_ref_path="${2:-PATH}"
    local _bk_entries=":${_bk_ref_path:-}:"

    if [[ "${_bk_entries#*":$1:"}" == "${_bk_entries}" ]]; then
        _bk_ref_path="$1${_bk_ref_path:+:${_bk_ref_path}}"
    fi

    export "${2:-PATH}"
}
