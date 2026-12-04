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

# Usage: _bk_parent_dir OUT_VAR PATH
# Sets the physical directory containing PATH's last component.
_bk_parent_dir() {
    local _bk_path="$2"

    while [[ "${_bk_path}" == ?*/ ]]; do
        _bk_path="${_bk_path%/}"
    done
    if [[ "${_bk_path}" == */* ]]; then
        _bk_path="${_bk_path%/*}/"
    else
        _bk_path='./'
    fi
    _bk_resolve_path "$1" "${_bk_path}"
}

# Usage: _bk_stage_path OUT_VAR DEST
# Sets a path with DEST's basename in a private sibling directory, so publishing can target the parent
# directory: mv then renames over DEST itself, even when DEST is a symlink to a directory.
_bk_stage_path() {
    local -n _bk_ref_stage="$1"
    local _bk_dest="$2"
    local _bk_dir
    local _bk_parent='.'

    if [[ "${_bk_dest}" == */ ]]; then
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
}

# Usage: _bk_stage_open OUT_VAR DEST
# Like _bk_stage_path, and creates the staged file owner-only.
_bk_stage_open() {
    local -n _bk_ref_open="$1"

    # Replacing a directory, or a symlink to one, with a file is never intended.
    if [[ -d "$2" ]]; then
        bk_error "Destination is a directory: $2"
        return 1
    fi
    _bk_stage_path "$1" "$2" || return
    if ! (umask 077 && : >"${_bk_ref_open}"); then
        rmdir -- "${_bk_ref_open%/*}" || return
        return 1
    fi
}

# Removes a failed staging entry now; retrying callers would otherwise accumulate them until exit.
_bk_stage_discard() {
    rm -f -- "$1" && rmdir -- "${1%/*}"
}

_bk_stage_publish() {
    mv -f -- "$1" "${1%/*}/../" || return
    rmdir -- "${1%/*}"
}

# Usage: _bk_stage_commit STAGED MODE [OWNER[:GROUP]]
# chown runs before chmod because it can clear setuid and setgid bits.
_bk_stage_commit() {
    if [[ -n "${3:-}" ]]; then
        chown -- "$3" "$1" || return
    fi
    chmod -- "$2" "$1" || return
    _bk_stage_publish "$1"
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

# Usage: bk_replace_symlink TARGET LINK  [parent-shell]
# Atomically points LINK at TARGET; an existing LINK is replaced, never followed.
bk_replace_symlink() {
    local staged

    if [[ -d "$2" && ! -L "$2" ]]; then
        bk_error "Destination is a directory: $2"
        return 1
    fi
    _bk_stage_path staged "$2" || return
    if ! ln -s -- "$1" "${staged}" || ! _bk_stage_publish "${staged}"; then
        _bk_stage_discard "${staged}"
        return 1
    fi
}

# Usage: bk_replace_dir MODE STAGED DEST
# Moves the old DEST aside, publishes STAGED with MODE, then removes the old copy; DEST is briefly
# absent, so use bk_replace_symlink on a directory link when readers need atomicity. STAGED must be
# DEST's sibling so every step is a rename, e.g. from bk_mktemp_dir OUT DEST_PARENT. A failed publication
# restores STAGED and the old DEST with their original modes. Unrestored copies stay in the workspace.
# Concurrent writers to the same DEST must serialize the replacement and rollback sequence.
bk_replace_dir() {
    local dest="$3"
    local incoming
    local name
    local old_mode=''
    local parent
    local path
    local previous
    local staged="$2"
    local staged_mode
    local _bk_owner
    local work

    _bk_anchor_path dest || return
    _bk_anchor_path staged || return
    while [[ "${dest}" == ?*/ ]]; do
        dest="${dest%/}"
    done
    while [[ "${staged}" == ?*/ ]]; do
        staged="${staged%/}"
    done
    if [[ -L "${dest}" || (-e "${dest}" && ! -d "${dest}") ]]; then
        bk_error "Destination is not a directory: ${dest}"
        return 1
    fi
    if [[ -L "${staged}" || ! -d "${staged}" ]]; then
        bk_error "Staged path is not a directory: ${staged}"
        return 1
    fi
    # Resolve dot operands to a name for mv. Ordinary leaves need no search permission to be renamed.
    for path in dest staged; do
        case "${!path}" in
        */. | */..) _bk_resolve_path "${path}" "${!path}" || return ;;
        esac
    done
    name="${dest##*/}"
    _bk_resolve_path parent "${dest%/*}/" || return
    if [[ -z "${name}" || "${staged}" == / || "${staged}" -ef "${dest}" || ! "${staged%/*}/" -ef "${parent}" ]]; then
        bk_error "Staged directory must be a distinct sibling of ${dest}: ${staged}"
        return 1
    fi
    dest="${parent%/}/${name}"
    staged="${parent%/}/${staged##*/}"
    _bk_file_meta staged_mode _bk_owner "${staged}" || return

    # After a failed restore the workspace can hold the only copy of either directory.
    work="$(umask 077 && mktemp -d -- "${parent%/}/tmp.XXXXXXXXXX")" || return
    incoming="${work}/new/${name}"
    previous="${work}/old/${name}"
    if ! mkdir -m 0700 -- "${work}/new" "${work}/old" || ! _bk_move_dir staged_mode "${staged}" "${incoming}"; then
        _bk_discard_dir_replacement "${work}"
        return 1
    fi
    if { [[ ! -e "${dest}" ]] || _bk_move_dir old_mode "${dest}" "${work}/old/"; } &&
        _bk_publish_dir "${incoming}" "${dest}" "$1"; then
        _bk_discard_dir_replacement "${work}"
        return
    fi

    if [[ -d "${previous}" ]]; then
        _bk_publish_dir "${previous}" "${dest}" "${old_mode}" || bk_error "Failed to restore: ${dest}"
    fi
    if [[ -d "${incoming}" ]]; then
        # The no-clobber rename into the parent requires STAGED's original basename.
        local retry_copy="${work}/new/${staged##*/}"
        if mv -- "${incoming}" "${retry_copy}"; then
            # An unchanged, writable directory can be returned even if another user owns it.
            local current_mode
            if [[ -w "${retry_copy}" ]] && _bk_file_meta current_mode _bk_owner "${retry_copy}" && [[ "${current_mode}" == "${staged_mode}" ]]; then
                staged_mode=''
            fi
            _bk_publish_dir "${retry_copy}" "${staged}" "${staged_mode}" || bk_error "Failed to restore: ${staged}"
        fi
    fi
    # rmdir leaves every copy that could not be restored available for recovery.
    rmdir -- "${work}/old" "${work}/new" "${work}" || bk_error "Recovery directory: ${work}"
    return 1
}

