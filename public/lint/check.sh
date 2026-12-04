#!/usr/bin/env bash

set -euo pipefail
shopt -s inherit_errexit

# Standalone with its own logging so it can lint repositories before the shared library exists.
script_parent="${BASH_SOURCE[0]%"${BASH_SOURCE[0]##*/}"}"
# Keep a marker after pwd's delimiter so a directory name can end in a newline.
SCRIPT_DIR="$(CDPATH='' cd -P -- "${script_parent:-.}" && pwd && printf .)"
readonly SCRIPT_DIR="${SCRIPT_DIR%$'\n.'}"
unset script_parent

# Constants/Variables
# Global because the EXIT trap runs after main's locals are gone.
LIST_FILE=''

# Functions
log() {
    printf '[check] %s\n' "$*" >&2
}

list_shell_files() {
    local -n files_ref="$1"
    local file

    git ls-files -z --cached --others --exclude-standard -- '*.sh' '*.bash' >"${LIST_FILE}"
    files_ref=()
    while IFS= read -r -d '' file; do
        # Tracked files deleted from the working tree are still listed.
        if [[ -f "${file}" ]]; then
            files_ref+=("${file}")
        fi
    done <"${LIST_FILE}"
}

# Run
main() {
    local repo_root
    local base
    local files=()
    local status=0

    repo_root="$(git rev-parse --show-toplevel && printf .)"
    cd -- "${repo_root%$'\n.'}"

    LIST_FILE="$(mktemp)"
    trap 'rm -f -- "${LIST_FILE}"' EXIT
    list_shell_files files

    if ((${#files[@]} > 0)); then
        # Run every checker so one pass reports all violations.
        log 'Checking formatting...'
        shfmt -d -- "${files[@]}" || status=1
        log 'Running ShellCheck...'
        shellcheck --rcfile "${SCRIPT_DIR}/shellcheckrc" -- "${files[@]}" || status=1
        log 'Running ast-grep...'
        ast-grep scan -c "${SCRIPT_DIR}/sgconfig.yml" -- "${files[@]}" || status=1
    fi

    log 'Checking whitespace...'
    # A repository without a first commit is compared against Git's empty tree.
    base="$(git rev-parse --verify -q HEAD || git hash-object -t tree --stdin </dev/null)"
    git diff --check "${base}" -- || status=1

    if ((status != 0)); then
        log 'Shell checks failed'
        return "${status}"
    fi

    log 'Shell checks passed'
}

main "$@"
