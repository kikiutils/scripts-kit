# bash-kit

Shared Bash library, script rules, and shell checker. Downstream repos vendor `public/` at `scripts/libs/public/`
through `git subtree` and must not edit it.

## Downstream setup

```bash
git subtree add --prefix scripts/libs/public <bash-kit> dist --squash   # update: git subtree pull ...
ln -s scripts/libs/public/lint/shellcheckrc .shellcheckrc               # editor integration
ln -s scripts/libs/public/lint/sgconfig.yml sgconfig.yml
```

- Node repos: add devDependency `@ast-grep/cli`, allow it in `pnpm-workspace.yaml` `allowBuilds`, and add the script
  `"lint:sh": "scripts/libs/public/lint/check.sh"`.
- Rust repos: install ast-grep from the existing linter install script.
- Run `scripts/libs/public/lint/check.sh` (needs `shfmt`, `shellcheck`, `ast-grep`).

Rules: [`public/RULES.md`](public/RULES.md).

## Publishing

`./update-dist.sh` points the local `dist` branch at `public/` split from `HEAD`; it refuses to move `dist`
backwards. Then `git push origin dist`.
