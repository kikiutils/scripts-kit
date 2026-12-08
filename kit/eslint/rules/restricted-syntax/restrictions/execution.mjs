// execa itself and the instances bound from it, which by convention are named after it or run.
const execaTag = '/^(?:execa|run)(?:[\\dA-Z]|$)/';

export const executionRestrictions = [
    {
        message: 'Use execa: Bun Shell is not POSIX sh, and Bun.spawn and node:child_process do not run .cmd shims on Windows.',
        selector: [
            String.raw`ImportDeclaration[source.value="bun"] > ImportSpecifier[imported.name=/^(?:\$|spawn|spawnSync)$/]`,
            'ImportDeclaration[source.value=/^(?:node:)?child_process$/]',
            String.raw`MemberExpression[object.name="Bun"][property.name=/^(?:\$|spawn|spawnSync)$/]`,
        ].join(', '),
    },
    {
        message: 'Name an instance bound from execa with an execa or run prefix; the checks on its commands find it by that name.',
        selector: `VariableDeclarator[id.type="Identifier"][init.type="CallExpression"][init.callee.name=${execaTag}][init.arguments.length=1][init.arguments.0.type="ObjectExpression"]:not([id.name=${execaTag}])`,
    },
    {
        message: 'Call execa as a template; the checks on its commands only read templates.',
        selector: `CallExpression:matches([callee.name=${execaTag}], [callee.callee.name=${execaTag}])[arguments.1.type="ArrayExpression"]`,
    },
    {
        message: 'Update the index with updateAptIndex from @kikiutils/scripts-kit/linux/apt, which waits for the apt timers and passes --error-on=any; without it a failed source still exits 0 and the next install silently uses stale or distribution packages.',
        selector: String.raw`TaggedTemplateExpression > TemplateLiteral > TemplateElement[value.raw=/apt-get\s+(?:-\S+\s+)*update(?![^\n]*--error-on=any)/]`,
    },
    {
        message: 'execa templates do not interpret quotes, which become part of the argument; pass a value that contains spaces as an interpolation instead.',
        selector: `TaggedTemplateExpression:matches([tag.name=${execaTag}], [tag.callee.name=${execaTag}]) > TemplateLiteral > TemplateElement[value.raw=/["']/]`,
    },
    {
        message: 'Pass arguments in an execa template instead of running through a shell, which reinterprets them.',
        selector: 'CallExpression > ObjectExpression > Property[key.name="shell"]:not([value.value=false])',
    },
];
