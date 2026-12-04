# shellcheck shell=bash
# Entry point of bash-kit: loads core/. Entry scripts source opt-in modules themselves.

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
