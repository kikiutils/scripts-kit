import {
    describe,
    expect,
    it,
} from 'bun:test';

import { lint } from '../lint';

describe('kit-paths-import', () => {
    const imported = 'import * as kitPaths from \'@kikiutils/scripts-kit/constants/paths\';\n';

    it.each([
        [
            'a named import',
            'import { scriptsDir } from \'@kikiutils/scripts-kit/constants/paths\';',
        ],
        [
            'a named import by a relative path',
            'import { scriptsDir } from \'../../../kit/src/constants/paths\';',
        ],
        [
            'a namespace under another name',
            'import * as paths from \'@kikiutils/scripts-kit/constants/paths\';',
        ],
        [
            'an import for side effects',
            'import \'@kikiutils/scripts-kit/constants/paths\';',
        ],
        [
            'destructuring',
            `${imported}const { scriptsDir } = kitPaths;`,
        ],
        [
            'an alias',
            `${imported}const paths = kitPaths;`,
        ],
        [
            'a computed member',
            `${imported}kitPaths['scriptsDir'];`,
        ],
        [
            'a re-exported namespace',
            `${imported}export { kitPaths };`,
        ],
        [
            'export *',
            'export * from \'@kikiutils/scripts-kit/constants/paths\';',
        ],
        [
            'export * as',
            'export * as kitPaths from \'@kikiutils/scripts-kit/constants/paths\';',
        ],
        [
            'a named re-export',
            'export { scriptsDir } from \'@kikiutils/scripts-kit/constants/paths\';',
        ],
        [
            'a dynamic import',
            'await import(\'@kikiutils/scripts-kit/constants/paths\');',
        ],
    ])(
        'should report %s',
        (_, code) => {
            expect(lint(code, 'kit-paths-import', { typed: true }).map((message) => message.includes('kitPaths'))).toEqual([true]);
        },
    );

    it.each([
        [
            'members and type queries of kitPaths',
            `${imported}kitPaths.scriptsDir.join('a');\ntype ProjectDir = typeof kitPaths.projectDir;\ntype PathName = keyof typeof kitPaths;`,
        ],
        [
            'kitPaths by a relative path',
            'import * as kitPaths from \'../../../kit/src/constants/paths\';\nkitPaths.projectDir;',
        ],
        [
            'other modules',
            'import { cryptoSha256 } from \'@kikiutils/shared/crypto-hash\';\nexport * from \'@kikiutils/shared/crypto-hash\';\nawait import(\'@kikiutils/shared/crypto-hash\');\nawait import(name);',
        ],
    ])(
        'should allow %s',
        (_, code) => {
            expect(lint(code, 'kit-paths-import', { typed: true })).toEqual([]);
        },
    );
});
