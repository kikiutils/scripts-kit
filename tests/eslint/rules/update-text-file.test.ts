import {
    describe,
    expect,
    it,
} from 'bun:test';

import { lint } from '../lint';

describe('update-text-file', () => {
    it.each([
        [
            'a write of the text read',
            'const domainsPath = new Path(\'/a\');\nconst config = await domainsPath.readFile(\'utf8\');\nawait domainsPath.replaceFile(config.concat(\'example.com\\n\'));',
        ],
        [
            'a write of a const derived from the text',
            'async function disable(defaultsPath: Path) {\n    const defaults = await defaultsPath.readFile(\'utf8\');\n    const disabled = defaults.replace(/^enabled=1$/m, \'enabled=0\');\n    if (disabled !== defaults) await defaultsPath.replaceFile(disabled);\n}',
        ],
        [
            'a read inside the write',
            'const fstabPath = new Path(\'/etc/fstab\');\nawait fstabPath.replaceFile((await fstabPath.readFile(\'utf8\')).split(\'\\n\').filter(Boolean).join(\'\\n\'));',
        ],
    ])(
        'should report %s',
        (_, code) => {
            expect(lint(code, 'update-text-file', { typed: true })).toHaveLength(1);
        },
    );

    it.each([
        [
            'JSON read and written back',
            'const configPath = new Path(\'/a\');\nconst config = JSON.parse(await configPath.readFile(\'utf8\'));\nawait configPath.replaceFile(JSON.stringify(config));',
        ],
        [
            'a write of another path or of other data',
            'const templatePath = new Path(\'/a\');\nconst configPath = new Path(\'/b\');\nconst template = await templatePath.readFile(\'utf8\');\nawait configPath.replaceFile(template);\nawait templatePath.replaceFile(\'\');',
        ],
        [
            'a write that sets the mode, a property of the same name, and another file read alongside',
            'const envPath = new Path(\'/a\');\nconst templatePath = new Path(\'/b\');\nconst content = (await envPath.readFile(\'utf8\')).replaceAll(\'a\', \'b\');\nawait envPath.replaceFile(content, 0o600);\nconst defaults = { content: \'x\' };\nawait envPath.replaceFile(defaults.content);\nconst [, template] = await Promise.all([envPath.readFile(\'utf8\'), templatePath.readFile(\'utf8\')]);\nawait envPath.replaceFile(template);',
        ],
        [
            'a write in another function',
            'const statePath = new Path(\'/a\');\nconst state = await statePath.readFile(\'utf8\');\nexport async function restore() {\n    await statePath.replaceFile(state);\n}',
        ],
        [
            'a text that is not from a Path',
            'declare const store: { readFile: (encoding: string) => Promise<string>; replaceFile: (data: string) => Promise<void> };\nconst text = await store.readFile(\'utf8\');\nawait store.replaceFile(text);',
        ],
    ])(
        'should allow %s',
        (_, code) => {
            expect(lint(code, 'update-text-file', { typed: true })).toEqual([]);
        },
    );
});
