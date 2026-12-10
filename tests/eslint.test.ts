import {
    describe,
    expect,
    it,
} from 'bun:test';

import * as parser from '@typescript-eslint/parser';
import { Linter } from 'eslint';

import { plugin } from '../kit/eslint/plugin.mjs';

const fixturesDir = `${import.meta.dir}/fixtures`;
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

function lint(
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

describe('restricted-syntax', () => {
    it.each([
        [
            'bun $',
            'import { $ } from \'bun\';',
            'Use execa',
        ],
        [
            'child_process',
            'import { spawn } from \'node:child_process\';',
            'Use execa',
        ],
        [
            'Bun.spawn',
            'Bun.spawn([\'ls\']);',
            'Use execa',
        ],
        [
            'apt-get update',
            'await run`apt-get update`;',
            'updateAptIndex',
        ],
        [
            'parseArgs',
            'import { parseArgs } from \'node:util\';',
            'Command from',
        ],
        [
            'process.argv',
            'process.argv;',
            'Command from',
        ],
        [
            'destructured opts()',
            'const { yes } = new Command().option(\'--yes\').parse().opts();',
            'opts()',
        ],
        [
            'opts() under another name',
            'const opts = program.opts();',
            'opts()',
        ],
        [
            'an IIFE',
            '(async () => {})();',
            'top level',
        ],
        [
            'import.meta.main',
            'if (import.meta.main) {}',
            'import.meta.main',
        ],
        [
            'a function after a statement',
            'a();\nfunction f() {}',
            'function',
        ],
        [
            'process.exit',
            'process.exit(1);',
            'Throw an Error',
        ],
        [
            'process.exitCode',
            'process.exitCode = 1;',
            'Throw an Error',
        ],
        [
            'a recursive mkdir',
            'await dir.mkdir({ recursive: true });',
            'umask',
        ],
        [
            'writeFile with a mode',
            'await path.writeFile(data, { flag: \'w\', mode: 0o600 });',
            'umask',
        ],
        [
            'mkdirSync from node:fs with a mode',
            'mkdirSync(dir, { mode: 0o755 });',
            'umask',
        ],
        [
            'fs.writeFileSync with a mode',
            'fs.writeFileSync(path, data, { mode: 0o600 });',
            'umask',
        ],
        [
            'mkdtemp from node:fs/promises',
            'import { mkdtemp } from \'node:fs/promises\';',
            'Use Path',
        ],
        [
            'join from node:path',
            'import { join } from \'path\';',
            'Use Path',
        ],
        [
            'a namespace import of node:fs',
            'import * as fs from \'node:fs\';',
            'by name',
        ],
        [
            'the default export of fs/promises by name',
            'import { default as fsp } from \'fs/promises\';',
            'by name',
        ],
        [
            'mkdir with a numeric mode',
            'await dir.mkdir(0o755);',
            'umask',
        ],
        [
            'apt-get update with options',
            'await run`apt-get -o Acquire::Retries=3 update --error-on=any`;',
            'updateAptIndex',
        ],
        [
            'apt-get install',
            'await run`apt-get install -y --no-install-recommends fail2ban`;',
            'installPackages',
        ],
        [
            'apt-get purge',
            'await run`apt-get purge -y sysstat`;',
            'purgePackages',
        ],
        [
            'a simulated purge',
            'await run`apt-get -s purge --autoremove sysstat`;',
            'simulatePurge',
        ],
        [
            'apt-get install after interpolated options',
            `await run\`apt-get \${options} install -y fail2ban\`;`,
            'installPackages',
        ],
        [
            'commander',
            'import { Command } from \'commander\';',
            'extra-typings',
        ],
        [
            'mkdir with both recursive and a mode',
            'await dir.mkdir({ recursive: true, mode: 0o700 });',
            'umask',
        ],
        [
            'fetch',
            'await fetch(url);',
            'fetch does not',
        ],
        [
            'createHash',
            'import { createHash } from \'node:crypto\';',
            'crypto-hash',
        ],
        [
            'process.cwd',
            'process.cwd();',
            'import.meta.dir',
        ],
        [
            'os.homedir',
            'import { homedir } from \'node:os\';',
            'home directory',
        ],
        [
            'HOME',
            'process.env.HOME;',
            'home directory',
        ],
        [
            'backticks in an error',
            'throw new Error(\'Run `apt-get update` first.\');',
            'backticks',
        ],
        [
            'backticks in a template logged',
            'logger.warn(`Run \\`passwd\\` first.`);',
            'backticks',
        ],
        [
            'backticks in an option description',
            'program.option(\'--yes\', \'skip `confirm`\');',
            'backticks',
        ],
        [
            'console',
            'console.log(1);',
            'logger',
        ],
    ])(
        'should report %s',
        (_, code, message) => {
            expect(lint(code, 'restricted-syntax').map((actual) => actual.includes(message))).toEqual([true]);
        },
    );

    it.each([
        [
            'mkdir and writeFile without a mode',
            'await dir.mkdir();\nawait path.writeFile(data, { encoding: \'utf8\' });\nawait logPath.appendFile(line, { mode: 0o600 });',
        ],
        [
            'templates without backticks in their text',
            `throw new Error(\`Run passwd \${name}; \${await execa\`id\`}.\`);\nconst help = '\`a\`';\nprogram.option('--strip <text>', 'strip delimiters', (value) => value.replaceAll('\`', ''));`,
        ],
        [
            'members Path lacks',
            'import { constants, existsSync } from \'node:fs\';\nimport { resolve, sep } from \'node:path\';\nimport { readFile } from \'./fs\';',
        ],
        [
            'writes that must not replace and a plain mkdir',
            'await lockPath.writeFile(data, { flag: \'wx\', mode: 0o600 });\nawait lockDir.mkdir({ recursive: false });',
        ],
        [
            'watch from node:fs',
            'import { watch } from \'node:fs\';',
        ],
        [
            'other apt-get commands',
            'await run`apt-get upgrade -y`;\nawait run`apt-get remove -y sysstat`;\nawait run`chroot /mnt apt-get update`;\nawait run`git -C /etc/apt submodule update --init`;',
        ],
        [
            'axios with its default status handling',
            'await axios.get(url);',
        ],
        [
            'userInfo().homedir',
            'userInfo().homedir;',
        ],
        [
            'opts() stored as options',
            'const options = new Command().option(\'--yes\').parse().opts();\noptions.yes;',
        ],
        [
            'functions before statements',
            'function f() {}\nf();',
        ],
    ])(
        'should allow %s',
        (_, code) => {
            expect(lint(code, 'restricted-syntax')).toEqual([]);
        },
    );
});

describe('entry-command', () => {
    it.each([
        [
            'a described and parsed command',
            'new Command().description(\'a\').parse();',
        ],
        [
            'parseAsync with an async action',
            'await new Command().description(\'a\').action(async () => {}).parseAsync();',
        ],
        [
            'a computed method call with an async function',
            'new Command().description(\'a\').parse();\nhandlers[action](async () => {});',
        ],
        [
            'Path#parse beside an awaited parseAsync',
            'const program = new Command().description(\'a\').action(async () => {});\nawait program.parseAsync();\nnew Path(\'/a\').parse();',
        ],
        [
            'parse with a synchronous action',
            'function check() {}\nnew Command().description(\'a\').action(check).parse();',
        ],
    ])(
        'should allow %s',
        (_, code) => {
            expect(lint(code, 'entry-command', { typed: true })).toEqual([]);
        },
    );

    it.each([
        [
            'without a command',
            'a();',
            'new Command()',
        ],
        [
            'without parse',
            'new Command().description(\'a\');',
            '.parse()',
        ],
        [
            'with only JSON.parse',
            'new Command().description(\'a\');\nJSON.parse(s);',
            '.parse()',
        ],
        [
            'parse with an async action',
            'new Command().description(\'a\').action(async () => {}).parse();',
            'parseAsync',
        ],
        [
            'parse with an async function passed by name',
            'async function check() {}\nnew Command().description(\'a\').action(check).parse();',
            'parseAsync',
        ],
        [
            'parse with an async arrow function passed by name',
            'const check = async () => {};\nnew Command().description(\'a\').action(check).parse();',
            'parseAsync',
        ],
        [
            'parse only on a Path',
            'const program = new Command().description(\'a\');\nnew Path(\'/a\').parse();',
            '.parse()',
        ],
        [
            'parse with a promise-returning arrow function',
            'async function install() {}\nnew Command().description(\'a\').action(() => install()).parse();',
            'parseAsync',
        ],
        [
            'parse given arguments',
            'new Command().description(\'a\').parse([], { from: \'user\' });',
            '.parse()',
        ],
        [
            'a voided parseAsync with an async action',
            'void new Command().description(\'a\').action(async () => {}).parseAsync();',
            'parseAsync',
        ],
        [
            'without a description',
            'new Command().parse();',
            '.description()',
        ],
    ])(
        'should report %s',
        (_, code, message) => {
            expect(lint(code, 'entry-command', { typed: true }).map((actual) => actual.includes(message))).toEqual([true]);
        },
    );
});

describe('entry-header', () => {
    it('should allow a Usage line', () => {
        expect(lint('// Usage: run.sh a.ts\n\na();', 'entry-header')).toEqual([]);
    });

    it.each([
        [
            'a shebang',
            '#!/usr/bin/env bun\n// Usage: a\na();',
            'Remove the shebang',
        ],
        [
            'a missing Usage line',
            '// Does things.\na();',
            'Start the file',
        ],
        [
            'comments after the Usage line',
            '// Usage: a\n// More.\na();',
            'Keep the header',
        ],
    ])(
        'should report %s',
        (_, code, message) => {
            expect(lint(code, 'entry-header').map((actual) => actual.includes(message))).toEqual([true]);
        },
    );
});

describe('module-definitions-only', () => {
    it('should allow declarations', () => {
        expect(lint('import a from \'a\';\nexport const b = 1;\nfunction c() {}', 'module-definitions-only')).toEqual([]);
    });

    it('should report statements', () => {
        expect(lint('a();\nif (b) {}', 'module-definitions-only').map((actual) => actual.startsWith('Modules only declare'))).toEqual([
            true,
            true,
        ]);
    });
});

describe('execa', () => {
    it.each([
        [
            'execa with an argument array',
            'await execa(\'ls\', [\'-l\']);',
            'as a template',
        ],
        [
            'a bound instance with an argument array',
            'const git = execa({ cwd: \'/\' });\nawait git(\'ls\', [\'-l\']);',
            'as a template',
        ],
        [
            'execaSync with an argument array',
            'execaSync(\'ls\', [\'-l\']);',
            'as a template',
        ],
        [
            'quotes in an execaSync template',
            'execaSync`ls "a b"`;',
            'do not interpret quotes',
        ],
        [
            'the shell option',
            'await execa({ shell: true })`ls`;',
            'through a shell',
        ],
        [
            'the shell option with a quoted key',
            'await execa({ \'shell\': true })`ls`;',
            'through a shell',
        ],
        [
            '$ with an argument array',
            'await $(\'ls\', [\'-l\']);',
            'as a template',
        ],
        [
            'sudo in a template',
            'await execa`sudo apt-get install -y curl`;',
            'assertRoot',
        ],
        [
            'su in a template of a bound instance',
            'const git = execa({ cwd: \'/\' });\nawait git`su -c id`;',
            'assertRoot',
        ],
        [
            'quotes in a template of a bound instance',
            'const git = execa({ cwd: \'/\' });\nawait git`ls "a b"`;',
            'do not interpret quotes',
        ],
    ])(
        'should report %s',
        (_, code, message) => {
            expect(lint(code, 'execa', { typed: true }).map((actual) => actual.includes(message))).toEqual([true]);
        },
    );

    it.each([
        [
            'templates and bound instances',
            'const git = execa({ cwd: \'/\' });\nawait git`ls -l`;\nawait execa({ reject: false })`ls`;',
        ],
        [
            'the shell option off and on other APIs',
            'await execa({ shell: false })`ls`;\nconst server = { listen: (options: object) => options };\nserver.listen({ shell: true });',
        ],
        [
            'sudo as an argument or outside execa',
            `await execa\`getent group sudo\`;\nawait execa\`echo \${process.pid} su\`;\nconst tag = (strings: TemplateStringsArray) => strings;\ntag\`sudo a\`;`,
        ],
        [
            'look-alikes that are not execa',
            'function runChecks(options: object) {\n    return [options];\n}\nconst results = runChecks({ offline: true });\nconst tag = (strings: TemplateStringsArray) => strings;\ntag`a "b"`;',
        ],
    ])(
        'should allow %s',
        (_, code) => {
            expect(lint(code, 'execa', { typed: true })).toEqual([]);
        },
    );
});

describe('path-names', () => {
    it.each([
        [
            'a misnamed Path',
            'const config = new Path(\'/etc/a\');',
        ],
        [
            'a misnamed joined Path',
            'const etcDir = new Path(\'/etc\');\nexport const config = etcDir.join(\'a\');',
        ],
    ])(
        'should report %s',
        (_, code) => {
            expect(lint(code, 'path-names', { typed: true })).toHaveLength(1);
        },
    );

    it('should allow Path names and other values', () => {
        expect(lint('const configPath = new Path(\'/etc/a\');\nconst dataDir = configPath.parent;\nconst config = \'a\';\nfunction f() {\n    const home = new Path(\'/home\');\n    return home;\n}', 'path-names', { typed: true })).toEqual([]);
    });
});

describe('no-entry-imports', () => {
    const options = [
        {
            files: [
                'kit/src/**/*.ts',
                'scripts/**/*.ts',
                'tests/fixtures/**/*.ts',
            ],
            modules: ['kit/src/**/*.ts'],
        },
    ];

    it.each([
        [
            'the config directory',
            `${import.meta.dir}/..`,
        ],
        [
            'below the config directory',
            fixturesDir,
        ],
    ])(
        'should report imports of entry files when ESLint runs from %s',
        (_, cwd) => {
            expect(lint(
                'import \'../../scripts/publish.ts\';\nexport * from \'../../scripts/publish\';\nexport { a } from \'./entry/index.ts\';\nawait import(\'./entry\');',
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
            'import { logger } from \'../../kit/src/logger\';\nimport \'entry\';\nimport \'./missing\';',
            'no-entry-imports',
            {
                cwd: `${import.meta.dir}/..`,
                options,
            },
        )).toEqual([]);
    });
});

describe('kit-paths-import', () => {
    const imported = 'import * as kitPaths from \'@kikiutils/scripts-kit/constants/paths\';\n';

    it.each([
        [
            'a named import',
            'import { scriptsDir } from \'@kikiutils/scripts-kit/constants/paths\';',
        ],
        [
            'a named import by a relative path',
            'import { scriptsDir } from \'../../kit/src/constants/paths\';',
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
            'import * as kitPaths from \'../../kit/src/constants/paths\';\nkitPaths.projectDir;',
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
