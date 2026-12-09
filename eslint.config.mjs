import { antfu } from '@antfu/eslint-config';
import { createBaseConfigs } from '@kikiutils/eslint-config/base';
import { createScriptsConfigs } from '@kikiutils/scripts-kit/eslint';

export default antfu(
    { typescript: true },
    createBaseConfigs('bun', { tsconfigRootDir: import.meta.dirname }),
    createScriptsConfigs(
        [
            'kit/bin/**/*.ts',
            'kit/src/**/*.ts',
            'scripts/**/*.ts',
        ],
        [
            'kit/src/**/*.ts',
            'scripts/libs/**/*.ts',
        ],
    ),
    {
        files: ['tests/**/*.ts'],
        rules: {
            // bun-types declares the rejects and resolves matchers as returning void, but they return a promise that must be awaited for a failure to fail the test.
            'ts/await-thenable': 'off',
        },
    },
);
