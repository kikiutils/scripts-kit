import {
    describe,
    expect,
    it,
} from 'bun:test';

import {
    lint,
    rootDir,
} from '../lint';

const pathsDir = `${rootDir}/scripts/constants/paths`;

describe('constants-paths', () => {
    it.each([
        [
            'an exported group object',
            'export const nginx = { binPath: new Path(\'/usr/sbin/nginx\') };',
            `${pathsDir}/index.ts`,
            'export * as <group>',
        ],
        [
            'a module-level object as const in a group file',
            'const dirs = { etcDir: new Path(\'/etc/nginx\') } as const;\nexport const { etcDir } = dirs;',
            `${pathsDir}/nginx.ts`,
            'export * as <group>',
        ],
        [
            'an object both as const and satisfies',
            'export const dirs = { rootDir } as const satisfies Record<string, Path>;',
            `${pathsDir}/index.ts`,
            'export * as <group>',
        ],
        [
            'a paths.ts file',
            'export const binPath = new Path(\'/usr/sbin/nginx\');',
            `${rootDir}/scripts/constants/paths.ts`,
            'constants/paths/ directory',
        ],
    ])(
        'should report %s',
        (_, code, filename, message) => {
            expect(lint(code, 'constants-paths', { filename }).map((actual) => actual.includes(message))).toEqual([true]);
        },
    );

    it.each([
        [
            'flat paths and re-exported groups',
            'export * as nginx from \'./nginx\';\nexport const acmeBinPath = new Path(\'/root/.acme.sh/acme.sh\');\nfunction f() {\n    const dirs = { a: 1 };\n    return dirs;\n}',
            `${pathsDir}/index.ts`,
        ],
        [
            'objects in other constants',
            'export const limits = { retries: 3 };',
            `${rootDir}/scripts/constants/limits.ts`,
        ],
    ])(
        'should allow %s',
        (_, code, filename) => {
            expect(lint(code, 'constants-paths', { filename })).toEqual([]);
        },
    );
});
