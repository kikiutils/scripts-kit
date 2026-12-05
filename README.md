# scripts-kit

各 repo `scripts/` 的共用基礎：固定版本的 Bun 啟動器、腳本規範（[`kit/RULES.md`](kit/RULES.md)）與 lint 設定。下游以 `git subtree` 將 `kit/` 放在 `scripts/kit/`，不在下游修改。

## 下游導入

```bash
git subtree add --prefix scripts/kit https://github.com/kikiutils/scripts-kit dist --squash
```

更新：`scripts/kit/update.sh`（需工作區乾淨，會產生 squash 與 merge commit）。

`package.json` 加入 `"workspaces": ["scripts/kit"]` 與 devDependency `"@kikiutils/scripts-kit": "workspace:*"`；pnpm 改在 `pnpm-workspace.yaml` 的 `packages` 加入。腳本直接 import 的套件（如 execa）由下游自行安裝。

執行：`scripts/kit/run.sh scripts/<name>.ts`。

## 發佈

`kit/run.sh scripts/publish.ts`：由 `main` 更新 `dist`，再一起 push 到 origin。
