export const entryCommand = {
    meta: {
        schema: [],
        type: 'problem',
    },
    create: (context) => {
        let hasCommand = false;
        let hasDescription = false;
        return {
            'CallExpression[callee.property.name="description"]': () => {
                hasDescription = true;
            },
            'NewExpression[callee.name="Command"]': () => {
                hasCommand = true;
            },
            'Program:exit': (node) => {
                if (hasCommand && hasDescription) return;
                context.report({
                    loc: node.loc.start,
                    message: hasCommand
                        ? 'Describe the script with .description(), which --help shows: what it does and what to watch out for.'
                        : 'Parse the arguments with new Command() from @commander-js/extra-typings, even without options, so --help never runs the script.',
                });
            },
        };
    },
};
