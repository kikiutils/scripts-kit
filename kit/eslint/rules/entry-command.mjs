export const entryCommand = {
    meta: {
        schema: [],
        type: 'problem',
    },
    create: (context) => {
        let hasCommand = false;
        return {
            'NewExpression[callee.name="Command"]': () => {
                hasCommand = true;
            },
            'Program:exit': (node) => {
                if (hasCommand) return;
                context.report({
                    loc: node.loc.start,
                    message: 'Parse the arguments with new Command() from @commander-js/extra-typings, even without options, so --help never runs the script.',
                });
            },
        };
    },
};
