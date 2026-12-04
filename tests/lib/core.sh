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

test_log_goes_to_stderr() {
    local stdout

    stdout="$(NO_COLOR=1 bk_info 'Hello' 2>/dev/null)"
    assert_eq '' "${stdout}"
    stdout="$(NO_COLOR=1 BK_LOG_NAME=demo.sh bk_warn 'Careful: x' 2>&1)"
    assert_eq '[demo] WARN: Careful: x' "${stdout}"
}

test_debug_follows_verbose() {
    local output

    output="$(VERBOSE=0 bk_debug 'Hidden' 2>&1)"
    assert_eq '' "${output}"
    output="$(NO_COLOR=1 VERBOSE=yes bk_debug 'Shown' 2>&1)"
    assert_contains 'DEBUG: Shown' "${output}"
}

test_die_exit_codes() {
    local status=0

    (bk_die 'Boom' 3) 2>/dev/null || status=$?
    assert_eq 3 "${status}"
    status=0
    (bk_die_usage 'Bad option') 2>/dev/null || status=$?
    assert_eq 2 "${status}"
    status=0
    # shellcheck disable=SC2016
    "${BASH}" -ec 'source "$1"; bk_die_usage "Missing value" 2>&-' _ "${BK_DIR}/common.sh" || status=$?
    assert_eq 2 "${status}"
}

test_require_cmd_lists_all_missing() {
    local dir
    local output
    local status=0

    output="$(IFS=: bk_require_cmd bash bk-missing-a bk-missing-b 2>&1)" || status=$?
    assert_eq 1 "${status}"
    assert_contains 'bk-missing-a bk-missing-b' "${output}"
    bk_require_cmd bash
    make_fixture_dir dir
    cd -- "${dir}"
    touch probe
    if PATH=. bk_has_cmd probe; then
        bk_die 'Found a non-executable command'
    fi
    chmod 700 probe
    (
        PATH=".:${PATH}"
        bk_require_cmd probe bk_info printf
        hash -p ./removed probe
        shopt -s checkhash
        bk_require_cmd probe
    )
}

test_os_mapping() {
    assert_eq linux "$(OSTYPE=linux-gnu bk_os)"
    assert_eq macos "$(OSTYPE=darwin23 bk_os)"
    assert_eq windows "$(OSTYPE=msys bk_os)"
    assert_eq unknown "$(OSTYPE=freebsd14 bk_os)"
}

test_arch_mapping() {
    local pair

    # Not named machine: bk_arch's own local would shadow it inside the stub.
    for pair in x86_64:x86_64 amd64:x86_64 arm64:aarch64 aarch64:aarch64 armv7l:armv7 riscv64:riscv64; do
        # Shadows the uname binary for this subshell only.
        # shellcheck disable=SC2329
        assert_eq "${pair#*:}" "$(
            uname() { printf '%s\n' "${pair%%:*}"; }
            bk_arch
        )"
    done
}

test_platform_pick_and_require() {
    local os
    local arch
    local status=0

    os="$(bk_os)"
    arch="$(bk_arch)"
    assert_eq 'b=c' "$(bk_platform_pick "none:none=a" "${os}:${arch}=b=c")"
    if bk_platform_pick "${os}:${arch}=selected" >&- 2>/dev/null; then
        bk_die 'Platform selection succeeded with stdout closed'
    fi
    bk_platform_pick none:none=a 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    bk_require_platform none:none "${os}:*"
    status=0
    (bk_require_platform none:none) 2>/dev/null || status=$?
    assert_eq 1 "${status}"
}

test_os_release() {
    local ID='caller'
    local id
    local status=0

    if [[ ! -e /etc/os-release && ! -e /usr/lib/os-release ]]; then
        return 0
    fi

    id="$(bk_os_release ID)"
    bk_os_release ID >/dev/null
    assert_eq 'caller' "${ID}"
    BK_MISSING_FIELD=caller bk_os_release BK_MISSING_FIELD >/dev/null || status=$?
    assert_eq 1 "${status}"
    bk_require_os_release none:1 "${id}:*"
    status=0
    (bk_require_os_release none:1) 2>/dev/null || status=$?
    assert_eq 1 "${status}"
}

test_root_checks() {
    local output
    local status=0

    if bk_is_root; then
        bk_require_root
        (bk_require_not_root) 2>/dev/null || status=$?
        assert_eq 1 "${status}"
        return
    fi

    output="$(bk_require_root a 'b c' 2>&1)" || status=$?
    assert_eq 1 "${status}"
    assert_contains 'a b\ c' "${output}"
    bk_require_not_root
}

