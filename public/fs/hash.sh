# shellcheck shell=bash
# Requires common.sh.

if [[ -v _BK_LOADED_fs_hash && "${_BK_LOADED_fs_hash@a}" == *r* ]]; then
    return 0
fi
readonly _BK_LOADED_fs_hash=1

# shellcheck source-path=SCRIPTDIR/..
source "${BK_DIR}/fs/file.sh"

# Usage: bk_sha256 [FILE]
# Prints the lowercase hex digest of FILE or stdin.
bk_sha256() {
    local cmd=(sha256sum)
    local output

    # Older macOS ships only shasum.
    if ! bk_has_cmd sha256sum; then
        cmd=(shasum -a 256)
    fi
    # Reading stdin keeps file names, which the tools may escape, out of the output.
    if (($# > 0)); then
        output="$("${cmd[@]}" <"$1")" || return
    else
        output="$("${cmd[@]}")" || return
    fi
    printf '%s\n' "${output%% *}"
}

# Usage: bk_sha256_verify FILE EXPECTED
# EXPECTED is case-insensitive and usually comes from a downloaded checksum, so its format is validated.
bk_sha256_verify() {
    local actual
    local expected="${2,,}"

    if [[ ! "${expected}" =~ ^[[:xdigit:]]{64}$ ]]; then
        bk_error "Invalid SHA-256 for $1: $2"
        return 1
    fi

    actual="$(bk_sha256 "$1")" || return
    if [[ "${actual}" != "${expected}" ]]; then
        bk_error "SHA-256 mismatch for $1: expected ${expected}, got ${actual}"
        return 1
    fi
}

# Usage: bk_sha256_sums SUMS_FILE FILE...  [parent-shell]
# Atomically writes "sha256sum -c" lines naming each FILE by basename, so every FILE must be in
# SUMS_FILE's directory. Covers both a FILE.sha256 sidecar and a SHA256SUMS list.
bk_sha256_sums() {
    local digest
    local dir
    local file
    local file_dir
    local lines=''
    local name

    if (($# < 2)); then
        bk_error 'At least one file is required for a checksum list'
        return 1
    fi
    _bk_parent_dir dir "$1" || return
    for file in "${@:2}"; do
        name="${file##*/}"
        # Checkers differ on escaping, and a final carriage return can be read as part of CRLF.
        if [[ "${name}" == *[$'\n\\']* || "${name}" == *$'\r' ]]; then
            bk_error "Unsupported file name in checksum list: ${file}"
            return 1
        fi
        _bk_parent_dir file_dir "${file}" || return
        if [[ ! "${file_dir}" -ef "${dir}" ]]; then
            bk_error "File is not in the directory of $1: ${file}"
            return 1
        fi
        if [[ "${file}" -ef "$1" ]]; then
            bk_error "Checksum list cannot include itself: ${file}"
            return 1
        fi
        digest="$(bk_sha256 "${file}")" || return
        # A bare dash tells checksum checkers to read stdin.
        if [[ "${name}" == - ]]; then
            name='./-'
        fi
        lines+="${digest}  ${name}"$'\n'
    done

    bk_atomic_write 0644 "$1" <<<"${lines%$'\n'}"
}
