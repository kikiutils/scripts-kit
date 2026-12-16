import {
    afterEach,
    beforeEach,
    describe,
    expect,
    expectTypeOf,
    it,
} from 'bun:test';

import {
    confirm,
    pickNamed,
    resolveValue,
    selectItems,
} from '../../kit/src/prompt';

const env = 'SCRIPTS_KIT_TEST_VALUE';
const message = 'Domain';
const validate = (value: string) => value.includes('.') ? undefined : 'Not a domain.';

// Without a terminal, as under cloud-init or CI, the function must resolve or fail without prompting.
const originalIsTTY = process.stdin.isTTY;
beforeEach(() => {
    process.stdin.isTTY = false;
    delete process.env[env];
});

afterEach(() => {
    process.stdin.isTTY = originalIsTTY;
    delete process.env[env];
});

describe('resolveValue without a terminal', () => {
    it('returns a valid given value', async () => {
        const resolved = await resolveValue({
            env,
            message,
            validate,
            value: 'example.com',
        });

        expectTypeOf(resolved).toEqualTypeOf<string>();
        expect(resolved).toBe('example.com');
    });

    it('rejects an invalid given value', async () => {
        await expect(resolveValue({
            message,
            validate,
            value: 'example',
        })).rejects.toThrow('Domain: Not a domain.');
    });

    it('prefers the given value over the environment', async () => {
        process.env[env] = 'env.example.com';
        expect(await resolveValue({
            env,
            message,
            value: 'example.com',
        })).toBe('example.com');
    });

    it('takes and validates the environment variable', async () => {
        process.env[env] = 'env.example.com';
        expect(await resolveValue({
            default: 'default.example.com',
            env,
            message,
            validate,
        })).toBe('env.example.com');

        process.env[env] = 'example';
        await expect(resolveValue({
            env,
            message,
            validate,
        })).rejects.toThrow('Domain: Not a domain.');
    });

    it('treats an empty given value or environment variable as none', async () => {
        process.env[env] = 'env.example.com';
        expect(await resolveValue({
            env,
            message,
            value: '',
        })).toBe('env.example.com');

        process.env[env] = '';
        expect(await resolveValue({
            default: 'default.example.com',
            env,
            message,
            value: '',
        })).toBe('default.example.com');
    });

    it('fails naming the environment variable when nothing resolves', async () => {
        await expect(resolveValue({
            env,
            message,
        })).rejects.toThrow(`Domain is required; set ${env}.`);

        await expect(resolveValue({ message })).rejects.toThrow('Domain is required.');
    });

    it('resolves to undefined when not required and nothing resolves', async () => {
        const resolved = await resolveValue({
            env,
            message,
            required: false,
        });

        // A boolean only known at run time; false here, as beforeEach clears the variable.
        const maybeResolved = await resolveValue({
            message,
            required: Boolean(process.env[env]),
        });

        expectTypeOf(resolved).toEqualTypeOf<string | undefined>();
        expectTypeOf(maybeResolved).toEqualTypeOf<string | undefined>();
        expect(resolved).toBeUndefined();
        expect(maybeResolved).toBeUndefined();
    });

    it('checks the default like any other value, without showing it', async () => {
        await expect(resolveValue({
            default: 'secret-default',
            message,
            secret: true,
            validate,
        })).rejects.toThrow(/^Domain: Not a domain\.$/);
    });

    it('accepts only the choices', async () => {
        const choices = [
            'yes',
            'no',
        ];

        expect(await resolveValue({
            choices,
            message,
            value: 'no',
        })).toBe('no');

        await expect(resolveValue({
            choices,
            message,
            value: 'maybe',
        })).rejects.toThrow('Domain: Choose one of yes, no.');
    });
});

describe('selectItems without a terminal', () => {
    const choices = [
        'a',
        'b',
        'c',
    ];

    it('returns the named choices in the order of the choices', async () => {
        expect(await selectItems({
            choices,
            message: 'Services',
            names: [
                'c',
                'a',
            ],
        })).toEqual([
            'a',
            'c',
        ]);
    });

    it('returns every choice with all', async () => {
        expect(await selectItems({
            all: true,
            choices,
            message: 'Services',
            names: [],
        })).toEqual(choices);
    });

    it('rejects unknown names, even without choices', async () => {
        await expect(selectItems({
            choices,
            message: 'Services',
            names: ['d'],
        })).rejects.toThrow('Services: unknown d; choose from a, b, c.');

        await expect(selectItems({
            choices: [],
            message: 'Services',
            names: ['d'],
        })).rejects.toThrow('Services: unknown d; choose from none.');
    });

    it('returns nothing without prompting when there is nothing to choose', async () => {
        process.stdin.isTTY = true;
        expect(await selectItems({
            choices: [],
            message: 'Services',
            names: [],
        })).toEqual([]);
    });

    it('rejects all together with names, and neither', async () => {
        await expect(selectItems({
            all: true,
            choices,
            message: 'Services',
            names: ['a'],
        })).rejects.toThrow('Services: pass either -a or names, not both.');

        await expect(selectItems({
            choices,
            message: 'Services',
            names: [],
        })).rejects.toThrow('Services: no terminal to ask on; pass -a or names.');
    });
});

describe('pickNamed', () => {
    const items = [
        {
            id: 1,
            name: 'a',
        },
        {
            id: 2,
            name: 'b',
        },
        {
            id: 3,
            name: 'c',
        },
    ];

    it('returns each named item once, in the order named', () => {
        const picked = pickNamed(
            items,
            [
                'c',
                'a',
                'c',
            ],
            {
                key: ({ name }) => name,
                message: 'Services',
            },
        );

        expectTypeOf(picked).toEqualTypeOf<Array<{ id: number; name: string }>>();
        expect(picked.map(({ id }) => id)).toEqual([
            3,
            1,
        ]);
    });
});

describe('confirm without a terminal', () => {
    it('agrees with yes', async () => {
        expect(await confirm({
            message: 'Remove the user?',
            yes: true,
        })).toBe(true);
    });

    it('fails pointing to --yes instead of asking', async () => {
        await expect(confirm({ message: 'Remove the user?' })).rejects.toThrow('No terminal to ask on; pass --yes to agree to: Remove the user?.');
    });
});
