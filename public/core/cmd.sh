# shellcheck shell=bash

bk_has_cmd() {
    command -v -- "$1" >/dev/null
}

# Reports every missing command at once.
bk_require_cmd() {
    local name
    local missing=()

    for name in "$@"; do
        bk_has_cmd "${name}" || missing+=("${name}")
    done

    if ((${#missing[@]} > 0)); then
        bk_die "Missing required commands: ${missing[*]}"
    fi
}
