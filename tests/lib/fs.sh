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

    bk_ensure_line "${dir}/empty" $'y\nx.*' 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    status=0
    bk_ensure_line "${dir}/missing" 'x' 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    assert_eq '' "$(find "${dir}" -mindepth 1 -name 'tmp.*')"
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