test_cpu_count() {
    local count

    count="$(bk_cpu_count)"
    if ((count < 1)); then
        bk_die "Invalid CPU count: ${count}"
    fi

    assert_eq 1 "$(bk_cpu_count --max 1)"
    assert_eq 1 "$(IFS=, bk_cpu_count --max 01)"
    assert_eq "${count}" "$(bk_cpu_count --max 18446744073709551615)"
    if bk_cpu_count --max 00 2>/dev/null || bk_cpu_count --max invalid 2>/dev/null; then
        bk_die 'Expected an invalid CPU limit to fail'
    fi
}

test_realpath() {
    local dir

    make_fixture_dir dir
    mkdir -p "${dir}/real/sub"
    ln -s real "${dir}/relative-link"
    ln -s "${dir}/real" "${dir}/absolute-link"
    ln -s relative-link "${dir}/chained-link"
    ln -s loop-b "${dir}/loop-a"
    ln -s loop-a "${dir}/loop-b"
    mkdir -- "${dir}/"$'line\n'
    ln -s $'line\n' "${dir}/multiline-link"
    touch "${dir}/file"
    if bk_realpath "${dir}/file/" 2>/dev/null || bk_realpath "${dir}/file/child" 2>/dev/null; then
        bk_die 'A regular file cannot be used as a directory'
    fi

    assert_eq "${dir}/"$'line\n/file' "$(bk_realpath "${dir}/multiline-link/file")"
    assert_eq "${dir}/real/sub" "$(bk_realpath "${dir}/relative-link/sub")"
    assert_eq "${dir}/real/new/file" "$(bk_realpath "${dir}/absolute-link/new/file")"
    assert_eq "${dir}/real" "$(bk_realpath "${dir}/chained-link")"
    assert_eq "${dir}/real" "$(bk_realpath "${dir}/real/sub/..")"
    assert_eq "${dir}/real" "$(bk_realpath "${dir}/real/")"
    assert_eq '/' "$(bk_realpath /)"
    if bk_realpath '' 2>/dev/null; then
        bk_die 'An empty path resolved successfully'
    fi
    assert_eq "${dir}/real" "$(cd -- "${dir}" && bk_realpath real)"
    if bk_realpath "${dir}/missing/.." 2>/dev/null; then
        bk_die "'..' below a missing directory must fail"
    fi

    if bk_realpath "${dir}/loop-a" 2>/dev/null; then
        bk_die 'Symlink loop must fail'
    fi
}

test_is_under() {
    local dir

    make_fixture_dir dir
    mkdir -p "${dir}/root/sub" "${dir}/outside" "${dir}/root-sibling"
    ln -s "${dir}/outside" "${dir}/root/escape"

    bk_is_under "${dir}/root" "${dir}/root/sub"
    bk_is_under "${dir}/root" "${dir}/root/missing/file"
    bk_is_under / "${dir}"
    if bk_is_under / /; then
        bk_die 'The filesystem root is not its own descendant'
    fi
    if bk_is_under "${dir}/root" "${dir}/root"; then
        bk_die 'Root itself is not under root'
    fi

    if bk_is_under "${dir}/root" "${dir}/root/escape/file"; then
        bk_die 'Symlink escape must not count as under root'
    fi

    if bk_is_under "${dir}/root" "${dir}/root-sibling"; then
        bk_die 'Sibling with a shared prefix is not under root'
    fi
}

test_require_under() {
    local dir
    local status=0

    make_fixture_dir dir
    mkdir -p "${dir}/root/real"
    ln -s "${dir}/root/real" "${dir}/root/link"

    bk_require_under "${dir}/root" "${dir}/root/real/new" --no-symlink
    (
        cd -- "${dir}/root"
        bk_require_under . real/new --no-symlink
        if (bk_require_under '' real/new --no-symlink) 2>/dev/null; then
            bk_die 'An empty root accepted a relative path'
        fi
        bk_require_under ./real/ "${dir}/root//real/./new" --no-symlink
    )
    # Root / must not collapse into an empty prefix.
    bk_require_under / "${dir}/root/real/new"
    bk_require_under "${dir}/root" "${dir}/root/link/new"
    (bk_require_under "${dir}/root" "${dir}/root/link/new" --no-symlink) 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    status=0
    (bk_require_under "${dir}/root" "${dir}/root/real/../real/new" --no-symlink) 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    status=0
    (bk_require_under "${dir}/root" "${dir}/other") 2>/dev/null || status=$?
    assert_eq 1 "${status}"
}

