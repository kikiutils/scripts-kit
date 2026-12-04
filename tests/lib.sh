#!/usr/bin/env bash

set -euo pipefail
shopt -s inherit_errexit

script_parent="${BASH_SOURCE[0]%"${BASH_SOURCE[0]##*/}"}"
SCRIPT_DIR="$(CDPATH='' cd -P -- "${script_parent:-.}" && pwd && printf .)"
readonly SCRIPT_DIR="${SCRIPT_DIR%$'\n.'}"
unset script_parent
source "${SCRIPT_DIR}/../public/common.sh"

# Run
main() {
    local file
    local failed=0

    # Every file runs even after a failure so one pass reports all of them.
    for file in "${SCRIPT_DIR}"/lib/*.sh; do
        "${BASH}" "${file}" || failed=$((failed + 1))
    done

    if ((failed > 0)); then
        bk_die "${failed} test files failed"
    fi
}

main "$@"
