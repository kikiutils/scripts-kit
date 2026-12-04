#!/usr/bin/env bash
# Assertions compare captured output, so a failing call inside $(...) surfaces as a mismatch.
# shellcheck disable=SC2312

set -euo pipefail
shopt -s inherit_errexit

script_parent="${BASH_SOURCE[0]%"${BASH_SOURCE[0]##*/}"}"
SCRIPT_DIR="$(CDPATH='' cd -P -- "${script_parent:-.}" && pwd && printf .)"
readonly SCRIPT_DIR="${SCRIPT_DIR%$'\n.'}"
unset script_parent
source "${SCRIPT_DIR}/../../public/common.sh"
source "${SCRIPT_DIR}/../../public/fs/archive.sh"
source "${SCRIPT_DIR}/../../public/fs/edit.sh"
source "${SCRIPT_DIR}/../../public/fs/hash.sh"

# Functions
assert_eq() {
    if test "$1" != "$2"; then
        bk_die "Expected '$1', got '$2'"
    fi
}

assert_contains() {
    if [[ "$2" != *"$1"* ]]; then
        bk_die "Expected output containing '$1', got '$2'"
    fi
}

assert_missing() {
    if bk_path_exists "$1"; then
        bk_die "Expected path to be absent: $1"
    fi
}

assert_present() {
    if ! bk_path_exists "$1"; then
        bk_die "Expected path to exist: $1"
    fi
}

# Fixtures are also used as symlink targets and after changing directories.
make_fixture_dir() {
    local -n fixture_dir="$1"

    bk_mktemp_dir "$1"
    fixture_dir="$(CDPATH='' cd -P -- "${fixture_dir}" && pwd -P)"
}
assert_mode() {
    if [[ -z "$(find "$2" -maxdepth 0 -perm "$1")" ]]; then
        bk_die "Expected mode $1: $2"
    fi
}

# Writes a zip with Python because zip is not installed everywhere.
make_zip() {
    local archive="$1"

    shift
    python3 -I -c '
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w") as archive:
    for name in sys.argv[2:]:
        archive.writestr(name, name + "\n")
' "${archive}" "$@"
}

test_require_paths() {
    local dir
    local output
    local status=0

    make_fixture_dir dir
    touch "${dir}/file"
    mkdir -- "${dir}/sub"
    bk_require_file "${dir}/file"
    bk_require_dir "${dir}/sub"
    output="$(bk_require_file "${dir}/file" "${dir}/a" "${dir}/sub" 2>&1)" || status=$?
    assert_eq 1 "${status}"
    assert_contains "Missing required files: ${dir}/a ${dir}/sub" "${output}"
    status=0
    (bk_require_exec "${dir}/file") 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    chmod +x "${dir}/file"
    bk_require_exec "${dir}/file"
}

test_files_differ() {
    local dir
    local status=0

    make_fixture_dir dir
    printf 'a\n' >"${dir}/a"
    printf 'a\n' >"${dir}/same"
    printf 'b\n' >"${dir}/b"
    if bk_files_differ "${dir}/a" "${dir}/same"; then
        bk_die 'Identical files must not differ'
    fi
    bk_files_differ "${dir}/a" "${dir}/b"
    bk_files_differ "${dir}/a" "${dir}/missing"
    bk_files_differ "${dir}/missing" "${dir}/b" 2>/dev/null || status=$?
    if ((status < 2)); then
        bk_die 'A comparison error was reported as a content difference or match'
    fi
    cd -- "${dir}"
    cp -- a ./-
    status=0
    bk_files_differ - same </dev/null || status=$?
    assert_eq 1 "${status}"
}

test_install_dir() {
    local dir

    make_fixture_dir dir
    umask 022
    if bk_install_dir 0700 "${dir}/parent/private" /invalid-owner/ 2>/dev/null; then
        bk_die 'Installing a directory with an invalid owner succeeded'
    fi
    assert_mode 755 "${dir}/parent"
    assert_mode 700 "${dir}/parent/private"
    bk_install_dir 0750 "${dir}/a/b"
    assert_mode 750 "${dir}/a/b"
    bk_install_dir 2750 "${dir}/a/b"
    assert_mode 2750 "${dir}/a/b"
    bk_install_dir 0700 "${dir}/a/b" "$(id -u):$(id -g)"
    assert_mode 700 "${dir}/a/b"
}

test_install_file() {
    local dir
    local status=0

    make_fixture_dir dir
    printf 'new\n' >"${dir}/src"
    printf 'target\n' >"${dir}/target"
    ln -s target "${dir}/link"
    bk_install_file 0640 "${dir}/src" "${dir}/link" "$(id -u):$(id -g)"
    assert_eq 'new' "$(<"${dir}/link")"
    assert_eq 'target' "$(<"${dir}/target")"
    [[ ! -L "${dir}/link" ]]
    assert_mode 640 "${dir}/link"
    bk_install_file 0600 "${dir}/src" "${dir}/x/y/dest"
    assert_eq 'new' "$(<"${dir}/x/y/dest")"
    assert_mode 600 "${dir}/x/y/dest"
    mkdir -- "${dir}/sub"
    bk_install_file 0644 "${dir}/src" "${dir}/sub" 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    status=0
    bk_install_file 0644 "${dir}/missing" "${dir}/dest" 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    assert_missing "${dir}/dest"
    assert_eq '' "$(find "${dir}" -mindepth 1 -name 'tmp.*')"
}

test_atomic_write() {
    local changed
    local dir
    local inode

    make_fixture_dir dir
    set -C
    bk_atomic_write 0600 "${dir}/plain" <<<'one'
    assert_eq 'one' "$(<"${dir}/plain")"
    assert_mode 600 "${dir}/plain"

    bk_atomic_write 0640 "${dir}/file" --changed changed <<<'one'
    assert_eq true "${changed}"
    assert_mode 640 "${dir}/file"
    inode="$(ls -i -- "${dir}/file")"
    bk_atomic_write 0600 "${dir}/file" "$(id -u):$(id -g)" --changed changed <<<'one'
    assert_eq false "${changed}"
    assert_eq "${inode}" "$(ls -i -- "${dir}/file")"
    assert_mode 600 "${dir}/file"
    bk_atomic_write 0600 "${dir}/file" --changed changed <<<'two'
    assert_eq true "${changed}"
    assert_eq 'two' "$(<"${dir}/file")"

    ln -s file "${dir}/link"
    bk_atomic_write 0600 "${dir}/link" --changed changed <<<'two'
    assert_eq true "${changed}"
    [[ ! -L "${dir}/link" ]]
    assert_eq '' "$(find "${dir}" -mindepth 1 -name 'tmp.*')"
    cd -- "${dir}"
    printf 'old\n' >./-
    bk_atomic_write 0600 - --changed changed </dev/null
    assert_eq true "${changed}"
    [[ ! -s ./- ]]
}

test_ensure_line() {
    local dir
    local status=0

    make_fixture_dir dir
    printf 'a\nb' >"${dir}/target"
    chmod 0640 "${dir}/target"
    ln -s target "${dir}/link"
    bk_ensure_line "${dir}/link" 'c'
    bk_ensure_line "${dir}/link" 'c'
    bk_ensure_line "${dir}/link" 'a'
    assert_eq $'a\nb\nc' "$(<"${dir}/target")"
    [[ -L "${dir}/link" ]]
    assert_mode 640 "${dir}/target"

    : >"${dir}/empty"
    bk_ensure_line "${dir}/empty" 'x.*'
    bk_ensure_line "${dir}/empty" 'x.*'
    assert_eq 'x.*' "$(<"${dir}/empty")"

    mkdir -- "${dir}/readonly"
    printf 'present\n' >"${dir}/readonly/file"
    chmod 0555 "${dir}/readonly"
    bk_ensure_line "${dir}/readonly/file" present || {
        chmod 0755 "${dir}/readonly"
        bk_die 'An existing line required a writable directory'
    }
    chmod 0755 "${dir}/readonly"

    bk_ensure_line "${dir}/empty" $'y\nx.*' 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    status=0
    bk_ensure_line "${dir}/missing" 'x' 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    assert_eq '' "$(find "${dir}" -mindepth 1 -name 'tmp.*')"
}

test_replace_symlink() {
    local dir

    make_fixture_dir dir
    mkdir -- "${dir}/v1" "${dir}/v2" "${dir}/real"
    bk_replace_symlink v1 "${dir}/current"
    assert_eq v1 "$(readlink -- "${dir}/current")"
    bk_replace_symlink v2 "${dir}/current"
    assert_eq v2 "$(readlink -- "${dir}/current")"
    assert_eq '' "$(ls -A -- "${dir}/v1")"
    if bk_replace_symlink v1 "${dir}/real" 2>/dev/null; then
        bk_die 'A real directory was replaced by a symlink'
    fi
    [[ -d "${dir}/real" && ! -L "${dir}/real" ]]
    bk_replace_symlink '-odd target' "${dir}/odd"
    assert_eq '-odd target' "$(readlink -- "${dir}/odd")"
    assert_eq '' "$(find "${dir}" -mindepth 1 -name 'tmp.*')"
}

test_replace_dir() {
    local dir
    local other
    local staged

    make_fixture_dir dir
    mkdir -p -- "${dir}/app/ro"
    printf 'old\n' >"${dir}/app/file"
    printf 'old\n' >"${dir}/app/ro/file"
    chmod 0000 "${dir}/app/ro"
    bk_mktemp_dir staged "${dir}"
    printf 'new\n' >"${staged}/file"
    bk_replace_dir 0750 "${staged}" "${dir}/app/"
    assert_eq 'new' "$(<"${dir}/app/file")"
    assert_missing "${dir}/app/ro"
    assert_mode 750 "${dir}/app"
    if bk_replace_dir 0700 "${dir}/app/." "${dir}/app" 2>/dev/null; then
        bk_die 'Replacement accepted the destination as staging'
    fi
    assert_mode 750 "${dir}/app"

    bk_mktemp_dir staged "${dir}"
    bk_replace_dir 0755 "${staged}" "${dir}/fresh"
    assert_present "${dir}/fresh"
    assert_eq '' "$(find "${dir}" -mindepth 1 -name 'tmp.*')"

    make_fixture_dir other
    bk_mktemp_dir staged "${other}"
    if bk_replace_dir 0755 "${staged}" "${dir}/app" 2>/dev/null; then
        bk_die 'A staged directory on another parent was accepted'
    fi
    ln -s app "${dir}/link"
    bk_mktemp_dir staged "${dir}"
    if bk_replace_dir 0755 "${staged}" "${dir}/link" 2>/dev/null; then
        bk_die 'A symlink destination was replaced'
    fi
    assert_eq 'new' "$(<"${dir}/app/file")"
}

test_replace_dir_read_only_modes() {
    local dir
    local staged

    make_fixture_dir dir
    bk_mktemp_dir staged "${dir}"
    printf 'v1\n' >"${staged}/file"
    bk_replace_dir 0555 "${staged}" "${dir}/release"
    assert_mode 555 "${dir}/release"
    bk_mktemp_dir staged "${dir}"
    printf 'v2\n' >"${staged}/file"
    chmod 0555 "${staged}"
    bk_replace_dir 0555 "${staged}" "${dir}/release"
    assert_eq 'v2' "$(<"${dir}/release/file")"
    assert_mode 555 "${dir}/release"
    assert_eq '' "$(find "${dir}" -mindepth 1 -name 'tmp.*')"
}

test_replace_dir_publishes_private_mode() {
    local dir

    make_fixture_dir dir
    mkdir -m 0755 -- "${dir}/stage"
    # Observe the permissions as soon as the public name exists.
    # shellcheck disable=SC2329 # Called by bk_replace_dir.
    mv() {
        command mv "$@" || return
        if [[ -d "${dir}/release" ]]; then
            assert_mode 700 "${dir}/release"
        fi
    }
    bk_replace_dir 0700 "${dir}/stage" "${dir}/release"
    assert_mode 700 "${dir}/release"
}

test_replace_dir_restores_after_chmod_failure() {
    local dir
    local staged

    make_fixture_dir dir
    mkdir -- "${dir}/release"
    printf 'old\n' >"${dir}/release/version"
    chmod 0555 "${dir}/release"
    bk_mktemp_dir staged "${dir}"
    touch "${staged}/new"
    # Root can rename a read-only directory, so its only mode change is before publication.
    # shellcheck disable=SC2329 # Called by bk_replace_dir.
    chmod() {
        if [[ "$2" == 000555 && -f "$3/new" ]] && { bk_is_root || [[ "$3" -ef "${dir}/release" ]]; }; then
            return 1
        fi
        command chmod "$@"
    }
    if bk_replace_dir 0555 "${staged}" "${dir}/release" 2>/dev/null; then
        bk_die 'Replacement succeeded although chmod failed'
    fi
    assert_eq old "$(<"${dir}/release/version")"
    assert_mode 555 "${dir}/release"
    assert_present "${staged}/new"
    assert_mode 700 "${staged}"
    assert_eq '' "$(find "${dir}" -mindepth 1 -maxdepth 1 -name 'tmp.*' ! -path "${staged}")"
}

test_replace_dir_restores_old_copy() {
    local dir
    local staged

    make_fixture_dir dir
    mkdir -- "${dir}/release"
    printf 'old\n' >"${dir}/release/file"
    chmod 0555 "${dir}/release"
    bk_mktemp_dir staged "${dir}"
    printf 'new\n' >"${staged}/file"
    chmod 0550 "${staged}"
    # The rename that publishes the new copy fails.
    # shellcheck disable=SC2329 # Called by bk_replace_dir.
    mv() {
        if [[ "$1" == -n && "$3" == */new/release ]]; then
            return 1
        fi
        command mv "$@"
    }
    if bk_replace_dir 0755 "${staged}" "${dir}/release" 2>/dev/null; then
        bk_die 'Replacement succeeded although publishing failed'
    fi
    assert_eq 'old' "$(<"${dir}/release/file")"
    assert_mode 555 "${dir}/release"
    assert_eq 'new' "$(<"${staged}/file")"
    assert_mode 550 "${staged}"
    assert_eq '' "$(find "${dir}" -mindepth 1 -maxdepth 1 -name 'tmp.*' ! -path "${staged}")"
    unset -f mv
    bk_replace_dir 0755 "${staged}" "${dir}/release"
    assert_eq 'new' "$(<"${dir}/release/file")"
    assert_missing "${staged}"
}

test_replace_dir_keeps_old_copy_when_restore_fails() {
    local dir
    local kept
    local staged

    make_fixture_dir dir
    mkdir -- "${dir}/app"
    printf 'old\n' >"${dir}/app/file"
    bk_mktemp_dir staged "${dir}"
    printf 'new\n' >"${staged}/file"
    # Another process claims both public names while the copies are in the private workspace.
    # shellcheck disable=SC2329 # Called by bk_replace_dir.
    mv() {
        if [[ "$1" == -n ]]; then
            mkdir -p -- "${dir}/app" "${staged}" || return
        fi
        command mv "$@"
    }
    if bk_replace_dir 0755 "${staged}" "${dir}/app" 2>/dev/null; then
        bk_die 'Replacement succeeded although the destination appeared'
    fi
    assert_eq '' "$(ls -A -- "${dir}/app")"
    assert_eq '' "$(ls -A -- "${staged}")"
    kept="$(find "${dir}" -path '*/old/app/file')"
    assert_eq 'old' "$(<"${kept}")"
    kept="$(find "${dir}" -path '*/new/*/file')"
    assert_eq 'new' "$(<"${kept}")"
}

test_set_kv() {
    local dir
    local inode

    make_fixture_dir dir
    printf 'A=1\n# A=0\n  A=2\nB=2\nA=3' >"${dir}/conf"
    chmod 0640 "${dir}/conf"
    bk_set_kv "${dir}/conf" A 'x&\1/|'
    assert_eq $'A=x&\\1/|\n# A=0\n  A=2\nB=2' "$(<"${dir}/conf")"
    assert_mode 640 "${dir}/conf"
    bk_set_kv "${dir}/conf" C ''
    bk_set_kv "${dir}/conf" PermitRootLogin no ' '
    assert_eq $'A=x&\\1/|\n# A=0\n  A=2\nB=2\nC=\nPermitRootLogin no' "$(<"${dir}/conf")"
    inode="$(ls -i -- "${dir}/conf")"
    bk_set_kv "${dir}/conf" B 2
    assert_eq "${inode}" "$(ls -i -- "${dir}/conf")"
    printf 'key=lower\nKEY=old\nlast' >"${dir}/conf"
    shopt -s nocasematch
    bk_set_kv "${dir}/conf" KEY new
    printf 'key=lower\nKEY=new\nlast' >"${dir}/expected"
    cmp -- "${dir}/expected" "${dir}/conf"
    bk_set_kv "${dir}/conf" C value
    printf '\nC=value\n' >>"${dir}/expected"
    cmp -- "${dir}/expected" "${dir}/conf"
    if bk_set_kv "${dir}/conf" '' x 2>/dev/null || bk_set_kv "${dir}/conf" A $'1\nB=3' 2>/dev/null ||
        bk_set_kv "${dir}/conf" A x '' 2>/dev/null; then
        bk_die 'An empty key or separator, or a multi-line value, was accepted'
    fi
    assert_eq '' "$(find "${dir}" -mindepth 1 -name 'tmp.*')"
}

test_remove_lines() {
    local dir
    local inode

    make_fixture_dir dir
    printf '/dev/sda1 / ext4 defaults 0 1\n/swapfile none swap sw 0 0\n/swapfile2 none swap sw 0 0\n' >"${dir}/fstab"
    chmod 0644 "${dir}/fstab"
    bk_remove_lines "${dir}/fstab" '^/swapfile[0-9]* '
    assert_eq '/dev/sda1 / ext4 defaults 0 1' "$(<"${dir}/fstab")"
    assert_mode 644 "${dir}/fstab"
    inode="$(ls -i -- "${dir}/fstab")"
    bk_remove_lines "${dir}/fstab" '^/swapfile'
    assert_eq "${inode}" "$(ls -i -- "${dir}/fstab")"
    bk_remove_lines "${dir}/fstab" '.'
    assert_eq '' "$(<"${dir}/fstab")"
    printf 'keep\nDROP\ndrop' >"${dir}/fstab"
    shopt -s nocasematch
    bk_remove_lines "${dir}/fstab" '^DROP$'
    printf 'keep\ndrop' >"${dir}/expected"
    cmp -- "${dir}/expected" "${dir}/fstab"
    if bk_remove_lines "${dir}/fstab" '' 2>/dev/null; then
        bk_die 'An empty pattern was accepted'
    fi
}

test_stamp() {
    local dir

    make_fixture_dir dir
    if bk_stamp_matches "${dir}/stamp" 1.0; then
        bk_die 'A missing stamp matched'
    fi
    bk_stamp_write "${dir}/stamp" 1.0
    bk_stamp_matches "${dir}/stamp" 1.0
    if bk_stamp_matches "${dir}/stamp" 1.1; then
        bk_die 'A different stamp matched'
    fi
    bk_stamp_write "${dir}/stamp" $'release\n'
    bk_stamp_matches "${dir}/stamp" $'release\n'
    shopt -s nocasematch
    if bk_stamp_matches "${dir}/stamp" release || bk_stamp_matches "${dir}/stamp" $'RELEASE\n'; then
        bk_die 'A different stamp matched'
    fi
}

test_sha256_sums() {
    local checker=(sha256sum)
    local dir

    make_fixture_dir dir
    mkdir -- "${dir}/other"
    printf 'abc' >"${dir}/a.tar.gz"
    printf 'def' >"${dir}/-b"
    printf 'literal dash' >"${dir}/-"
    printf 'x' >"${dir}/other/c"
    bk_sha256_sums "${dir}/SHA256SUMS" "${dir}/a.tar.gz" "${dir}/-b" "${dir}/-"
    bk_sha256_sums "${dir}/a.tar.gz.sha256" "${dir}/a.tar.gz"
    assert_eq 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad  a.tar.gz' "$(<"${dir}/a.tar.gz.sha256")"
    if ! bk_has_cmd sha256sum; then
        checker=(shasum -a 256)
    fi
    printf 'x' >"${dir}/trailing"$'\r'
    if bk_sha256_sums "${dir}/SHA256SUMS" "${dir}/SHA256SUMS" 2>/dev/null ||
        bk_sha256_sums "${dir}/SHA256SUMS" 2>/dev/null ||
        bk_sha256_sums "${dir}/SHA256SUMS" "${dir}/trailing"$'\r' 2>/dev/null; then
        bk_die 'An invalid checksum list was accepted'
    fi
    (cd -- "${dir}" && "${checker[@]}" -c SHA256SUMS </dev/null >/dev/null)
    if bk_sha256_sums "${dir}/SHA256SUMS" "${dir}/other/c" 2>/dev/null; then
        bk_die 'A file outside the sums directory was accepted'
    fi
    printf 'x' >"${dir}/back\\slash"
    if bk_sha256_sums "${dir}/SHA256SUMS" "${dir}/back\\slash" 2>/dev/null; then
        bk_die 'A backslash in a file name was accepted'
    fi
}

test_sha256() {
    local bin
    local dir
    local status=0
    local digest='ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'

    make_fixture_dir dir
    printf 'abc' >"${dir}/-file"
    assert_eq "${digest}" "$(bk_sha256 "${dir}/-file")"
    assert_eq "${digest}" "$(printf 'abc' | bk_sha256)"
    bk_sha256_verify "${dir}/-file" "${digest^^}"
    (bk_sha256_verify "${dir}/-file" "${digest/b/c}") 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    status=0
    (bk_sha256_verify "${dir}/-file" "${digest} ") 2>/dev/null || status=$?
    assert_eq 1 "${status}"

    # Only shasum on PATH, as on older macOS.
    if bin="$(type -P shasum)"; then
        mkdir -- "${dir}/bin"
        ln -s "${bin}" "${dir}/bin/shasum"
        cd -- "${dir}"
        assert_eq "${digest}" "$(PATH=./bin bk_sha256 ./-file)"
    fi
}

test_extract_tar() {
    local dir
    local status=0

    make_fixture_dir dir
    chmod g+s "${dir}"
    mkdir -p -- "${dir}/src/pkg-1/bin"
    printf 'tool\n' >"${dir}/src/pkg-1/bin/tool"
    printf 'readme\n' >"${dir}/src/pkg-1/README"
    tar -czf "${dir}/pkg.tar.gz" -C "${dir}/src" pkg-1

    cd -- "${dir}"
    cp -- pkg.tar.gz 'build:1.tar.gz'
    TAR_OPTIONS=--strip-components=1 bk_extract 'build:1.tar.gz' "${dir}/out/all"
    assert_eq 'tool' "$(<"${dir}/out/all/pkg-1/bin/tool")"
    if [[ -g "${dir}/out" && ! -g "${dir}/out/all" ]]; then
        bk_die 'Extracted directory lost the inherited setgid bit'
    fi
    bk_extract "${dir}/pkg.tar.gz" "${dir}/out/strip" --strip 1 pkg-1/bin/tool
    assert_eq 'tool' "$(<"${dir}/out/strip/bin/tool")"
    assert_missing "${dir}/out/strip/README"
    assert_eq $'all\nstrip' "$(ls -- "${dir}/out")"

    bk_extract "${dir}/pkg.tar.gz" "${dir}/out/all" 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    status=0
    bk_extract "${dir}/pkg.tar.gz" "${dir}/out/x" 'pkg-*' 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    status=0
    bk_extract "${dir}/pkg.tar.gz" "${dir}/out/x" pkg-1/missing 2>/dev/null || status=$?
    if ((status == 0)); then
        bk_die 'Extracting a missing member must fail'
    fi
    status=0
    cp -- "${dir}/pkg.tar.gz" "${dir}/pkg.rar"
    bk_extract "${dir}/pkg.rar" "${dir}/out/x" 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    chmod 0555 "${dir}/src/pkg-1/bin"
    tar -cf "${dir}/readonly.tar" -C "${dir}/src" pkg-1
    chmod 0755 "${dir}/src/pkg-1/bin"
    if bk_extract "${dir}/readonly.tar" "${dir}/out/x" pkg-1 missing 2>/dev/null; then
        bk_die 'Partial extraction with a missing member succeeded'
    fi
    assert_eq $'all\nstrip' "$(ls -- "${dir}/out")"
}

test_extract_refuses_concurrent_destination() {
    local dir

    make_fixture_dir dir
    touch "${dir}/entry"
    tar -cf "${dir}/pkg.tar" -C "${dir}" entry
    # Create the competing destination while the archive is being read.
    tar() {
        mkdir -p -- "${dir}/published" || return
        command tar "$@"
    }
    if bk_extract "${dir}/pkg.tar" "${dir}/published" 2>/dev/null; then
        bk_die 'Extraction succeeded after the destination appeared'
    fi
    [[ -d "${dir}/published" ]]
    assert_eq '' "$(ls -A -- "${dir}/published")"
}

test_extract_rejects_parent_members() {
    local dir
    local status=0

    make_fixture_dir dir
    mkdir -- "${dir}/src"
    printf 'x\n' >"${dir}/src/evil"
    if bk_is_os linux; then
        tar -cf "${dir}/evil.tar" -C "${dir}/src" --transform 's,^,../,' evil
    else
        tar -cf "${dir}/evil.tar" -C "${dir}/src" -s ',^,../,' evil
    fi
    bk_extract "${dir}/evil.tar" "${dir}/out/x" 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    assert_missing "${dir}/out/x"
    assert_missing "${dir}/out/evil"

    status=0
    make_zip "${dir}/evil.zip" 'ok' '..\evil'
    bk_extract "${dir}/evil.zip" "${dir}/out/x" 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    assert_missing "${dir}/out/x"
}

test_extract_zip() {
    local dir
    local status=0

    make_fixture_dir dir
    make_zip "${dir}/pkg.zip.zip" other
    if bk_extract "${dir}/pkg.zip" "${dir}/out/missing" 2>/dev/null; then
        bk_die 'A sibling ZIP was extracted for a missing archive'
    fi
    assert_missing "${dir}/out/missing"
    printf 'invalid ZIP\n' >"${dir}/pkg.zip"
    if bk_extract "${dir}/pkg.zip" "${dir}/out/invalid" 2>/dev/null; then
        bk_die 'A sibling ZIP was extracted for an invalid archive'
    fi
    assert_missing "${dir}/out/invalid"
    make_zip "${dir}/pkg.zip" 'pkg/a' 'pkg/b'
    UNZIP=-l bk_extract "${dir}/pkg.zip" "${dir}/out/all"
    assert_eq 'pkg/a' "$(<"${dir}/out/all/pkg/a")"
    bk_extract "${dir}/pkg.zip" "${dir}/out/one" pkg/b
    assert_present "${dir}/out/one/pkg/b"
    assert_missing "${dir}/out/one/pkg/a"
    bk_extract "${dir}/pkg.zip" "${dir}/out/x" --strip 1 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    status=0
    # unzip reads an open descriptor, so wildcard characters in the path stay literal.
    cp -- "${dir}/pkg.zip" "${dir}/p[1].zip"
    bk_extract "${dir}/p[1].zip" "${dir}/out/literal"
    assert_present "${dir}/out/literal/pkg/a"
    assert_eq $'all\nliteral\none' "$(ls -- "${dir}/out")"
}

# Run
main() {
    local name
    local names=()
    local failed=0

    # Each test runs in a fresh process so errexit stays active inside it.
    if [[ "${1:-}" == '--run' ]]; then
        trap bk_cleanup_run EXIT
        "$2"
        return
    fi

    mapfile -t names <<<"$(compgen -A function test_)"
    for name in "${names[@]}"; do
        if "${BASH}" "${BASH_SOURCE[0]}" --run "${name}"; then
            bk_success "Passed: ${name}"
        else
            bk_error "Failed: ${name}"
            failed=$((failed + 1))
        fi
    done

    if ((failed > 0)); then
        bk_die "${failed} of ${#names[@]} tests failed"
    fi
}

main "$@"