test_rm_under_removes_targets() {
    local dir

    make_fixture_dir dir
    mkdir -p "${dir}/root/a/b" "${dir}/root/c" "${dir}/outside"
    touch "${dir}/outside/keep" "${dir}/root/-dash"
    ln -s "${dir}/outside" "${dir}/root/link"

    bk_rm_under "${dir}/root" "${dir}/root/a/" "${dir}/root/link" "${dir}/root/-dash"
    assert_missing "${dir}/root/a"
    assert_missing "${dir}/root/link"
    assert_missing "${dir}/root/-dash"
    assert_present "${dir}/outside/keep"
    assert_present "${dir}/root/c"
    (cd -- "${dir}/root" && bk_rm_under "${dir}/root" c)
    assert_missing "${dir}/root/c"
    bk_rm_under "${dir}/root"

    # Read-only trees are removed without touching directories reached through symlinks.
    mkdir -p "${dir}/root/tree/ro/none" "${dir}/outside/ro"
    ln -s "${dir}/outside/ro" "${dir}/root/tree/ro/link"
    chmod 0555 "${dir}/outside/ro" "${dir}/root/tree/ro" "${dir}/root/tree"
    chmod 0000 "${dir}/root/tree/ro/none"
    bk_rm_under "${dir}/root" "${dir}/root/tree"
    assert_missing "${dir}/root/tree"
    assert_eq "${dir}/outside/ro" "$(find "${dir}/outside/ro" -maxdepth 0 -perm 555)"
    chmod 0755 "${dir}/outside/ro"
}

test_cleanup_removes_read_only_trees() {
    local dir
    local status=0

    make_fixture_dir dir
    # shellcheck disable=SC2016
    "${BASH}" -c '
        set -euo pipefail
        source "$1"
        trap bk_cleanup_run EXIT
        bk_mktemp_dir tmp "$2"
        mkdir -p -- "${tmp}/a/b"
        chmod 0555 "${tmp}/a" "${tmp}"
        chmod 0000 "${tmp}/a/b"
    ' _ "${SCRIPT_DIR}/../../public/common.sh" "${dir}" || status=$?
    assert_eq 0 "${status}"
    assert_eq '' "$(ls -A -- "${dir}")"
}

test_cleanup_rejects_unnamed_paths() {
    local dir
    local target

    make_fixture_dir dir
    # Registration alone must reject these, before cleanup can traverse them to change permissions.
    for target in / "${dir}/." "${dir}/../"; do
        # shellcheck disable=SC2016
        if "${BASH}" -c 'source "$1"; bk_cleanup_add_path "$2"' _ "${SCRIPT_DIR}/../../public/common.sh" "${target}" 2>/dev/null; then
            bk_die "Cleanup accepted an unnamed path: ${target}"
        fi
    done
}

test_rm_under_refuses_unsafe_targets() {
    local dir
    local target

    make_fixture_dir dir
    mkdir -p "${dir}/root/a" "${dir}/outside"
    touch "${dir}/root/file"
    touch "${dir}/outside/keep"
    ln -s "${dir}/outside" "${dir}/root/link"

    for target in "${dir}/root" "${dir}/root/" "${dir}/root/a/.." "${dir}/root/." "${dir}/outside/keep" \
        "${dir}/root/link/keep" "${dir}/root/../outside" "${dir}/root/file/child"; do
        if bk_rm_under "${dir}/root" "${dir}/root/a" "${target}" 2>/dev/null; then
            bk_die "Removal must be refused: ${target}"
        fi

        # Validation happens before any removal.
        assert_present "${dir}/root/a"
    done

    assert_present "${dir}/outside/keep"
    if bk_rm_under / "${dir}" 2>/dev/null; then
        bk_die 'Removal under / must be refused'
    fi

    if bk_rm_under "${dir}/missing" "${dir}/missing/x" 2>/dev/null; then
        bk_die 'Missing root must be refused'
    fi
}

