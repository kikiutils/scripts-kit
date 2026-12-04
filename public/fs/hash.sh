# shellcheck shell=bash
# Requires common.sh.

if [[ -v _BK_LOADED_fs_hash && "${_BK_LOADED_fs_hash@a}" == *r* ]]; then
    return 0
fi
readonly _BK_LOADED_fs_hash=1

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
