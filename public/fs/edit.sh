# shellcheck shell=bash
# Requires common.sh.

if [[ -v _BK_LOADED_fs_edit && "${_BK_LOADED_fs_edit@a}" == *r* ]]; then
    return 0
fi
readonly _BK_LOADED_fs_edit=1

# shellcheck source-path=SCRIPTDIR/..
source "${BK_DIR}/fs/file.sh"

# Usage: bk_ensure_line FILE LINE  [parent-shell]
# Appends LINE unless an identical line exists. A symlinked FILE is edited at its target,
# which is replaced atomically with the original mode and owner.
# Concurrent writers to the same file must serialize the read, append and rename.
bk_ensure_line() {
    local file
    local status=0
    local mode
    local owner
    local staged

    # grep would treat each line of a multi-line pattern as a separate alternative.
    if [[ "$2" == *$'\n'* ]]; then
        bk_error "Line must not contain a newline: $1"
        return 1
    fi
    _bk_resolve_path file "$1" || return
    if [[ ! -f "${file}" ]]; then
        bk_error "Not a regular file: $1"
        return 1
    fi
    LC_ALL=C grep -Fxq -e "$2" -- "${file}" || status=$?
    case "${status}" in
    0) return 0 ;;
    1) ;;
    *) return "${status}" ;;
    esac

    _bk_file_meta mode owner "${file}" || return
    _bk_stage_open staged "${file}" || return
    if ! _bk_append_line "${file}" "${staged}" "$2" || ! _bk_stage_commit "${staged}" "${mode}" "${owner}"; then
        _bk_stage_discard "${staged}"
        return 1
    fi
}

# Usage: _bk_append_line SRC DEST LINE
# Copies SRC to DEST and appends LINE, first ending an unterminated last line.
_bk_append_line() {
    local last=''

    cp -- "$1" "$2" || return
    if [[ -s "$2" ]]; then
        last="$(tail -c 1 -- "$2" && printf .)" || return
        last="${last%.}"
    fi
    if [[ -n "${last}" && "${last}" != $'\n' ]]; then
        printf '\n' >>"$2" || return
    fi
    printf '%s\n' "$3" >>"$2"
}
