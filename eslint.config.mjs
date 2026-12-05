import { antfu } from '@antfu/eslint-config';
import { createBaseConfigs } from '@kikiutils/eslint-config/base';

export default antfu(
    { typescript: true },
    createBaseConfigs('bun', { tsconfigRootDir: import.meta.dirname }),
    {
        files: ['kit/package.json'],
        rules: {
            // tinyexec does not document Windows PATHEXT, shebang or .cmd handling; execa does.
            'e18e/ban-dependencies': [
                'error',
                { allowed: ['execa'] },
            ],
        },
    },
);
