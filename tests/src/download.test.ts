import {
    afterAll,
    describe,
    expect,
    it,
} from 'bun:test';

import {
    downloadGithubReleaseAsset,
    downloadVerified,
} from '../../kit/src/download';

const body = new TextEncoder().encode('asset');
const bodySha256 = new Bun.CryptoHasher('sha256').update(body).digest('hex');
const otherSha256 = 'f'.repeat(64);

const server = Bun.serve({
    fetch: (request) => new URL(request.url).pathname === '/asset' ? new Response(body) : new Response(body, { status: 404 }),
    port: 0,
});

afterAll(async () => await server.stop(true));

const assetUrl = new URL('/asset', server.url).href;
const missingUrl = new URL('/missing', server.url).href;

function release(digest: null | string, name = 'asset.zip') {
    return {
        assets: [
            {
                browser_download_url: assetUrl,
                digest,
                name,
            },
        ],
        tag_name: 'v1.0.0',
    };
}

describe('downloadVerified', () => {
    it('returns the data when the checksum matches', async () => {
        expect(await downloadVerified(assetUrl, bodySha256, 'asset')).toEqual(body);
    });

    it('rejects data whose checksum differs', async () => {
        await expect(downloadVerified(assetUrl, otherSha256, 'asset')).rejects.toThrow('SHA-256 mismatch');
    });

    it('rejects a non-2xx response even when its body matches the checksum', async () => {
        await expect(downloadVerified(missingUrl, bodySha256, 'asset')).rejects.toThrow('HTTP 404');
    });
});

describe('downloadGithubReleaseAsset', () => {
    it('verifies the asset against its digest', async () => {
        expect(await downloadGithubReleaseAsset(release(`sha256:${bodySha256}`), 'asset.zip')).toEqual(body);
        await expect(downloadGithubReleaseAsset(release(`sha256:${otherSha256}`), 'asset.zip')).rejects.toThrow('SHA-256 mismatch');
    });

    it.each([
        null,
        bodySha256,
        `sha512:${bodySha256}`,
        `sha256:${bodySha256.slice(1)}`,
    ])(
        'rejects the digest %p',
        async (digest) => {
            await expect(downloadGithubReleaseAsset(release(digest), 'asset.zip')).rejects.toThrow('no asset asset.zip with a SHA-256 digest');
        },
    );

    it('rejects a missing asset', async () => {
        await expect(downloadGithubReleaseAsset(release(`sha256:${bodySha256}`, 'other.zip'), 'asset.zip')).rejects.toThrow('no asset asset.zip');
    });
});
