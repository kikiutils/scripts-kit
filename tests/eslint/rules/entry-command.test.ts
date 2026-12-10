import {
    describe,
    expect,
    it,
} from 'bun:test';

import { lint } from '../lint';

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
