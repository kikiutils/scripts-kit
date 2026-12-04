#!/usr/bin/env bash

set -euo pipefail
shopt -s inherit_errexit

# Standalone with its own logging: copied unchanged into every repo, including repos without bash-kit.
SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR

# Constants/Variables

# Entries use 'octal-mode:literal-file-path', relative to this script.
# Ignored paths take precedence over these permissions.
readonly CUSTOM_FILE_PERMISSIONS=(

)

# Literal paths relative to this script; directories exclude their entire subtree.
readonly CUSTOM_IGNORED_PATHS=(
    # 'shared-data/'
)

# Global because the EXIT trap runs after main's locals are gone.
IGNORED_PATHS_FILE=''

# Functions
log_error() {
    printf '[modify-files-permissions] ERROR: %s\n' "$*" >&2
}

# Prints a find -path pattern that matches the literal path.
find_path_pattern() {
    local pattern="${1#./}"

    pattern="${pattern%/}"
    pattern="${pattern//\\/\\\\}"
    pattern="${pattern//\*/\\*}"
    pattern="${pattern//\?/\\?}"
    pattern="${pattern//\[/\\[}"
    printf './%s\n' "${pattern}"
}

# Run
main() {
    local entry
    local mode
    local path
    local pattern
    local git_ignored_paths=()
    local prune_args=(-path './.git')
    local permission_args=()

    cd -- "${SCRIPT_DIR}"

    for entry in "${CUSTOM_FILE_PERMISSIONS[@]}"; do
        mode="${entry%%:*}"
        path="${entry#*:}"
        if [[ "${entry}" != *:* || ! "${mode}" =~ ^[0-7]{3,4}$ || -z "${path}" ]]; then
            log_error "Invalid custom file permission: ${entry}"
            return 1
        fi

        if [[ "${mode: -1}" == [2367] ]]; then
            log_error "World-writable custom file permission: ${entry}"
            return 1
        fi

        pattern="$(find_path_pattern "${path}")"
        permission_args+=(\( -type f -path "${pattern}" -exec chmod "${mode}" {} + \) -o)
    done

    IGNORED_PATHS_FILE="$(mktemp)"
    trap 'rm -f -- "${IGNORED_PATHS_FILE}"' EXIT
    git ls-files --others --ignored --exclude-standard --directory -z >"${IGNORED_PATHS_FILE}"
    mapfile -d '' -t git_ignored_paths <"${IGNORED_PATHS_FILE}"

    for path in "${git_ignored_paths[@]}" "${CUSTOM_IGNORED_PATHS[@]}"; do
        pattern="$(find_path_pattern "${path}")"
        prune_args+=(-o -path "${pattern}")
    done

    git config --replace-all core.filemode true
    find . \( "${prune_args[@]}" \) -prune -o \
        "${permission_args[@]}" \
        \( -type d -exec chmod 700 {} + \) -o \
        \( -type f -name '*.sh' -exec chmod 700 {} + \) -o \
        \( -type f -exec chmod 600 {} + \)
}

main "$@"
