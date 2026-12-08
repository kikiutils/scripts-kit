import { cryptoSha256 } from '@kikiutils/shared/crypto-hash';
import axios from 'axios';

interface GithubRelease {
    assets: Array<{
        browser_download_url: string;
        digest: null | string;
        name: string;
    }>;
    tag_name: string;
}

export async function downloadGithubReleaseAsset(release: GithubRelease, name: string) {
    const asset = release.assets.find((asset) => asset.name === name);
    const checksum = /^sha256:([\da-f]{64})$/.exec(asset?.digest ?? '')?.[1];
    if (!asset || !checksum) throw new Error(`Release ${release.tag_name} has no asset ${name} with a SHA-256 digest.`);
    return await downloadVerified(asset.browser_download_url, checksum, name);
}

export async function downloadVerified(url: string, sha256: string, label: string) {
    const response = await axios.get<ArrayBuffer>(
        url,
        {
            responseType: 'arraybuffer',
            validateStatus: null,
        },
    );

    if (response.status < 200 || response.status >= 300) throw new Error(`Failed to download ${label}: HTTP ${response.status}.`);
    const data = new Uint8Array(response.data);
    const actual = cryptoSha256(data);
    if (actual !== sha256) throw new Error(`SHA-256 mismatch for ${label}: expected ${sha256}, got ${actual}. Rerun; if it persists, verify the file with its publisher before updating the checksum.`);
    return data;
}

export async function fetchLatestGithubRelease(repository: string, tagPattern: RegExp) {
    const { data: release, status } = await axios.get<GithubRelease>(
        `https://api.github.com/repos/${repository}/releases/latest`,
        {
            headers: { accept: 'application/vnd.github+json' },
            validateStatus: null,
        },
    );

    if (status < 200 || status >= 300) throw new Error(`Failed to fetch the latest ${repository} release: HTTP ${status}.`);
    if (!tagPattern.test(release.tag_name)) throw new Error(`Unexpected ${repository} release tag ${release.tag_name}; check the release and update the pattern.`);

    return release;
}
