// A check that only reads what is known before assertRoot(), such as the options and arguments, runs before it, so a wrong argument is reported without rerunning under sudo first.
const effectPattern = /^(?:Assignment|Await|Call|Import|New|TaggedTemplate|Update)Expression$/;

/** Identifiers read at runtime, skipping property names and TypeScript types. */
function* identifiers(node) {
    if (node.type === 'Identifier') yield node;
    for (const [key, value] of Object.entries(node)) {
        if (key === 'parent' || key === 'typeAnnotation' || key === 'typeArguments' || (key === 'property' && node.type === 'MemberExpression' && !node.computed) || (key === 'key' && node.type === 'Property' && !node.computed)) continue;
        for (const child of Array.isArray(value) ? value : [value]) if (typeof child?.type === 'string') yield* identifiers(child);
    }
}

function* nodes(node) {
    yield node;
    for (const [key, value] of Object.entries(node)) {
        if (key === 'parent') continue;
        for (const child of Array.isArray(value) ? value : [value]) if (typeof child?.type === 'string') yield* nodes(child);
    }
}

export const entryCheckOrder = {
    meta: {
        schema: [],
        type: 'suggestion',
    },
    create: (context) => ({
        Program: (program) => {
            const root = program.body.find((statement) => statement.type === 'ExpressionStatement' && statement.expression.type === 'CallExpression' && statement.expression.callee.name === 'assertRoot');
            if (!root) return;
            const scope = context.sourceCode.getScope(program);
            const moduleScope = scope.childScopes.find(({ type }) => type === 'module') ?? scope;
            // Set before assertRoot() and not written between it and the check.
            const isKnown = (identifier, check) => {
                const variable = moduleScope.set.get(identifier.name) ?? scope.set.get(identifier.name);
                // A global, such as Error.
                if (!variable || variable.defs.length === 0) return true;
                if (!variable.defs.every(({ node }) => node.range[1] <= root.range[0])) return false;
                return variable.references.every((reference) => !reference.isWrite() || reference.init || reference.identifier.range[0] < root.range[0] || reference.identifier.range[0] > check.range[0]);
            };

            for (const statement of program.body.filter(({ range }) => range[0] > root.range[0])) {
                if (statement.type !== 'IfStatement' || statement.alternate) continue;
                const body = statement.consequent.type === 'BlockStatement' ? statement.consequent.body : [statement.consequent];
                if (body.length !== 1 || body[0].type !== 'ThrowStatement') continue;
                if ([...nodes(statement.test)].some((node) => effectPattern.test(node.type) || node.operator === 'delete')) continue;
                if (![...identifiers(statement)].every((identifier) => isKnown(identifier, statement))) continue;
                context.report({
                    message: 'Move this check above assertRoot(); it only reads what is known before it, such as the options and arguments, so the error is reported without rerunning under sudo first.',
                    node: statement,
                });
            }
        },
    }),
};
