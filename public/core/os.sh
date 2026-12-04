# shellcheck shell=bash

# Prints linux, macos, windows or unknown.
bk_os() {
    case "${OSTYPE}" in
    linux*) printf 'linux\n' ;;
    darwin*) printf 'macos\n' ;;
    cygwin* | msys* | win32) printf 'windows\n' ;;
    *) printf 'unknown\n' ;;
    esac
}

bk_is_os() {
    local os

    os="$(bk_os)"
    [[ "${os}" == "$1" ]]
}

# Prints x86_64, aarch64, armv7 or the raw machine name.
bk_arch() {
    local machine

    # $HOSTTYPE is fixed at bash build time, so it cannot detect the running machine.
    machine="$(uname -m)" || return
    case "${machine}" in
    x86_64 | amd64) printf 'x86_64\n' ;;
    aarch64 | arm64) printf 'aarch64\n' ;;
    armv7*) printf 'armv7\n' ;;
    *) printf '%s\n' "${machine}" ;;
    esac
}

# Usage: bk_platform_pick OS:ARCH=VALUE...
# Prints the VALUE for the current platform.
bk_platform_pick() {
    local arch
    local entry
    local os

    os="$(bk_os)"
    arch="$(bk_arch)" || return
    for entry in "$@"; do
        if [[ "${entry%%=*}" == "${os}:${arch}" ]]; then
            printf '%s\n' "${entry#*=}"
            return
        fi
    done

    bk_error "Unsupported platform: ${os}:${arch}"
    return 1
}

# Usage: bk_require_platform OS:ARCH...  (ARCH may be *)
bk_require_platform() {
    local arch
    local entry
    local os

    os="$(bk_os)"
    arch="$(bk_arch)" || bk_die 'Cannot determine machine architecture'
    for entry in "$@"; do
        if [[ "${entry}" == "${os}:${arch}" || "${entry}" == "${os}:*" ]]; then
            return 0
        fi
    done

    bk_die "Unsupported platform: ${os}:${arch}"
}

# Prints one os-release field without leaking its variables into the caller.
bk_os_release() {
    local file='/etc/os-release'

    if [[ ! -e "${file}" ]]; then
        file='/usr/lib/os-release'
    fi

    # Caller variables (including readonly fields such as VERSION) must not affect the file.
    # shellcheck disable=SC2016
    env -i "${BASH}" -c '
        unset -v -- "$2" && source "$1" && [[ -n "${!2:-}" ]] && printf "%s\n" "${!2}"
    ' _ "${file}" "$1"
}

# Usage: bk_require_os_release [--codename] ID:VERSION...  (VERSION may be *)
bk_require_os_release() {
    local entry
    local id
    local pretty
    local version
    local field='VERSION_ID'

    if [[ "$1" == '--codename' ]]; then
        field='VERSION_CODENAME'
        shift
    fi

    id="$(bk_os_release ID)" || bk_die 'Cannot read the OS release ID'
    version="$(bk_os_release "${field}")" || version=''
    for entry in "$@"; do
        if [[ "${entry}" == "${id}:${version}" || "${entry}" == "${id}:*" ]]; then
            return 0
        fi
    done

    pretty="$(bk_os_release PRETTY_NAME)" || pretty="${id} ${version}"
    bk_die "Unsupported OS: ${pretty}"
}

bk_is_root() {
    ((EUID == 0))
}

# Usage: bk_require_root "$@"  (the arguments are shown in the rerun hint)
bk_require_root() {
    local command

    if ! bk_is_root; then
        printf -v command '%q ' "$0" "$@"
        bk_die "Root privileges required; rerun as root: ${command% }"
    fi
}

bk_require_not_root() {
    if bk_is_root; then
        bk_die 'Do not run this script as root'
    fi
}

# Usage: bk_cpu_count [--max N]
# Prints the usable CPU count, capped by the cgroup v2 quota on Linux.
bk_cpu_count() {
    local count
    local os
    local period
    local quota
    local limit
    local cgroup=''
    local line
    local file

    os="$(bk_os)"
    if [[ "${os}" == 'macos' ]]; then
        count="$(sysctl -n hw.ncpu)" || return
    else
        count="$(nproc)" || return
    fi

    if [[ -r /sys/fs/cgroup/cgroup.controllers ]]; then
        while IFS= read -r line; do
            if [[ "${line}" == 0::/* && "${line}/" != *'/../'* ]]; then
                cgroup="${line#0::}"
                break
            fi
        done </proc/self/cgroup

        # A parent quota also limits children whose own cpu.max is "max".
        cgroup="${cgroup%/}"
        while :; do
            file="/sys/fs/cgroup${cgroup}/cpu.max"
            if [[ -r "${file}" ]]; then
                IFS=' ' read -r quota period <"${file}" || return
                if [[ "${quota}" != 'max' ]]; then
                    limit=$(((quota + period - 1) / period))
                    if ((limit < count)); then
                        count="${limit}"
                    fi
                fi
            fi
            if [[ -z "${cgroup}" ]]; then
                break
            fi
            cgroup="${cgroup%/*}"
        done
    fi

    if [[ "${1:-}" == '--max' ]]; then
        limit="${2:-}"
        limit="${limit#"${limit%%[!0]*}"}"
        if [[ -z "${limit}" || "${limit}" == *[!0-9]* ]]; then
            bk_error '--max requires a positive CPU count'
            return 1
        fi
        # A longer decimal cap cannot reduce count and may overflow Bash arithmetic.
        if ((${#limit} <= ${#count} && limit < count)); then
            count="${limit}"
        fi
    fi

    printf '%s\n' "${count}"
}
