import {
    describe,
    expect,
    it,
} from 'bun:test';

import { lint } from '../lint';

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
