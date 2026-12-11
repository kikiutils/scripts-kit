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
            'mkdtempDisposable, only in node:fs/promises',
            'import { mkdtempDisposable } from \'node:fs/promises\';',
            'Use Path',
        ],
        [
            'symlink from node:fs',
            'import { symlink } from \'node:fs\';',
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
            'rm with force and recursive',
            'await dir.rm({ recursive: true, force: true });',
            'Path#remove',
        ],
        [
            'Path.mkdtemp',
            'const tempDir = await Path.mkdtemp(new Path(tmpdir(), \'app-\'));',
            'mkdtempDisposable',
        ],
        [
            'confirm from @inquirer/prompts',
            'import { confirm, input } from \'@inquirer/prompts\';',
            'assertConfirmed',
        ],
        [
            'password from @inquirer/prompts',
            'import { password as askPassword } from \'@inquirer/prompts\';',
            'resolveValue',
        ],
        [
            'readFile behind exists',
            'const installed = await versionPath.exists() ? (await versionPath.readFile(\'utf8\')).split(\'\\n\')[0] : undefined;',
            'readFileIfExists',
        ],
        [
            'readFile as the branch behind exists',
            'return await path.exists() ? path.readFile(\'utf8\') : undefined;',
            'readFileIfExists',
        ],
        [
            'a throw without a terminal',
            'if (!process.stdin.isTTY) throw new Error(\'A terminal is required to confirm.\');',
            'assertInteractive',
        ],
        [
            'a throw without a terminal or --yes',
            'if (!options.yes && !process.stdin.isTTY) {\n    throw new Error(\'No terminal to ask on; pass --yes.\');\n}',
            'assertInteractive',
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
            'Bun.sleep in a while loop',
            'while (!await ready()) await Bun.sleep(500);',
            'waitUntil',
        ],
        [
            'setTimeout from node:timers/promises in a for loop',
            'for (let attempt = 0; !await ready(); attempt++) await setTimeout(100);',
            'waitUntil',
        ],
        [
            'a sleep alias in a do...while loop',
            'do {\n    await sleep(100);\n} while (!await ready());',
            'waitUntil',
        ],
        [
            'a promise resolved by setTimeout in a for loop',
            'for (;;) {\n    if (await ready()) break;\n    await new Promise((resolve) => setTimeout(resolve, 100));\n}',
            'waitUntil',
        ],
        [
            'a promise around setTimeout in a while loop',
            'while (!await ready()) {\n    await new Promise((resolve) => {\n        setTimeout(resolve, 100);\n    });\n}',
            'waitUntil',
        ],
        [
            'connect from node:net',
            'import { connect } from \'node:net\';',
            'canConnect',
        ],
        [
            'createConnection from net',
            'import { createConnection } from \'net\';',
            'canConnect',
        ],
        [
            'Socket from node:net',
            'import { Socket } from \'node:net\';',
            'canConnect',
        ],
        [
            'the parent of import.meta.dir',
            'const rootDir = new Path(import.meta.dir, \'..\');',
            'kitPaths.projectDir',
        ],
        [
            'a joined parent segment',
            'const rootDir = new Path(import.meta.dir, \'templates\', \'../..\');',
            'kitPaths.projectDir',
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
            'rm that throws on a missing path or takes other options',
            'await dir.rm({ recursive: true });\nawait path.rm({ force: true });\nawait dir.rm({ recursive: true, force: false });\nawait dir.rm({ force: true, maxRetries: 3, recursive: true });',
        ],
        [
            'Path.mkdtempDisposable',
            'await using tempDir = await Path.mkdtempDisposable(new Path(tmpdir(), \'app-\'));',
        ],
        [
            'prompts the kit has nothing in place of',
            'import { input, select } from \'@inquirer/prompts\';',
        ],
        [
            'readFileIfExists, a read when the path is missing, and a check not awaited',
            'const previous = await path.readFileIfExists(\'utf8\');\nconst text = await path.exists() ? \'\' : await fallbackPath.readFile(\'utf8\');\nconst cached = !cache.exists() ? await cache.readFile() : fallback;',
        ],
        [
            'other ways out without a terminal',
            'if (!process.stdin.isTTY) return;\nif (!process.stdin.isTTY) {\n    logger.warn(\'Skipped.\');\n    return;\n}\nif (!options.yes || !process.stdin.isTTY) throw new Error(\'x\');',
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
        [
            'sleeps spacing out work on each item, and outside loops',
            'for (const host of hosts) {\n    await ping(host);\n    await Bun.sleep(100);\n}\nawait Bun.sleep(100);\nwhile (!await ready()) await check();',
        ],
        [
            'sleeps in a loop that are not its own statements',
            'while (running) {\n    for (const host of hosts) await Bun.sleep(100);\n    if (failed) await sleep(1000);\n    queue.push(async () => await Bun.sleep(100));\n}\nfor (await Bun.sleep(100); !done;) step();',
        ],
        [
            'timers that do more than resolve, and a for over array indices',
            'while (queue.length) await new Promise((resolve, reject) => setTimeout(() => send(queue.shift()).then(resolve, reject), 100));\nfor (let i = 0; i < batches.length; i++) {\n    await upload(batches[i]);\n    await Bun.sleep(100);\n}',
        ],
        [
            'paths beside this file and parents of other bases',
            'const sslTemplatePath = new Path(import.meta.dir, \'ssl.conf\');\nconst dataDir = new Path(\'/var/lib/app\', \'..\', \'cache\');\nconst dotsPath = new Path(import.meta.dir, \'..config\');',
        ],
        [
            'other members of node:net',
            'import { isIP } from \'node:net\';',
        ],
        [
            'a promise that uses setTimeout as a timeout',
            'while (!done) await new Promise((resolve, reject) => {\n    socket.once(\'data\', resolve);\n    setTimeout(reject, 1000);\n});',
        ],
    ])(
        'should allow %s',
        (_, code) => {
            expect(lint(code, 'restricted-syntax')).toEqual([]);
        },
    );
});
