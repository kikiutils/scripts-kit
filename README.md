# scripts-kit

各 repo `scripts/` 的共用基礎：固定版本的 Bun 啟動器（`kit/run.sh`）、共用模組（`kit/package.json` 的 `exports`）、腳本規範（[`kit/RULES.md`](kit/RULES.md)）與 lint 設定。下游以 `git subtree` 將 `kit/` 放在 `scripts/kit/`，不在下游修改。

## 下游導入

```bash
# git subtree 需要至少一個 commit。
git subtree add --prefix scripts/kit https://github.com/kikiutils/scripts-kit dist --squash
cp -rn scripts/kit/template/. .
./install-dependencies.sh
```

[`kit/template/`](kit/template) 是根目錄的起始檔（含 editorconfig、Git 與 VS Code 設定、權限腳本），`cp -n` 不覆蓋既有檔案，已有的檔案需在 `./install-dependencies.sh` 前對照手動合併：

- `package.json`：`workspaces` 與 devDependency `"@kikiutils/scripts-kit": "workspace:*"`，以 Bun 管理依賴。腳本直接 import 的套件（execa、`@commander-js/extra-typings` 與 peer `commander` 等）也列在下游自己的 `package.json`：isolated linker 下，kit 的 dependencies 只有 kit 內的檔案能匯入。
- `eslint.config.mjs`：`createScriptsConfigs(腳本 glob, 模組 glob)`，並把 `scripts/kit/**` 列入 `ignores`，否則其中的檔案會被當成下游的入口檔。模組 glob（預設 `scripts/libs/`、`scripts/constants/`）是被匯入而不直接執行的檔案，腳本 glob（預設 `scripts/**/*.ts`）中其餘的就是入口檔。
- `lint` 在 eslint 之後接 `bun scripts/kit/bin/lint-shell.ts`（`lint:fix` 加 `--fix`，略過路徑用 `--exclude`），以 PATH 上的 `shellcheck`、`shfmt` 檢查 Git 未忽略的 `*.sh`。

## 使用

- 執行：`scripts/kit/run.sh scripts/<name>.ts`。`node_modules` 不存在或與 `bun.lock` 不一致時會先 `bun install --frozen-lockfile`；以 `sudo` 執行時裝出來的檔案屬於 root。
- 更新 kit：`scripts/kit/update.sh`，產生 squash 與 merge commit，未 stage 的變更會保留。kit 的 dependencies 有變時，接著執行 `scripts/kit/run.sh install` 並提交 `bun.lock`，否則 `--frozen-lockfile` 會讓腳本無法啟動。
- Windows 只支援 x64：裝 Git for Windows，`run.sh`、`update.sh` 都在 Git Bash（或 MSYS2）中執行。

## 維護

- 更新 Bun：`kit/run.sh scripts/update-bun.ts`，把 `kit/bun/` 固定到最新 release，下游在下次 `update.sh` 後首次執行時下載。
- 發佈：`kit/run.sh scripts/publish.ts`，由 `main` 更新 `dist` 後一起 push 到 origin。
