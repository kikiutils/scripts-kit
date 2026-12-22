import {
    afterEach,
    beforeEach,
    describe,
    expect,
    it,
} from 'bun:test';

import { Path } from '@kikiutils/shared/classes/path';
import { execa } from 'execa';

import { replaceDirectoryFromArchive } from '../../kit/src/files';

describe('replaceDirectoryFromArchive', () => {
    let root: Path;
    let target: Path;

    beforeEach(async () => {
        root = await Path.mkdtemp('/tmp/scripts-kit-files-');
        target = root.join('app');
        const source = root.join('source');
        await source.join('sub').makeDirectory(0o755);
        await source.join('sub', 'file').writeFile('new');
    });

    afterEach(async () => await root.remove());

    async function pack(...entries: string[]) {
        const archive = root.join('archive.tar');
        await execa`tar --create --file ${archive.value} --directory ${root.join('source').value} ${entries}`;
        return await archive.readFile();
    }

    async function getMode(path: Path) {
        return (await path.stat()).mode & 0o7777;
    }

    it('should make a new directory readable by others when the archive has no entry for its root', async () => {
        await replaceDirectoryFromArchive(target, await pack('sub'), 'app.tar');
        expect(await getMode(target)).toBe(0o755);
        expect(await target.join('sub', 'file').readFile('utf8')).toBe('new');
    });

    it.each([
        0o750,
        0o2775,
    ])(
        'should keep mode %o of the directory it replaces',
        async (mode) => {
            await target.mkdir();
            await target.chmod(mode);
            await target.join('dropped').writeFile('old');
            await replaceDirectoryFromArchive(target, await pack('sub'), 'app.tar');
            expect(await getMode(target)).toBe(mode);
            expect(await target.readdir()).toEqual(['sub']);
        },
    );

    it('should replace a file with a directory readable by others', async () => {
        await target.writeFile('old');
        await replaceDirectoryFromArchive(target, await pack('sub'), 'app.tar');
        expect(await getMode(target)).toBe(0o755);
    });

    it('should install the directory that prepare returns with its own mode', async () => {
        await root.join('source', 'sub').chmod(0o711);
        await replaceDirectoryFromArchive(target, await pack('sub'), 'app.tar', async (dir) => dir.join('sub'));
        expect(await getMode(target)).toBe(0o711);
        expect(await target.readdir()).toEqual(['file']);
    });

    it('should leave the installed directory and no staging directory when prepare returns a missing one', async () => {
        await target.mkdir();
        await target.join('kept').writeFile('old');
        const archive = await pack('sub');
        const names = await root.readdir();
        await expect(replaceDirectoryFromArchive(target, archive, 'app.tar', async (dir) => dir.join('missing'))).rejects.toThrow('app.tar has no missing directory');
        expect(await target.readdir()).toEqual(['kept']);
        expect(await root.readdir()).toEqual(names);
    });
});
