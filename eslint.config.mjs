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
        rules: {
            // Keeps the shared config's axios exception. tinyexec does not document Windows PATHEXT, shebang or .cmd handling; execa does.
            'e18e/ban-dependencies': [
                'error',
                {
                    allowed: [
                        'axios',
                        'execa',
                    ],
                },
            ],
        },
    },
);
