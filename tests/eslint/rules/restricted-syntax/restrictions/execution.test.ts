import {
    describe,
    expect,
    it,
} from 'bun:test';

import { lint } from '../../../lint';

describe('restricted-syntax', () => {
    it.each([
        [
            'bun $',
            'import { $ } from \'bun\';',
            'Use execa',
        ],
        [
            'child_process',
            'import { spawn } from \'node:child_process\';',
            'Use execa',
        ],
        [
            'Bun.spawn',
            'Bun.spawn([\'ls\']);',
            'Use execa',
        ],
        [
            'apt-get update',
            'await run`apt-get update`;',
            'updateAptIndex',
        ],
        [
            'apt-get update with options',
            'await run`apt-get -o Acquire::Retries=3 update --error-on=any`;',
            'updateAptIndex',
        ],
        [
            'apt-get update after interpolated options',
            `await run\`apt-get \${options} update\`;`,
            'updateAptIndex',
        ],
        [
            'apt-get install',
            'await run`apt-get install -y --no-install-recommends fail2ban`;',
            'installPackages',
        ],
        [
            'apt-get purge',
            'await run`apt-get purge -y sysstat`;',
            'purgePackages',
        ],
        [
            'apt-get remove --purge',
            'await run`apt-get remove -y --auto-remove --purge open-vm-tools`;',
            'purgePackages',
        ],
        [
            'apt-get install after interpolated options',
            `await run\`apt-get \${options} install -y fail2ban\`;`,
            'installPackages',
        ],
    ])(
        'should report %s',
        (_, code, message) => {
            expect(lint(code, 'restricted-syntax').map((actual) => actual.includes(message))).toEqual([true]);
        },
    );

    it.each([
        [
            'other apt-get commands',
            `await run\`apt-get upgrade -y\`;\nawait run\`apt-get remove -y sysstat\`;\nawait run\`chroot /mnt apt-get update\`;\nawait run\`chroot \${root} apt-get update\`;\nawait run\`git -C /etc/apt submodule update --init\`;`,
        ],
    ])(
        'should allow %s',
        (_, code) => {
            expect(lint(code, 'restricted-syntax')).toEqual([]);
        },
    );
});
