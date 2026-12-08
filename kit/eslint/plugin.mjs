import { entryCheckOrder } from './rules/entry-check-order.mjs';
import { entryCommand } from './rules/entry-command.mjs';
import { entryHeader } from './rules/entry-header.mjs';
import { moduleDefinitionsOnly } from './rules/module-definitions-only.mjs';
import { noEntryImports } from './rules/no-entry-imports.mjs';
import { restrictedSyntax } from './rules/restricted-syntax/index.mjs';

/** @type {import('eslint').ESLint.Plugin} */
export const plugin = {
    rules: {
        'entry-check-order': entryCheckOrder,
        'entry-command': entryCommand,
        'entry-header': entryHeader,
        'module-definitions-only': moduleDefinitionsOnly,
        'no-entry-imports': noEntryImports,
        'restricted-syntax': restrictedSyntax,
    },
};
