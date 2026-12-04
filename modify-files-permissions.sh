#!/usr/bin/env bash

# TODO: Stream paths and batch chmod calls. With 26,000 individually ignored files,
# the exclusion arguments exceeded ARG_MAX on Linux and find could not start.

set -euo pipefail
shopt -s inherit_errexit

# Standalone with its own logging: copied unchanged into every repo, including repos without bash-kit.
script_parent="${BASH_SOURCE[0]%"${BASH_SOURCE[0]##*/}"}"
SCRIPT_DIR="$(CDPATH='' cd -P -- "${script_parent:-.}" && pwd && printf .)"
readonly SCRIPT_DIR="${SCRIPT_DIR%$'\n.'}"
unset script_parent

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
PATH_LIST_FILE=''

# Functions
log_error() {
    printf '[modify-files-permissions] ERROR: %s\n' "$*" >&2
}

# Use an output variable because a filename can end in a newline.
find_path_pattern() {
    local -n result="$1"
    local literal="${2#./}"

    literal="${literal%/}"
    literal="${literal//\\/\\\\}"
    literal="${literal//\*/\\*}"
    literal="${literal//\?/\\?}"
    literal="${literal//\[/\\[}"
    # shellcheck disable=SC2034 # result is a nameref to the caller's variable.
    result="./${literal}"
}

# Run
main() {
    local entry
    local mode
    local path
    local pattern
    local status=0
    local excluded_paths=()
    local prune_args=(-name .git)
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

        find_path_pattern pattern "${path}"
        permission_args+=(\( -type f -path "${pattern}" -exec chmod "${mode}" {} + \) -o)
    done

    PATH_LIST_FILE="$(mktemp)"
    trap 'rm -f -- "${PATH_LIST_FILE}"' EXIT
    git ls-files --others --ignored --exclude-standard --directory -z >"${PATH_LIST_FILE}"
    mapfile -d '' -t excluded_paths <"${PATH_LIST_FILE}"
    if ((${#excluded_paths[@]})); then
        # Git also lists an unignored directory when all its files are ignored.
        printf './%s\0' "${excluded_paths[@]%/}" | git check-ignore -z --stdin >"${PATH_LIST_FILE}" || status=$?
        if ((status > 1)); then
            return "${status}"
        fi
        mapfile -d '' -t excluded_paths <"${PATH_LIST_FILE}"
    fi

    # Git lists a submodule or an untracked checkout as a single path.
    git ls-files --cached --others --exclude-standard -z >"${PATH_LIST_FILE}"
    while IFS= read -r -d '' path; do
        if [[ -e "${path%/}/.git" ]]; then
            excluded_paths+=("${path}")
        fi
    done <"${PATH_LIST_FILE}"

    for path in "${excluded_paths[@]}" "${CUSTOM_IGNORED_PATHS[@]}"; do
        find_path_pattern pattern "${path}"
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
