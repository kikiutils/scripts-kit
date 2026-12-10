import {
    describe,
    expect,
    it,
} from 'bun:test';

import { lint } from '../lint';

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
