# shellcheck shell=bash
# Entry point of bash-kit: loads core/. Entry scripts source opt-in modules themselves.

# First, so older Bash stops before parsing newer syntax below instead of failing with an unrelated error.
# ast-grep-ignore: library-top-level-definitions-only
if ((BASH_VERSINFO[0] < 5 || (BASH_VERSINFO[0] == 5 && BASH_VERSINFO[1] < 1))); then
    # Log functions are not loaded yet.
    # ast-grep-ignore: stderr-via-log
    printf 'bash-kit requires Bash 5.1 or newer: %s\n' "${BASH_VERSION}" >&2
    return 1
fi

# A child shell can inherit BK_DIR's value, but not its readonly attribute.
if [[ -v BK_DIR && "${BK_DIR@a}" == *r* ]]; then
    return 0
fi

# Sourced by absolute path from the entry script, so no fork is needed.
BK_DIR="${BASH_SOURCE[0]%/*}"
readonly BK_DIR

source "${BK_DIR}/core/log.sh"
source "${BK_DIR}/core/cmd.sh"
source "${BK_DIR}/core/os.sh"
source "${BK_DIR}/core/path.sh"
source "${BK_DIR}/core/cleanup.sh"
source "${BK_DIR}/core/env.sh"
source "${BK_DIR}/core/args.sh"
