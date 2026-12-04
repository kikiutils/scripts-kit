# shellcheck shell=bash

# Global because the EXIT trap runs after the registering function's locals are gone.
_BK_CLEANUP=()

# Register from the main shell, not inside $(...), or the entry is lost with the subshell.
bk_cleanup_add_path() {
    local path="$1"

    if [[ -n "${path}" ]]; then
        _bk_anchor_path path || return
        _BK_CLEANUP+=("path:${path}")
    fi
}

# Usage: bk_cleanup_add_fn FUNCTION  (called without arguments)
bk_cleanup_add_fn() {
    _BK_CLEANUP+=("fn:$1")
}

# EXIT handler installed by main: trap bk_cleanup_run EXIT
# Runs entries in reverse order; a failing entry only warns.
bk_cleanup_run() {
    local _bk_status=$?
    local _bk_entry
    local _bk_i

    for ((_bk_i = ${#_BK_CLEANUP[@]} - 1; _bk_i >= 0; _bk_i--)); do
        _bk_entry="${_BK_CLEANUP[_bk_i]}"
        case "${_bk_entry}" in
        path:*) rm -rf -- "${_bk_entry#path:}" || bk_warn "Failed to remove: ${_bk_entry#path:}" ;;
        fn:*) "${_bk_entry#fn:}" || bk_warn "Cleanup failed: ${_bk_entry#fn:}" ;;
        esac
    done

    return "${_bk_status}"
}

# Usage: bk_mktemp_dir OUT_VAR [PARENT]
# Creates a 0700 directory removed on exit; PARENT keeps it on the target filesystem for atomic mv.
bk_mktemp_dir() {
    local -n _bk_ref_dir="$1"
    local _bk_args=(-d --)

    if [[ -n "${2:-}" ]]; then
        _bk_args+=("${2%/}/tmp.XXXXXXXXXX")
    fi

    _bk_ref_dir="$(mktemp "${_bk_args[@]}")" || return
    bk_cleanup_add_path "${_bk_ref_dir}"
}

# Usage: bk_mktemp_file OUT_VAR [PARENT]
# Creates a 0600 file removed on exit.
bk_mktemp_file() {
    local -n _bk_ref_file="$1"
    local _bk_args=(--)

    if [[ -n "${2:-}" ]]; then
        _bk_args+=("${2%/}/tmp.XXXXXXXXXX")
    fi

    _bk_ref_file="$(mktemp "${_bk_args[@]}")" || return
    bk_cleanup_add_path "${_bk_ref_file}"
}
