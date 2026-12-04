# shellcheck shell=bash

# Bash's cached PWD can point elsewhere after a directory symlink is replaced.
_bk_anchor_path() {
    local -n _bk_ref_anchor="$1"
    local dir

    if [[ -z "${_bk_ref_anchor}" ]]; then
        bk_error 'Cannot resolve an empty path'
        return 1
    fi
    if [[ "${_bk_ref_anchor}" != /* ]]; then
        dir="$(env pwd -P && printf .)" || return
        dir="${dir%$'\n.'}"
        _bk_ref_anchor="${dir%/}/${_bk_ref_anchor}"
    fi
}

# Pass paths by reference internally so command substitution cannot strip trailing newlines.
_bk_resolve_path() {
    local -n _bk_ref_resolved="$1"
    local current="$2"
    local base
    local suffix=''
    local target
    local hops=0
    local needs_directory=0

    _bk_anchor_path current || return

    while :; do
        while [[ "${current}" == ?*/ ]]; do
            needs_directory=1
            current="${current%/}"
        done
        if [[ -L "${current}" ]]; then
            if ((++hops > 40)); then
                bk_error "Too many levels of symbolic links: $2"
                return 1
            fi

            # BSD readlink omits its newline when the target already ends in one; -n is unambiguous on both.
            target="$(readlink -n -- "${current}" && printf .)" || return
            target="${target%.}"
            if [[ "${target}" == /* ]]; then
                current="${target}"
            else
                current="${current%/*}/${target}"
            fi
            continue
        fi

        if [[ -d "${current}" ]]; then
            _bk_ref_resolved="$(cd -Pe -- "${current}" && printf '%s.' "${PWD}")" || return
            _bk_ref_resolved="${_bk_ref_resolved%.}"
            # Bash can preserve a double leading slash in the physical directory.
            if [[ "${_bk_ref_resolved}" == //* ]]; then
                _bk_ref_resolved="${_bk_ref_resolved#/}"
            fi
            if [[ -n "${suffix}" ]]; then
                _bk_ref_resolved="${_bk_ref_resolved%/}${suffix}"
            fi
            return 0
        fi

        base="${current##*/}"
        if [[ "${base}" == '.' || "${base}" == '..' || ("${needs_directory}" == 1 && -e "${current}") ]]; then
            bk_error "Cannot resolve path: $2"
            return 1
        fi
        suffix="/${base}${suffix}"
        needs_directory=1
        current="${current%/*}"
        current="${current:-/}"
    done
}

# Prints the physical absolute path; missing trailing components are kept as given.
bk_realpath() {
    local resolved

    _bk_resolve_path resolved "$1" || return
    printf '%s\n' "${resolved}"
}

# Prefix removal compares filesystem names literally even when nocasematch is enabled.
_bk_is_below() {
    [[ "$1" != "$2" && "${2#"${1%/}/"}" != "$2" ]]
}

# Whether PATH resolves strictly below ROOT.
bk_is_under() {
    local path
    local root

    _bk_resolve_path root "$1" 2>/dev/null || return
    _bk_resolve_path path "$2" 2>/dev/null || return
    _bk_is_below "${root}" "${path}"
}

# Compare path spellings without erasing symlinks or parent traversals.
_bk_lexical_path() {
    local -n _bk_ref_lexical="$1"

    _bk_anchor_path "$1" || return
    _bk_ref_lexical+='/'
    while [[ "${_bk_ref_lexical}" == *'//'* || "${_bk_ref_lexical}" == *'/./'* ]]; do
        _bk_ref_lexical="${_bk_ref_lexical//\/\//\/}"
        _bk_ref_lexical="${_bk_ref_lexical//\/.\//\/}"
    done
    _bk_ref_lexical="${_bk_ref_lexical%/}"
}

# Usage: bk_require_under ROOT PATH [--no-symlink]
# --no-symlink also rejects symlinks in every component of PATH below ROOT.
bk_require_under() {
    local root="$1"
    local path="$2"
    local current="${path}"

    if ! bk_is_under "$1" "${path}"; then
        bk_die "Path is not under $1: ${path}"
    fi

    if [[ "${3:-}" != '--no-symlink' ]]; then
        return 0
    fi

    _bk_lexical_path root || bk_die "Cannot resolve path: $1"
    _bk_lexical_path current || bk_die "Cannot resolve path: ${path}"
    if ! _bk_is_below "${root}" "${current}"; then
        bk_die "Path must be given below $1: ${path}"
    fi

    while [[ "${current}" != "${root}" ]]; do
        if [[ "${current##*/}" == '..' || -L "${current}" ]]; then
            bk_die "Path must not contain symlinks or '..': ${path}"
        fi
        current="${current%/*}"
    done
}

# Usage: bk_rm_under ROOT PATH...
# Removes each PATH after checking that all of them lie strictly below ROOT.
# The last component is not followed, so a symlink is removed itself.
bk_rm_under() {
    local base
    local parent
    local path
    local real_root
    local targets=()

    if [[ ! -d "$1" ]]; then
        bk_error "Removal root is not a directory: $1"
        return 1
    fi

    _bk_resolve_path real_root "$1" || return
    if [[ "${real_root}" == '/' ]]; then
        bk_error 'Refusing to remove under /'
        return 1
    fi

    shift
    for path in "$@"; do
        while [[ "${path}" == */ ]]; do
            path="${path%/}"
        done

        if [[ "${path}" != */* ]]; then
            path="./${path}"
        fi

        base="${path##*/}"
        if [[ -z "${base}" || "${base}" == '.' || "${base}" == '..' ]]; then
            bk_error "Refusing to remove path: ${path}"
            return 1
        fi

        parent="${path%/*}"
        _bk_resolve_path parent "${parent}/" || return
        path="${parent%/}/${base}"
        if ! _bk_is_below "${real_root}" "${path}"; then
            bk_error "Refusing to remove path not below ${real_root}: ${path}"
            return 1
        fi

        targets+=("${path}")
    done

    if ((${#targets[@]} > 0)); then
        _bk_remove_paths "${targets[@]}"
    fi
}

# A directory may be removable through its parent even when the caller cannot chmod it.
_bk_remove_paths() {
    local path

    if rm -rf -- "$@" 2>/dev/null; then
        return 0
    fi
    for path in "$@"; do
        if [[ -d "${path}" && ! -L "${path}" ]]; then
            # Restore traversal before descending, then batch write permission repairs.
            find "${path}" -type d -user "${EUID}" \( \
                ! -perm -0500 -exec chmod u+rwx {} \; -o ! -perm -0200 -exec chmod u+w {} + \
                \) 2>/dev/null || bk_debug "Retrying removal after an incomplete permission repair: ${path}"
        fi
    done
    rm -rf -- "$@"
}

# Also true for dangling symlinks, unlike [[ -e ]].
bk_path_exists() {
    [[ -e "$1" || -L "$1" ]]
}
