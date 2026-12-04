#!/usr/bin/env bash

set -euo pipefail
shopt -s inherit_errexit

script_parent="${BASH_SOURCE[0]%"${BASH_SOURCE[0]##*/}"}"
SCRIPT_DIR="$(CDPATH='' cd -P -- "${script_parent:-.}" && pwd && printf .)"
readonly SCRIPT_DIR="${SCRIPT_DIR%$'\n.'}"
unset script_parent
source "${SCRIPT_DIR}/public/common.sh"

# Constants/Variables
readonly DIST_REF='refs/heads/dist'

# Run
# Points the local dist branch at public/ split from HEAD; downstream repos pull it with git subtree.
main() {
    local commit
    local current=''
    local oid
    local published
    local ref

    cd -- "${SCRIPT_DIR}"

    # The split is deterministic, so unchanged history reproduces the published commits.
    commit="$(git subtree split -q --prefix=public HEAD)"

    # Compare and update against the same local tip, even if another publisher moves dist.
    published="$(git for-each-ref --format='%(objectname) %(refname)' -- "${DIST_REF}" 'refs/remotes/*/dist')"
    while IFS=' ' read -r oid ref; do
        if [[ "${ref}" == "${DIST_REF}" ]]; then
            current="${oid}"
        fi
        if [[ -n "${oid}" ]] && ! git merge-base --is-ancestor -- "${oid}" "${commit}"; then
            bk_die "Split does not descend from ${ref}: ${commit}"
        fi
    done <<<"${published}"

    # Ask Git about worktree reservations after the split, including detached rebases and bisects.
    GIT_ALLOW_PROTOCOL='file' git fetch -q --dry-run --no-tags --no-recurse-submodules \
        --no-auto-maintenance --no-write-commit-graph "${SCRIPT_DIR}" "${commit}:${DIST_REF}"

    # An empty expected value requires a new branch. Verify the snapshot even for a no-op.
    git update-ref -m 'update-dist: split public/' "${DIST_REF}" "${commit}" "${current}"
    if [[ "${current}" == "${commit}" ]]; then
        bk_info "Dist is up to date: ${commit}"
        return
    fi

    bk_success "Updated dist: ${commit}"
    bk_info 'Publish with: git push origin dist'
}

main "$@"