test_cleanup_runs_in_reverse_and_keeps_status() {
    local dir
    local output
    local status=0

    make_fixture_dir dir
    mkdir -- "${dir}/other"
    touch "${dir}/other/registered"
    ln -s . "${dir}/current"
    # A separate process, because the EXIT trap belongs to its main shell.
    # shellcheck disable=SC2016
    output="$("${BASH}" -c '
        set -euo pipefail
        source "$1"
        first() { printf "first\n"; }
        second() { printf "second\n"; }
        late() { printf "late\n"; }
        failing() {
            local file
            bk_mktemp_file file .
            printf "%s\n" "${file}" >created-at-exit
            bk_cleanup_add_fn late
            return 1
        }
        trap bk_cleanup_run EXIT
        bk_cleanup_add_fn first
        bk_cleanup_add_fn failing
        bk_cleanup_add_fn second
        cd -- "$2/current"
        bk_cleanup_add_path registered
        touch registered
        ln -s other/registered registered-link
        bk_cleanup_add_path registered-link
        bk_mktemp_file args .
        printf "%s\n" "${args}" >created
        bk_mktemp_file via_link "$2/current"
        printf "%s\n" "${via_link##*/}" >created-via-link
        touch "other/${via_link##*/}"
        (
            trap bk_cleanup_run EXIT
            bk_mktemp_file child .
            printf "%s\n" "${child}" >child-path
            bk_cleanup_run
            [[ ! -e "${child}" ]]
            touch "${child}"
        )
        [[ -e "${args}" && -e "$(<child-path)" ]]
        unlink "$2/current"
        ln -s other "$2/current"
        [[ "$(bk_realpath registered)" -ef registered ]]
        cd -- "$2/other"
        exec 2>&-
        exit 7
    ' _ "${SCRIPT_DIR}/../../public/common.sh" "${dir}" 2>/dev/null)" || status=$?

    assert_eq 7 "${status}"
    assert_eq $'second\nlate\nfirst' "${output}"
    assert_missing "${dir}/other/$(<"${dir}/other/created-at-exit")"
    assert_missing "${dir}/registered"
    assert_missing "${dir}/registered-link"
    assert_missing "${dir}/$(<"${dir}/created")"
    assert_missing "${dir}/$(<"${dir}/created-via-link")"
    assert_present "${dir}/other/$(<"${dir}/created-via-link")"
    assert_present "${dir}/other/registered"
}

test_mktemp_modes_and_parent() {
    local dir
    local file
    local nested

    umask 0377
    make_fixture_dir dir
    assert_eq "${dir}" "$(find "${dir}" -maxdepth 0 -perm 700)"
    bk_mktemp_file file "${dir}"
    chmod -- g+s "${dir}"
    bk_mktemp_dir nested "${dir}/"
    assert_eq "${dir}" "${file%/*}"
    assert_eq "${dir}" "${nested%/*}"
    assert_present "${file}"
    assert_eq "${nested}" "$(find "${nested}" -maxdepth 0 -perm 700)"
    assert_eq "${file}" "$(find "${file}" -perm 600)"
    assert_eq 0377 "$(umask)"
}

test_require_env() {
    local output
    local status=0

    unset BK_UNSET
    BK_SET=x bk_require_env BK_SET
    output="$(IFS=: BK_EMPTY='' bk_require_env BK_EMPTY BK_UNSET 2>&1)" || status=$?
    assert_eq 1 "${status}"
    assert_contains 'BK_EMPTY BK_UNSET' "${output}"
    status=0
    (name='' bk_require_env name) 2>/dev/null || status=$?
    assert_eq 1 "${status}"
    missing=x bk_require_env missing
}

test_env_bool() {
    local value
    local status

    unset BK_UNSET_FLAG

    for value in 1 true TRUE Yes on; do
        BK_FLAG="${value}" bk_env_bool BK_FLAG
    done

    for value in 0 false No OFF ''; do
        if BK_FLAG="${value}" bk_env_bool BK_FLAG; then
            bk_die "Expected false: ${value}"
        fi
    done

    if bk_env_bool BK_UNSET_FLAG; then
        bk_die 'Unset defaults to false'
    fi

    bk_env_bool BK_UNSET_FLAG true
    status=0
    (BK_FLAG=maybe bk_env_bool BK_FLAG) 2>/dev/null || status=$?
    assert_eq 1 "${status}"
}

test_path_prepend() {
    local dir='/bin'
    local BK_TEST_PATH='/a:/b'
    local BK_EMPTY_PATH=''

    bk_path_prepend /b BK_TEST_PATH
    bk_path_prepend /local/bin dir
    assert_eq '/local/bin:/bin' "${dir}"
    assert_eq '/a:/b' "${BK_TEST_PATH}"
    bk_path_prepend /c BK_TEST_PATH
    assert_eq '/c:/a:/b' "${BK_TEST_PATH}"
    bk_path_prepend /a/b BK_TEST_PATH
    assert_eq '/a/b:/c:/a:/b' "${BK_TEST_PATH}"
    bk_path_prepend /x BK_EMPTY_PATH
    assert_eq '/x' "${BK_EMPTY_PATH}"
    # Exported, so child processes see it.
    assert_eq '/a/b:/c:/a:/b' "$(bash -c 'printf "%s\n" "${BK_TEST_PATH}"')"
}

test_args() {
    local status=0

    bk_need_value --out value
    (bk_need_value --out) 2>/dev/null || status=$?
    assert_eq 2 "${status}"
    bk_has_flag -c -x -c
    if bk_has_flag -c -cx; then
        bk_die 'Combined flags must not match'
    fi

    if bk_has_flag -c -- -c; then
        bk_die "Flags after '--' must not match"
    fi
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
