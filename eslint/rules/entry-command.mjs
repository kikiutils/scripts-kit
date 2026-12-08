function findVariable(scope, name) {
    for (let current = scope; current; current = current.upper) {
        const variable = current.set.get(name);
        if (variable) return variable;
    }
}

export const entryCommand = {
    meta: {
        schema: [],
        type: 'problem',
    },
    create: (context) => {
        let hasCommand = false;
        let hasDescription = false;
        let isParsed = false;
        let hasAsyncAction = false;
        const syncParses = [];
        const messages = [
            [
                () => hasCommand,
                'Parse the arguments with new Command() from @commander-js/extra-typings, even without options, so --help never runs the script.',
            ],
            [
                () => isParsed,
                'Call .parse() or await .parseAsync() on the command; until then --help and wrong arguments still run the script.',
            ],
            [
                () => hasDescription,
                'Describe the script with .description(), which --help shows: what it does and what to watch out for.',
            ],
        ];

        return {
            'CallExpression[callee.property.name="description"]': () => {
                hasDescription = true;
            },
            // Without arguments, which tells the command's parse from JSON.parse and the like.
            'CallExpression[callee.property.name=/^parse(?:Async)?$/][arguments.length=0]': () => {
                isParsed = true;
            },
            'CallExpression[callee.computed=false][callee.property.name="action"]': (node) => {
                let [handler] = node.arguments;
                // A handler passed by name, such as .action(check), is looked up where it is declared.
                if (handler?.type === 'Identifier') {
                    const variable = findVariable(context.sourceCode.getScope(node), handler.name);
                    // Only a function declaration or a variable says how the handler was made; a parameter's definition is the function that takes it.
                    const definition = variable?.defs.find(({ type }) => type === 'FunctionName' || type === 'Variable')?.node;
                    handler = definition?.type === 'VariableDeclarator' ? definition.init : definition;
                }

                if (handler?.async) hasAsyncAction = true;
            },
            'CallExpression[callee.property.name="parse"][arguments.length=0]': (node) => {
                syncParses.push(node);
            },
            'NewExpression[callee.name="Command"]': () => {
                hasCommand = true;
            },
            'Program:exit': (node) => {
                // .parse() starts an async action without waiting for it, so the code after it runs first and a failure becomes an unhandled rejection.
                if (hasAsyncAction) {
                    for (const parse of syncParses) {
                        context.report({
                            message: 'Call await .parseAsync() instead of .parse(); .parse() does not wait for an async action, so the code after it runs first and a failure becomes an unhandled rejection.',
                            node: parse,
                        });
                    }
                }

                const message = messages.find(([isMet]) => !isMet())?.[1];
                if (message) {
                    context.report({
                        loc: node.loc.start,
                        message,
                    });
                }
            },
        };
    },
};
