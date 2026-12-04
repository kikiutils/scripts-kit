# shellcheck shell=bash

# Global because the EXIT trap runs after the registering function's locals are gone.
_BK_CLEANUP=()

# Register from the main shell, not inside $(...), or the entry is lost with the subshell.
bk_cleanup_add_path() {
    local parent
    local path="$1"

    if [[ -n "${path}" ]]; then
        while [[ "${path}" == ?*/ ]]; do
            path="${path%/}"
        done
        case "${path##*/}" in
        '' | . | ..)
            bk_error "Refusing to register cleanup for: $1"
            return 1
            ;;
        esac
        if [[ "${path}" != */* ]]; then
            path="./${path}"
        fi
        # Pin the parent at registration so switching a directory symlink cannot redirect cleanup.
        _bk_resolve_path parent "${path%/*}/" || return
        _BK_CLEANUP+=("${BASHPID}:path:${parent%/}/${path##*/}")
    fi
}

# Usage: bk_cleanup_add_fn FUNCTION  (called without arguments)
bk_cleanup_add_fn() {
    _BK_CLEANUP+=("${BASHPID}:fn:$1")
}

# EXIT handler installed by main: trap bk_cleanup_run EXIT
# Callbacks run in the registering shell so they can wait for its children. They must return to continue cleanup.
bk_cleanup_run() {
    local _bk_status=$?
    local _bk_entry
    local _bk_entries=()

    while ((${#_bk_entries[@]} || ${#_BK_CLEANUP[@]})); do
        # A callback can register more work or explicitly drain its own registrations.
        _bk_entries+=("${_BK_CLEANUP[@]}")
        _BK_CLEANUP=()
        _bk_entry="${_bk_entries[-1]}"
        unset '_bk_entries[-1]'
        # A subshell inherits the registry, including resources its parent still needs.
        if [[ "${_bk_entry%%:*}" != "${BASHPID}" ]]; then
            break
        fi
        _bk_entry="${_bk_entry#*:}"
        case "${_bk_entry}" in
        path:*) _bk_remove_paths "${_bk_entry#path:}" || (bk_warn "Failed to remove: ${_bk_entry#path:}") ;;
        fn:*) "${_bk_entry#fn:}" || (bk_warn "Cleanup failed: ${_bk_entry#fn:}") ;;
        esac || continue
    done

    return "${_bk_status}"
}

# Staging directories retain inherited setgid so published files get the destination parent's group.
_bk_mktemp_dir() {
    local -n _bk_ref_dir="$1"
    local _bk_args=(-d --)

    if [[ -n "${2:-}" ]]; then
        _bk_args+=("${2%/}/tmp.XXXXXXXXXX")
    fi

    _bk_ref_dir="$(umask 077 && mktemp "${_bk_args[@]}")" || return
    bk_cleanup_add_path "${_bk_ref_dir}"
}

# Usage: bk_mktemp_dir OUT_VAR [PARENT]
# Creates a 0700 directory removed on exit; PARENT keeps it on the target filesystem for atomic mv.
bk_mktemp_dir() {
    local -n _bk_ref_dir="$1"

    _bk_mktemp_dir "$@" || return
    # New directories can inherit setgid even with an owner-only creation mode.
    if [[ -g "${_bk_ref_dir}" ]]; then
        chmod -- g-s "${_bk_ref_dir}"
    fi
}

# Usage: bk_mktemp_file OUT_VAR [PARENT]
# Creates a 0600 file removed on exit.
bk_mktemp_file() {
    local -n _bk_ref_file="$1"
    local _bk_args=(--)

    if [[ -n "${2:-}" ]]; then
        _bk_args+=("${2%/}/tmp.XXXXXXXXXX")
    fi

    _bk_ref_file="$(umask 077 && mktemp "${_bk_args[@]}")" || return
    bk_cleanup_add_path "${_bk_ref_file}"
}
