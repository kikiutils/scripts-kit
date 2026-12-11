import {
    describe,
    expect,
    it,
} from 'bun:test';

import { lint } from '../lint';

describe('read-file-if-exists', () => {
    it.each([
        [
            'a nested read behind exists',
            'const versionPath = new Path(\'/a\');\nconst installed = await versionPath.exists() ? (await versionPath.readFile(\'utf8\')).split(\'\\n\')[0] : undefined;',
        ],
        [
            'a read as the branch behind exists',
            'async function read(path: Path) {\n    return await path.exists() ? path.readFile(\'utf8\') : undefined;\n}',
        ],
    ])(
        'should report %s',
        (_, code) => {
            expect(lint(code, 'read-file-if-exists', { typed: true })).toHaveLength(1);
        },
    );

    it('should allow reads of another path or outside the checked branch, and exists of other types', () => {
        expect(lint('const path = new Path(\'/a\');\nconst fallbackPath = new Path(\'/b\');\nconst other = await path.exists() ? await fallbackPath.readFile(\'utf8\') : \'\';\nconst missing = await path.exists() ? \'\' : await path.readFile(\'utf8\');\ndeclare const store: { exists: () => Promise<boolean>; readFile: () => Promise<string> };\nconst stored = await store.exists() ? await store.readFile() : undefined;', 'read-file-if-exists', { typed: true })).toEqual([]);
    });
});
