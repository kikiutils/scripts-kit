#!/usr/bin/env bash

set -euo pipefail
shopt -s inherit_errexit

# Standalone with its own logging so it can lint repositories before the shared library exists.
SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR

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
    local files=()
    local status=0

    repo_root="$(git rev-parse --show-toplevel)"
    cd -- "${repo_root}"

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
    git diff --check HEAD -- || status=1

    if ((status != 0)); then
        log 'Shell checks failed'
        return "${status}"
    fi

    log 'Shell checks passed'
}

main "$@"
