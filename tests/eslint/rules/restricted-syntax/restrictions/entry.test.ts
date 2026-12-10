import {
    describe,
    expect,
    it,
} from 'bun:test';

import { lint } from '../../../lint';

describe('restricted-syntax', () => {
    it.each([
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
            'commander',
            'import { Command } from \'commander\';',
            'extra-typings',
        ],
    ])(
        'should report %s',
        (_, code, message) => {
            expect(lint(code, 'restricted-syntax').map((actual) => actual.includes(message))).toEqual([true]);
        },
    );

    it.each([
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
