import {
    describe,
    expect,
    it,
} from 'bun:test';

import {
    fixturesDir,
    lint,
    rootDir,
} from '../lint';

describe('no-entry-imports', () => {
    const options = [
        {
            files: [
                'kit/src/**/*.ts',
                'scripts/**/*.ts',
                'tests/eslint/fixtures/**/*.ts',
            ],
            modules: ['kit/src/**/*.ts'],
        },
    ];

    it.each([
        [
            'the config directory',
            rootDir,
        ],
        [
            'below the config directory',
            fixturesDir,
        ],
    ])(
        'should report imports of entry files when ESLint runs from %s',
        (_, cwd) => {
            expect(lint(
                'import \'../../../scripts/publish.ts\';\nexport * from \'../../../scripts/publish\';\nexport { a } from \'./entry/index.ts\';\nawait import(\'./entry\');',
                'no-entry-imports',
                {
                    cwd,
                    options,
                },
            )).toHaveLength(4);
        },
    );

    it('should allow modules, packages and paths that do not resolve', () => {
        expect(lint(
            'import { logger } from \'../../../kit/src/logger\';\nimport \'entry\';\nimport \'./missing\';',
            'no-entry-imports',
            {
                cwd: rootDir,
                options,
            },
        )).toEqual([]);
    });
});
