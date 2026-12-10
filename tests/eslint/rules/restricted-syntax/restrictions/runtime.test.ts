import {
    describe,
    expect,
    it,
} from 'bun:test';

import { lint } from '../../../lint';

describe('restricted-syntax', () => {
    it.each([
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
            'axios with its default status handling',
            'await axios.get(url);',
        ],
        [
            'userInfo().homedir',
            'userInfo().homedir;',
        ],
    ])(
        'should allow %s',
        (_, code) => {
            expect(lint(code, 'restricted-syntax')).toEqual([]);
        },
    );
});
