# shellcheck shell=bash
# Requires common.sh.

if [[ -v _BK_LOADED_fs_file && "${_BK_LOADED_fs_file@a}" == *r* ]]; then
    return 0
fi
readonly _BK_LOADED_fs_file=1

# Usage: _bk_require_paths LABEL TEST PATH...
_bk_require_paths() {
    local label="$1"
    local test="$2"
    local missing=()
    local path

    shift 2
    for path in "$@"; do
        case "${test}" in
        file) [[ -f "${path}" ]] ;;
        dir) [[ -d "${path}" ]] ;;
        exec) [[ -f "${path}" && -x "${path}" ]] ;;
        esac || missing+=("${path}")
    done

    if ((${#missing[@]} > 0)); then
        local IFS=' '
        bk_die "Missing required ${label}: ${missing[*]}"
    fi
}

# Each reports every missing path at once and exits.
bk_require_file() {
    _bk_require_paths files file "$@"
}

bk_require_dir() {
    _bk_require_paths directories dir "$@"
}

bk_require_exec() {
    _bk_require_paths executables exec "$@"
}

# Returns 0 for a missing or different B, 1 for equal content and >1 on a comparison error.
bk_files_differ() {
    local status=0

    if [[ ! -e "$2" ]]; then
        return 0
    fi
    # cmp treats a lone dash as stdin even after --.
    cmp -s -- "${1/#-/'./-'}" "${2/#-/'./-'}" || status=$?
    case "${status}" in
    0) return 1 ;;
    1) return 0 ;;
    esac
    bk_error "Cannot compare files: $1 and $2"
    return "${status}"
}

# Usage: _bk_file_meta MODE_VAR OWNER_VAR PATH
# Sets the octal mode (with setuid/setgid/sticky bits) and the numeric uid:gid.
_bk_file_meta() {
    local -n _bk_ref_mode="$1"
    local -n _bk_ref_owner="$2"
    local _bk_meta

    if bk_is_os linux; then
        _bk_meta="$(stat -c '%a %u:%g' -- "$3")" || return
    else
        _bk_meta="$(stat -f '%Mp%Lp %u:%g' -- "$3")" || return
    fi
    _bk_ref_mode="${_bk_meta% *}"
    _bk_ref_owner="${_bk_meta#* }"
}

# Usage: bk_install_dir MODE DIR [OWNER[:GROUP]]
# Missing parents follow the umask; an existing DIR also gets MODE and OWNER.
bk_install_dir() {
    # Only the leaf must stay private until chown and chmod finish. Parents follow the umask.
    # shellcheck disable=SC2174
    mkdir -p -m 0700 -- "$2" || return
    if [[ -n "${3:-}" ]]; then
        chown -- "$3" "$2" || return
    fi
    # GNU chmod preserves a directory's setgid/setuid bits with a three- or four-digit mode.
    chmod -- "00$1" "$2"
}

# Usage: _bk_stage_open OUT_VAR DEST
# Keep DEST's basename in a private sibling directory so mv can target its parent unambiguously.
_bk_stage_open() {
    local -n _bk_ref_stage="$1"
    local _bk_dest="$2"
    local _bk_dir
    local _bk_parent='.'

    if [[ -d "${_bk_dest}" || "${_bk_dest}" == */ ]]; then
        bk_error "Destination is a directory: ${_bk_dest}"
        return 1
    fi
    if [[ "${_bk_dest}" == */* ]]; then
        _bk_parent="${_bk_dest%/*}"
        _bk_parent="${_bk_parent:-/}"
    fi

    mkdir -p -- "${_bk_parent}" || return
    _bk_mktemp_dir _bk_dir "${_bk_parent}" || return
    _bk_ref_stage="${_bk_dir}/${_bk_dest##*/}"
    if ! (umask 077 && : >"${_bk_ref_stage}"); then
        rmdir -- "${_bk_dir}" || return
        return 1
    fi
}

# Removes a failed staging file now; retrying callers would otherwise accumulate them until exit.
_bk_stage_discard() {
    rm -f -- "$1" && rmdir -- "${1%/*}"
}

# Usage: _bk_stage_commit STAGED MODE [OWNER[:GROUP]]
# chown runs before chmod because it can clear setuid and setgid bits.
_bk_stage_commit() {
    if [[ -n "${3:-}" ]]; then
        chown -- "$3" "$1" || return
    fi
    chmod -- "$2" "$1" || return
    mv -f -- "$1" "${1%/*}/../" || return
    rmdir -- "${1%/*}"
}

# Usage: bk_install_file MODE SRC DEST [OWNER[:GROUP]]  [parent-shell]
# Atomically replaces DEST (a symlink at DEST is replaced, not followed); missing parents follow the umask.
bk_install_file() {
    local staged

    _bk_stage_open staged "$3" || return
    # Copying into the existing owner-only file keeps its mode until the content is complete.
    if ! cp -- "$2" "${staged}" || ! _bk_stage_commit "${staged}" "$1" "${4:-}"; then
        _bk_stage_discard "${staged}"
        return 1
    fi
}

# Usage: bk_atomic_write MODE DEST [OWNER[:GROUP]] [--changed VAR] <CONTENT  [parent-shell]
# Like bk_install_file with stdin as the source. With --changed, identical content keeps DEST in place,
# only applying MODE and OWNER, and VAR is set to true or false.
bk_atomic_write() {
    local _bk_mode="$1"
    local _bk_dest="$2"
    local _bk_owner=''
    local _bk_staged
    local _bk_comparison=0

    shift 2
    if [[ "${1:-}" != '--changed' ]]; then
        _bk_owner="${1:-}"
        shift "$(($# > 0))"
    fi

    _bk_stage_open _bk_staged "${_bk_dest}" || return
    if ! cat >|"${_bk_staged}"; then
        _bk_stage_discard "${_bk_staged}"
        return 1
    fi

    if [[ "${1:-}" == '--changed' ]]; then
        local -n _bk_ref_changed="$2"

        if [[ -f "${_bk_dest}" && ! -L "${_bk_dest}" ]]; then
            bk_files_differ "${_bk_staged}" "${_bk_dest}" || _bk_comparison=$?
        fi
        if ((_bk_comparison != 0)); then
            _bk_stage_discard "${_bk_staged}" || return
            if ((_bk_comparison != 1)); then
                return "${_bk_comparison}"
            fi
            if [[ -n "${_bk_owner}" ]]; then
                chown -- "${_bk_owner}" "${_bk_dest}" || return
            fi
            chmod -- "${_bk_mode}" "${_bk_dest}" || return
            _bk_ref_changed=false
            return 0
        fi
    fi

    if ! _bk_stage_commit "${_bk_staged}" "${_bk_mode}" "${_bk_owner}"; then
        _bk_stage_discard "${_bk_staged}"
        return 1
    fi
    if [[ "${1:-}" == '--changed' ]]; then
        _bk_ref_changed=true
    fi
}
