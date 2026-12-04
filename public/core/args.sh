# shellcheck shell=bash

# Usage inside an option loop: --out) bk_need_value "$@"; out="$2"; shift 2 ;;
bk_need_value() {
    if (($# < 2)); then
        bk_die_usage "Option requires a value: $1"
    fi
}

# Usage: bk_has_flag FLAG "$@"
# Exact match; stops at '--'.
bk_has_flag() {
    local flag="$1"
    local arg

    shift
    for arg in "$@"; do
        if [[ "${arg}" == '--' ]]; then
            return 1
        fi
        if test "${arg}" = "${flag}"; then
            return 0
        fi
    done

    return 1
}
