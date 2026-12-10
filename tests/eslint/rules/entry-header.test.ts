import {
    describe,
    expect,
    it,
} from 'bun:test';

import { lint } from '../lint';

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
