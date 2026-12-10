// Usage: kit/run.sh scripts/update-bun.ts

import { Command } from '@commander-js/extra-typings';
import {
    downloadGithubReleaseAsset,
    fetchLatestGithubRelease,
} from '@kikiutils/scripts-kit/download';
import { logger } from '@kikiutils/scripts-kit/logger';
import { Path } from '@kikiutils/shared/classes/path';

// eslint-disable-next-line scripts-kit/restricted-syntax -- Here kit sits at kit/, not scripts/kit, so kitPaths.scriptsDir is this repository's root and kitPaths.projectDir its parent.
const bunDir = new Path(import.meta.dir, '..', 'kit', 'bun');
const checksumsPath = bunDir.join('SHASUMS256.txt');
const versionPath = bunDir.join('version');

new Command()
    .description('Pins kit/run.sh to the latest Bun release: writes its version and upstream SHA-256 list to kit/bun/.')
    .parse();

const release = await fetchLatestGithubRelease('oven-sh/bun', /^bun-v\d+\.\d+\.\d+$/);
const version = release.tag_name.slice('bun-v'.length);
const current = (await versionPath.readFile('utf8')).trim();
if (version === current) {
    logger.info(`Bun is already pinned to ${version}.`);
} else {
    // GitHub's asset digest verifies the list; run.sh then verifies each download against it.
    const checksums = await downloadGithubReleaseAsset(release, 'SHASUMS256.txt');
    await checksumsPath.replaceFile(checksums);
    await versionPath.replaceFile(`${version}\n`);
    logger.success(`Bun pinned: ${current} -> ${version}.`);
}
