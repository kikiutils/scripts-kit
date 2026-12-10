import * as parser from '@typescript-eslint/parser';
import { Linter } from 'eslint';

import { plugin } from '../../kit/eslint/plugin.mjs';

export const fixturesDir = `${import.meta.dir}/fixtures`;
export const rootDir = `${import.meta.dir}/../..`;
// Declarations the type-aware rules resolve; the fixture file only gives the code a place in the project.
const prelude = [
    'import { Command } from \'@commander-js/extra-typings\';',
    'import { Path } from \'@kikiutils/shared/classes/path\';',
    'import { $, execa, execaSync } from \'execa\';',
    '',
].join('\n');

interface LintOptions {
    /** The directory ESLint was started from. */
    cwd?: string;
    options?: unknown[];
    typed?: boolean;
}

export function lint(
    code: string,
    rule: string,
    {
        cwd,
        options = [],
        typed,
    }: LintOptions = {},
) {
    return new Linter({ cwd }).verify(
        typed ? `${prelude}${code}` : code,
        [
            {
                files: ['**/*.ts'],
                languageOptions: {
                    parser,
                    parserOptions: {
                        // Under CI the parser would otherwise build each program once, and every case here reuses the fixture file.
                        disallowAutomaticSingleRunInference: true,
                        project: './tsconfig.json',
                        tsconfigRootDir: fixturesDir,
                    },
                },
                plugins: { 'scripts-kit': plugin },
                rules: {
                    [`scripts-kit/${rule}`]: [
                        'error',
                        ...options,
                    ],
                },
            },
        ],
        `${fixturesDir}/file.ts`,
    ).map(({ message }) => message);
}
