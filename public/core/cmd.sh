# shellcheck shell=bash

bk_has_cmd() {
    local path

    # Bash can resolve a non-executable file in PATH. Non-file commands produce no path.
    path="$(type -p -- "$1" && printf .)" || return 1
    if [[ "${path}" == '.' ]]; then
        return 0
    fi
    path="${path%$'\n.'}"
    if [[ -f "${path}" && -x "${path}" ]]; then
        return 0
    fi

    # In these modes Bash retries PATH when a cached executable disappears.
    if shopt -q checkhash || shopt -qo posix; then
        type -ap -- "$1" >/dev/null
    else
        return 1
    fi
}

# Reports every missing command at once.
bk_require_cmd() {
    local name
    local missing=()

    for name in "$@"; do
        bk_has_cmd "${name}" || missing+=("${name}")
    done

    if ((${#missing[@]} > 0)); then
        local IFS=' '
        bk_die "Missing required commands: ${missing[*]}"
    fi
}
