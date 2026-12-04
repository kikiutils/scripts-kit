# shellcheck shell=bash
# Requires common.sh.

if [[ -v _BK_LOADED_fs_edit && "${_BK_LOADED_fs_edit@a}" == *r* ]]; then
    return 0
fi
readonly _BK_LOADED_fs_edit=1

# shellcheck source-path=SCRIPTDIR/..
source "${BK_DIR}/fs/file.sh"

# Usage: _bk_edit FILE TRANSFORM ARG...
# TRANSFORM SRC DEST ARG... writes FILE's new content to DEST. A changed result atomically replaces FILE,
# or a symlink's target, keeping its mode and owner. Concurrent writers must serialize the whole edit.
_bk_edit() {
    local file
    local mode
    local owner
    local staged
    local status=0

    _bk_resolve_path file "$1" || return
    if [[ ! -f "${file}" ]]; then
        bk_error "Not a regular file: $1"
        return 1
    fi
    _bk_file_meta mode owner "${file}" || return
    _bk_stage_open staged "${file}" || return
    if ! "$2" "${file}" "${staged}" "${@:3}"; then
        _bk_stage_discard "${staged}"
        return 1
    fi

    bk_files_differ "${staged}" "${file}" || status=$?
    if ((status != 0)); then
        _bk_stage_discard "${staged}" || return
        # 1 means the content is unchanged.
        if ((status == 1)); then
            return 0
        fi
        return "${status}"
    fi
    if ! _bk_stage_commit "${staged}" "${mode}" "${owner}"; then
        _bk_stage_discard "${staged}"
        return 1
    fi
}

# Usage: bk_ensure_line FILE LINE  [parent-shell]
# Appends LINE unless an identical line exists.
bk_ensure_line() {
    local status=0

    # grep would treat each line of a multi-line pattern as a separate alternative.
    if [[ "$2" == *$'\n'* ]]; then
        bk_error "Line must not contain a newline: $1"
        return 1
    fi
    # A file that already contains the line only needs to be readable.
    if [[ -f "$1" ]]; then
        LC_ALL=C grep -Fxq -e "$2" -- "${1/#-/'./-'}" || status=$?
        if ((status != 1)); then
            return "${status}"
        fi
    fi
    _bk_edit "$1" _bk_append_line "$2"
}

_bk_append_line() {
    local last=''

    cp -- "$1" "$2" || return
    if [[ -s "$2" ]]; then
        last="$(tail -c 1 -- "$2" && printf .)" || return
        last="${last%.}"
    fi
    # End an unterminated last line first.
    if [[ -n "${last}" && "${last}" != $'\n' ]]; then
        printf '\n' >>"$2" || return
    fi
    printf '%s\n' "$3" >>"$2"
}

# Usage: bk_remove_lines FILE ERE  [parent-shell]
# Removes every line matching ERE in the C locale.
bk_remove_lines() {
    # An empty pattern matches every line, and a newline separates alternatives.
    if [[ -z "$2" || "$2" == *$'\n'* ]]; then
        bk_error "Pattern must be a single non-empty line: $1"
        return 1
    fi
    _bk_edit "$1" _bk_remove_matching_lines "$2"
}

_bk_remove_matching_lines() {
    local last
    local status=0

    last="$(tail -c 1 -- "$1")" || return
    if [[ -z "${last}" ]]; then
        LC_ALL=C grep -Ev -e "$3" -- "$1" >|"$2" || status=$?
    else
        # grep adds a newline to an unterminated last line. Filter that line separately.
        local result
        # shellcheck disable=SC2312 # Both pipeline statuses are checked below.
        LC_ALL=C sed '$d' <"$1" | LC_ALL=C grep -Ev -e "$3" >|"$2"
        result=("${PIPESTATUS[@]}")
        if ((result[0] != 0 || result[1] > 1)); then
            return 1
        fi
        last="$(tail -n 1 -- "$1")" || return
        LC_ALL=C grep -Eq -e "$3" <<<"${last}" || status=$?
        if ((status == 1)); then
            printf '%s' "${last}" >>"$2" || return
        fi
    fi
    if ((status > 1)); then
        return "${status}"
    fi
}

# Usage: bk_set_kv FILE KEY VALUE [SEP='=']  [parent-shell]
# Replaces the first line starting with KEY SEP by KEY SEP VALUE and drops later ones; appends it if none.
# Matching is literal: indented or commented entries are left alone.
bk_set_kv() {
    local sep="${4-=}"

    # Without a separator, the key would also match longer keys that start with it.
    if [[ -z "$2" || -z "${sep}" || "$2$3${sep}" == *$'\n'* ]]; then
        bk_error "Key and separator must be non-empty, and key, value and separator single-line: $1"
        return 1
    fi
    _bk_edit "$1" _bk_set_kv_lines "$2${sep}" "$3"
}

# Usage: _bk_set_kv_lines SRC DEST PREFIX VALUE
_bk_set_kv_lines() {
    local LC_ALL=C
    local eol=$'\n'
    local line
    local found=0

    while IFS= read -r line || { [[ -n "${line}" ]] && eol=''; }; do
        if test "${line:0:${#3}}" = "$3"; then
            if ((found)); then
                continue
            fi
            found=1
            line="$3$4"
        fi
        printf '%s%s' "${line}" "${eol}" || return
    done <"$1" >|"$2" || return

    if ((! found)); then
        if [[ -z "${eol}" ]]; then
            printf '\n' >>"$2" || return
        fi
        printf '%s\n' "$3$4" >>"$2"
    fi
}
