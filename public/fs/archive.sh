# shellcheck shell=bash
# Requires common.sh. Commands: tar for tar archives, unzip for zip.

if [[ -v _BK_LOADED_fs_archive && "${_BK_LOADED_fs_archive@a}" == *r* ]]; then
    return 0
fi
readonly _BK_LOADED_fs_archive=1

# Usage: bk_extract ARCHIVE DEST [--strip N] [MEMBER...]  [parent-shell]
# Extracts into a staging directory beside DEST, then renames it to DEST, which must not exist yet.
# The format comes from the extension; tar detects the compression itself. --strip is tar-only.
bk_extract() {
    local archive="$1"
    local dest="$2"
    local kind
    local member
    local parent
    local root
    local staging
    local status=0
    local strip=''

    shift 2
    if [[ "${1:-}" == '--strip' ]]; then
        strip="$2"
        shift 2
    fi

    case "${archive}" in
    *.zip) kind=zip ;;
    *.tar | *.tar.gz | *.tgz | *.tar.xz | *.txz | *.tar.bz2 | *.tbz2 | *.tar.zst | *.tzst) kind=tar ;;
    *)
        bk_error "Unsupported archive type: ${archive}"
        return 1
        ;;
    esac
    if [[ "${kind}" == zip && -n "${strip}" ]]; then
        bk_error "Cannot strip components from a zip archive: ${archive}"
        return 1
    fi
    # bsdtar and unzip interpret member names as patterns.
    for member in "$@"; do
        if [[ "${member}" == *[\*\?\[\\]* ]]; then
            bk_error "Archive member contains a wildcard character: ${member}"
            return 1
        fi
        if [[ "${member}" == -* ]]; then
            bk_error "Archive member must not start with '-': ${member}"
            return 1
        fi
    done
    # An explicit path also keeps GNU tar from treating a colon as a remote host separator.
    if [[ "${archive}" != /* ]]; then
        archive="./${archive}"
    fi
    _bk_anchor_path dest || return
    while [[ "${dest}" == ?*/ ]]; do
        dest="${dest%/}"
    done
    if bk_path_exists "${dest}"; then
        bk_error "Destination already exists: ${dest}"
        return 1
    fi
    parent="${dest%/*}"
    parent="${parent:-/}"
    mkdir -p -- "${parent}" || return
    # The owner-only directory hides partial content until the rename.
    _bk_mktemp_dir staging "${parent}" || return
    root="${staging}/${dest##*/}"
    if _bk_extract_into "${kind}" "${archive}" "${root}" "${strip}" "$@"; then
        # Target the parent so concurrent extracts cannot nest inside the winning directory.
        mv -n -- "${root}" "${parent}/" || status=$?
        if ((status == 0)) && [[ -d "${root}" ]]; then
            bk_error "Destination already exists: ${dest}"
            status=1
        fi
    else
        status=1
    fi
    if ((status != 0)); then
        # An archive may leave read-only directories even when extraction fails.
        find "${staging}" -type d ! -perm -0700 -exec chmod u+rwx {} \; || return
        bk_rm_under "${staging}" "${staging}/list" "${root}" || return
    fi
    rmdir -- "${staging}" || return
    return "${status}"
}

# Usage: _bk_extract_into KIND ARCHIVE ROOT STRIP MEMBER...
_bk_extract_into() (
    local kind="$1"
    local archive="$2"
    local list="${3%/*}/list"
    local root="$3"
    local name
    local strip=()

    if [[ -n "$4" ]]; then
        strip=(--strip-components "$4")
    fi
    shift 4

    # User defaults can change listing formats, flatten paths or select listing instead of extraction.
    if [[ "${kind}" == tar ]]; then
        TAR_OPTIONS='' LC_ALL=C tar -tf "${archive}" >"${list}" || return
    else
        # Info-ZIP retries ARCHIVE.zip even if ARCHIVE exists but is invalid.
        # Keep the selected file open for both listing and extraction.
        exec 3<"${archive}" || return
        ZIPINFO='' ZIPINFOOPT='' LC_ALL=C unzip -Z1 /dev/fd/3 >"${list}" || return
    fi
    # The tools also refuse or rewrite these names, but silently continuing would hide a hostile archive.
    while IFS= read -r name; do
        if [[ "${kind}" == zip ]]; then
            name="${name//\\//}"
        fi
        if [[ "${name}" == /* || "/${name}/" == */../* ]]; then
            bk_error "Unsafe archive member in ${archive}: ${name}"
            return 1
        fi
    done <"${list}"

    # ROOT can itself be named list.
    rm -f -- "${list}" || return
    mkdir -- "${root}" || return
    if [[ "${kind}" == tar ]]; then
        TAR_OPTIONS='' tar -xf "${archive}" -C "${root}" --no-same-owner --no-same-permissions "${strip[@]}" -- "$@"
    else
        # -n keeps unzip from prompting on duplicate entries.
        UNZIP='' UNZIPOPT='' unzip -qq -n /dev/fd/3 "$@" -d "${root}" </dev/null
    fi
)