# Usage: _bk_publish_dir SOURCE DEST MODE. An empty MODE keeps SOURCE's permissions.
_bk_publish_dir() (
    local finish_mode=''

    if [[ -n "$3" ]]; then
        if [[ ! -x "$1" ]]; then
            chmod -- u+x "$1" || return
        fi
        cd -- "$1" || return
        chmod -- "00$3" "$1" || return
        if [[ ! -w "$1" ]]; then
            # Only the owner needs extra permissions for the rename and the final chmod through '.'.
            chmod -- u+wx "$1" || return
            finish_mode="$3"
        fi
    fi
    # Target the parent to avoid nesting. mv -n can skip an occupied name and still succeed.
    mv -n -- "$1" "${2%/*}/" || return
    if [[ -e "$1" ]]; then
        bk_error "Destination appeared during replacement: $2"
        return 1
    fi
    if [[ -n "${finish_mode}" ]] && ! chmod -- "00${finish_mode}" .; then
        if [[ . -ef "$2" ]] && { ! mv -n -- "$2" "${1%/*}/" || [[ ! . -ef "$1" ]]; }; then
            bk_error "Failed to withdraw directory: $2"
        fi
        return 1
    fi
)

# Usage: _bk_move_dir MODE_VAR DIR TARGET
# Changing parents can require write permission on DIR itself to update its '..' entry.
_bk_move_dir() {
    local -n _bk_ref_move_mode="$1"
    local _bk_owner

    if [[ -w "$2" ]]; then
        mv -- "$2" "$3"
        return
    fi
    _bk_file_meta "$1" _bk_owner "$2" || return
    chmod -- u+w "$2" || return
    if ! mv -- "$2" "$3"; then
        chmod -- "00${_bk_ref_move_mode}" "$2" || bk_warn "Failed to restore the mode of: $2"
        return 1
    fi
}

_bk_discard_dir_replacement() {
    bk_rm_under "$1" "$1/old" "$1/new" || return
    rmdir -- "$1"
}

# Usage: bk_stamp_matches FILE VALUE
# Whether FILE records VALUE. Remove a stale stamp before redoing the work, and write it only
# after the work completes, so an interrupted run is never mistaken for a finished one.
bk_stamp_matches() {
    local stamp

    if [[ ! -f "$1" ]]; then
        return 1
    fi
    # EOF ends a text stamp. A successful read through NUL indicates a non-text stamp.
    {
        if IFS= read -r -d '' stamp; then
            return 1
        fi
    } <"$1" || return 1
    test "${stamp%$'\n'}" = "$2"
}

# Usage: bk_stamp_write FILE VALUE  [parent-shell]
bk_stamp_write() {
    bk_atomic_write 0644 "$1" <<<"$2"
}
