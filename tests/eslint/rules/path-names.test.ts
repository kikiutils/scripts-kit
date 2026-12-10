import {
    describe,
    expect,
    it,
} from 'bun:test';

import { lint } from '../lint';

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
