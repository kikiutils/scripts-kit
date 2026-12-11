import { getTypes } from './types.mjs';

const calledMethod = (node, name) => node?.type === 'CallExpression' && node.callee.type === 'MemberExpression' && !node.callee.computed && node.callee.property.name === name ? node.callee.object : undefined;
const isFunction = (node) => /Function/.test(node.type);
const isJsonParse = (node) => node.type === 'CallExpression' && node.callee.type === 'MemberExpression' && node.callee.object.name === 'JSON' && node.callee.property.name === 'parse';

export const updateTextFile = {
    meta: {
        schema: [],
        type: 'suggestion',
    },
    create: (context) => {
        const { nameOf } = getTypes(context);
        const { sourceCode } = context;
        const enclosingFunction = (node) => sourceCode.getAncestors(node).findLast(isFunction);
        const visit = (node, callback) => {
            if (!node || typeof node.type !== 'string' || callback(node) === false) return;
            for (const key of sourceCode.visitorKeys[node.type] ?? []) [node[key]].flat().forEach((child) => visit(child, callback));
        };

        // Through the reference, so a property name or a shadowing variable of the same name is not taken for it.
        const findVariable = (identifier) => sourceCode.getScope(identifier).references.find((reference) => reference.identifier === identifier)?.resolved;

        // Whether `node` holds the text of the file at `pathText`, read as utf8 there or through a const in `owner` that holds it. A read parsed as JSON is data, which updateTextFile does not edit; one in a callback may not be what it returns.
        const holdsText = (node, pathText, owner, seen) => {
            let found = false;
            visit(
                node,
                (child) => {
                    if (found || isJsonParse(child) || isFunction(child)) return false;
                    const reader = calledMethod(child, 'readFile');
                    if (reader && child.arguments[0]?.value === 'utf8' && sourceCode.getText(reader) === pathText && nameOf(reader) === 'Path') found = true;
                    else if (child.type === 'Identifier') {
                        const variable = findVariable(child);
                        const definition = variable?.defs[0];
                        if (seen.has(variable) || definition?.type !== 'Variable' || definition.parent.kind !== 'const' || definition.node.id.type !== 'Identifier' || enclosingFunction(definition.node) !== owner) return;
                        seen.add(variable);
                        found = holdsText(definition.node.init, pathText, owner, seen);
                    }
                },
            );

            return found;
        };

        return {
            CallExpression: (node) => {
                const path = calledMethod(node, 'replaceFile');
                // A write with a mode or an owner sets them, which updateTextFile would keep as they are.
                if (!path || node.arguments.length !== 1 || nameOf(path) !== 'Path') return;
                if (!holdsText(node.arguments[0], sourceCode.getText(path), enclosingFunction(node), new Set())) return;
                context.report({
                    message: 'Edit a text file with updateTextFile from @kikiutils/scripts-kit/files, which writes only when the text changed and keeps the file\'s mode and owner.',
                    node,
                });
            },
        };
    },
};
