const topLevelFunctionCall = 'CallExpression[callee.type=/^(?:Arrow)?FunctionExpression$/]';

export const entryRestrictions = [
    {
        message: 'Write entry code at the top level; top-level await makes an IIFE unnecessary and its rejection unhandled.',
        selector: `Program > ExpressionStatement > ${topLevelFunctionCall}, Program > ExpressionStatement > :matches(AwaitExpression, UnaryExpression) > ${topLevelFunctionCall}`,
    },
    {
        message: 'Keep entry files out of imports instead of checking import.meta.main; move shared code to a library file.',
        selector: 'MemberExpression[object.type="MetaProperty"][property.name="main"]',
    },
];
