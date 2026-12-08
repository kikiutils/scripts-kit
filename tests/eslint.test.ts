import {
    describe,
    expect,
    it,
} from 'bun:test';

import { Linter } from 'eslint';

import { plugin } from '../kit/eslint/plugin.mjs';

const linter = new Linter();

function lint(code: string, rule: string) {
    return linter.verify(
        code,
        [
            {
                languageOptions: { ecmaVersion: 'latest' },
                plugins: { 'scripts-kit': plugin },
                rules: { [`scripts-kit/${rule}`]: 'error' },
            },
        ],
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
            'a misnamed execa instance',
            'const git = execa({ cwd });',
            'execa or run prefix',
        ],
        [
            'a misnamed instance bound from run',
            'const git = runQuiet({ cwd });',
            'execa or run prefix',
        ],
        [
            'execa with an argument array',
            'execa(\'ls\', [\'-l\']);',
            'as a template',
        ],
        [
            'a bound execa with an argument array',
            'execa({ cwd })(\'ls\', [\'-l\']);',
            'as a template',
        ],
        [
            'apt-get update without --error-on=any',
            'await run`apt-get update`;',
            '--error-on=any',
        ],
        [
            'quotes in an execa template',
            'await execa`ls "a b"`;',
            'do not interpret quotes',
        ],
        [
            'the shell option',
            'execa({ shell: true })`ls`;',
            'shell',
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
            'await path.writeFile(data, { mode: 0o600 });',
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
            'fetch',
            'await fetch(url);',
            'fetch does not reject',
        ],
        [
            'axios without validateStatus',
            'await axios.get(url);',
            'Set validateStatus',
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
        [
            'a misnamed Path',
            'const config = new Path(\'/etc/a\');',
            '...Dir',
        ],
    ])(
        'should report %s',
        (_, code, message) => {
            expect(lint(code, 'restricted-syntax').map((actual) => actual.includes(message))).toEqual([true]);
        },
    );

    it.each([
        [
            'an execa template',
            'await execa`ls -l`;',
        ],
        [
            'execa instance names and awaited results',
            'const execaRepo = execa({ cwd });\nconst runQuiet = run({ stdio: \'ignore\' });\nconst result = await execa({ reject: false })`ls -l`;\nconst info = runtimeInfo({ cwd });\nconst { name } = execa({ cwd });\nrunner(\'a\', [\'b\']);',
        ],
        [
            'apt-get update with --error-on=any',
            'await run`apt-get update --error-on=any`;',
        ],
        [
            'axios with validateStatus',
            'await axios.get(url, { validateStatus: null });',
        ],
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
            'userInfo().homedir',
            'userInfo().homedir;',
        ],
        [
            'Path names',
            'const configPath = new Path(\'/etc/a\');\nconst dataDir = new Path(\'/data\');',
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

describe('entry-check-order', () => {
    it('should report an argument check after assertRoot', () => {
        expect(lint('const options = program.opts();\nconst [name] = program.processedArgs;\nassertRoot();\nif (options.yes && !name) throw new Error(\'a\');', 'entry-check-order')).toHaveLength(1);
    });

    it.each([
        [
            'a check before assertRoot',
            'const options = program.opts();\nif (options.yes) throw new Error(\'a\');\nassertRoot();',
        ],
        [
            'a check that awaits',
            'const options = program.opts();\nassertRoot();\nif (options.a && !await dir.exists()) throw new Error(\'a\');',
        ],
        [
            'a check that calls a function',
            'const options = program.opts();\nassertRoot();\nif (!isValid(options.a)) throw new Error(\'a\');',
        ],
        [
            'a check on a value set after assertRoot',
            'const options = program.opts();\nassertRoot();\nconst sudo = ask();\nif (sudo && options.a) throw new Error(\'a\');',
        ],
        [
            'a check with an else branch',
            'const options = program.opts();\nassertRoot();\nif (options.a) throw new Error(\'a\');\nelse run();',
        ],
        [
            'a message read after assertRoot',
            'const bad = true;\nassertRoot();\nconst message = \'a\';\nif (bad) throw new Error(message);',
        ],
        [
            'a variable written after assertRoot',
            'let valid = false;\nassertRoot();\nvalid = true;\nif (!valid) throw new Error(\'a\');',
        ],
        [
            'a parameter of the same name',
            'function format(name) {}\nassertRoot();\nconst name = \'a\';\nif (!name) throw new Error(\'a\');',
        ],
        [
            'an update in the check',
            'const options = program.opts();\nassertRoot();\nif (++options.retries > 3) throw new Error(\'a\');',
        ],
        [
            'a file without assertRoot',
            'const options = program.opts();\nif (options.a) throw new Error(\'a\');',
        ],
    ])(
        'should allow %s',
        (_, code) => {
            expect(lint(code, 'entry-check-order')).toEqual([]);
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
            'parse in an async function taking the handler',
            'async function main(handler) {\n    new Command().description(\'a\').action(handler).parse();\n}',
        ],
        [
            'a computed method call with an async function',
            'new Command().description(\'a\').parse();\nhandlers[action](async () => {});',
        ],
        [
            'parse with a synchronous action',
            'function check() {}\nnew Command().description(\'a\').action(check).parse();',
        ],
    ])(
        'should allow %s',
        (_, code) => {
            expect(lint(code, 'entry-command')).toEqual([]);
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
            'without a description',
            'new Command().parse();',
            '.description()',
        ],
    ])(
        'should report %s',
        (_, code, message) => {
            expect(lint(code, 'entry-command').map((actual) => actual.includes(message))).toEqual([true]);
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
