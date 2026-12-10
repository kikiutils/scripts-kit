// Usage: kit/run.sh scripts/publish.ts

import { Command } from '@commander-js/extra-typings';
import { logger } from '@kikiutils/scripts-kit/logger';
import { Path } from '@kikiutils/shared/classes/path';
import { execa } from 'execa';

const distRef = 'refs/heads/dist';
// eslint-disable-next-line scripts-kit/restricted-syntax -- Here kit sits at kit/, not scripts/kit, so kitPaths.scriptsDir is this repository's root and kitPaths.projectDir its parent.
const execaRepo = execa({ cwd: new Path(import.meta.dir, '..').value });

new Command()
    .description('Points the local dist branch at kit/ split from main, only fast-forwarding past local and remote dist, then pushes main and dist to origin together.')
    .parse();

// Moving a checked-out branch would leave that worktree's index and files behind it.
const { stdout: worktrees } = await execaRepo`git worktree list --porcelain`;
if (worktrees.split('\n').includes(`branch ${distRef}`)) throw new Error('dist is checked out in a worktree; switch that worktree to another branch first.');

const { stdout: commit } = await execaRepo`git subtree split --quiet --prefix=kit refs/heads/main`;
const { stdout: refs } = await execaRepo`git for-each-ref ${'--format=%(objectname) %(refname)'} ${distRef} refs/remotes/*/dist`;
let current = '';
for (const line of refs.split('\n').filter(Boolean)) {
    const [oid = '', ref = ''] = line.split(' ');
    if (ref === distRef) current = oid;
    const { exitCode } = await execaRepo({ reject: false })`git merge-base --is-ancestor ${oid} ${commit}`;
    if (exitCode === 1) throw new Error(`${ref} is not an ancestor of the new split ${commit}; dist would move backwards.`);
    if (exitCode !== 0) throw new Error(`Failed to compare ${ref} with ${commit}.`);
}

if (current === commit) {
    logger.info(`dist is already at ${commit}.`);
} else {
    // The expected old value rejects a concurrent update; an empty one requires dist to be absent.
    await execaRepo`git update-ref -m update-dist ${distRef} ${commit} ${current}`;
    logger.success(`dist -> ${commit}`);
}

// Atomic, so a rejected main does not leave dist published without its source.
await execaRepo({ stdio: 'inherit' })`git push --atomic origin main dist`;
logger.success('Pushed main and dist to origin.');
