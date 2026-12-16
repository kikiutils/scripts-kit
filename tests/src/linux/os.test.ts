import {
    describe,
    expect,
    expectTypeOf,
    it,
} from 'bun:test';

import { getArch } from '../../../kit/src/linux/os';

describe('getArch', () => {
    it.skipIf(process.platform !== 'linux')(
        'names the architecture as Node and as Debian do',
        () => {
            const node = getArch('node');
            const debian = getArch('debian');
            expectTypeOf(node).toEqualTypeOf<'arm64' | 'x64'>();
            expectTypeOf(debian).toEqualTypeOf<'amd64' | 'arm64'>();
            expectTypeOf(getArch('node' as 'debian' | 'node')).toEqualTypeOf<'amd64' | 'arm64' | 'x64'>();
            const expected: Record<string, Array<'amd64' | 'arm64' | 'x64'>> = {
                arm64: [
                    'arm64',
                    'arm64',
                ],
                x64: [
                    'x64',
                    'amd64',
                ],
            };

            expect([
                node,
                debian,
            ]).toEqual(expected[process.arch]!);
        },
    );
});
