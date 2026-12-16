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
        [
            'a read behind isFile in a ternary',
            'async function read(path: Path) {\n    return await path.isFile() ? path.readFile(\'utf8\') : undefined;\n}',
        ],
        [
            'a read inside an if on exists',
            'async function read(path: Path) {\n    if (await path.exists()) {\n        console.log(await path.readFile(\'utf8\'));\n    }\n}',
        ],
        [
            'a read after an early return on a missing file',
            'async function read(path: Path) {\n    if (!await path.isFile()) {\n        console.log(\'missing\');\n        return;\n    }\n\n    return path.readFile(\'utf8\');\n}',
        ],
        [
            'a read after continue on a missing file',
            'async function read(paths: Path[]) {\n    for (const path of paths) {\n        if (!await path.exists()) continue;\n        console.log(await path.readFile(\'utf8\'));\n    }\n}',
        ],
        [
            'a read after an early return with an else',
            'async function read(path: Path) {\n    if (!await path.exists()) return;\n    else console.log(path.value);\n    return path.readFile(\'utf8\');\n}',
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

    it('should allow reads after a throw on a missing file, before the check, or in the branch for a missing file', () => {
        expect(lint('async function read(path: Path) {\n    console.log(await path.readFile(\'utf8\'));\n    if (!await path.isFile()) throw new Error(\'missing\');\n    return path.readFile(\'utf8\');\n}\nasync function checked(path: Path) {\n    if (!await path.exists()) throw new Error(\'missing\');\n    else return path.readFile(\'utf8\');\n}\nasync function shadowed(path: Path, paths: Path[]) {\n    if (!await path.exists()) return;\n    return Promise.all(paths.map((path) => path.readFile(\'utf8\')));\n}\nasync function shadowedMember(files: Record<string, Path>, batches: Record<string, Path>[]) {\n    if (!await files.config!.exists()) return;\n    return Promise.all(batches.map((files) => files.config!.readFile(\'utf8\')));\n}\nasync function fallback(path: Path) {\n    if (!await path.exists()) console.log(\'missing\');\n    if (await path.exists()) return;\n    return path.readFile(\'utf8\');\n}', 'read-file-if-exists', { typed: true })).toEqual([]);
    });
});
