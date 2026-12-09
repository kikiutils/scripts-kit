# scripts-kit

各 repo `scripts/` 的共用基礎：固定版本的 Bun 啟動器、腳本規範（[`kit/RULES.md`](kit/RULES.md)）與 lint 設定。下游以 `git subtree` 將 `kit/` 放在 `scripts/kit/`，不在下游修改。

## 下游導入

```bash
git subtree add --prefix scripts/kit https://github.com/kikiutils/scripts-kit dist --squash
```

更新：`scripts/kit/update.sh`（未 stage 的變更會保留，但改到 kit 內將被更新的檔案時 Git 會中止。會產生 squash 與 merge commit）。kit 的 dependencies 有變時，接著執行 `scripts/kit/run.sh install` 並提交更新後的 `bun.lock`：`run.sh` 以 `--frozen-lockfile` 安裝，lock 檔過期時腳本無法啟動。

`package.json` 加入 `"workspaces": ["scripts/kit"]` 與 devDependency `"@kikiutils/scripts-kit": "workspace:*"`；pnpm 改在 `pnpm-workspace.yaml` 的 `packages` 加入。腳本直接 import 的套件（execa、axios、`@commander-js/extra-typings` 與它的 peer `commander` 等）列在下游自己的 `package.json`：isolated linker 下，kit 的 dependencies 只有 kit 內的檔案能匯入。

執行：`scripts/kit/run.sh scripts/<name>.ts`。`node_modules` 不存在或與 `bun.lock` 不一致時會先以 `bun install --frozen-lockfile` 安裝；以 `sudo` 執行時裝出來的檔案屬於 root。Windows 只支援 x64，需安裝 Git for Windows，在 Git Bash（或 MSYS2）中執行。

### lint

`eslint.config.mjs` 加入 `createScriptsConfigs(腳本 glob, 模組 glob)`（`@kikiutils/scripts-kit/eslint`），並把 `scripts/kit/**` 列入 `ignores`：它在本 repo 檢查，否則其中的檔案會被當成下游的入口檔。

- 腳本 glob 預設 `scripts/**/*.ts`。模組 glob 是被匯入而不直接執行的檔案，預設 `scripts/libs/` 與 `scripts/constants/`；腳本 glob 中沒被它涵蓋的就是入口檔。
- `package.json` 的 `lint` 在 eslint 之後接 `bun scripts/kit/bin/lint-shell.ts`（`lint:fix` 加 `--fix`），以 `shellcheck` 與 `shfmt` 檢查未被 ignore 的 `*.sh`；要略過的路徑用 `--exclude`。

## 更新 Bun

`kit/run.sh scripts/update-bun.ts`：把 `kit/bun/` 固定到最新 release。下游在下次 `update.sh` 後首次執行時下載新版。

## 發佈

`kit/run.sh scripts/publish.ts`：由 `main` 更新 `dist`，再一起 push 到 origin。
