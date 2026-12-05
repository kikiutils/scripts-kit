# TODO

## lint 規則（需自訂規則或等下游實際寫腳本後評估）

- [ ] 入口檔禁止 shebang：`#!/usr/bin/env bun` 讓人直接 `./x.ts` 執行，用的是 PATH 上的 Bun 而非 `run.sh` 固定的版本。hashbang 是註解，`no-restricted-syntax` 選不到，需自訂規則。
- [ ] 入口檔開頭必須有 `// Usage:` 註解：寫出完整執行方式（是否需要 `sudo`、經 `run.sh`、參數），這些從程式碼看不出來。需自訂規則檢查第一個註解。
- [ ] 入口檔（`scripts/<name>.ts`）不可被 import：`no-restricted-imports` 的相對路徑 regex 依目錄深度判斷會誤報（`scripts/libs/` 內的同層 import），需自訂規則解析實際路徑。
- [ ] lib 檔（`scripts/libs/**`、`kit/src/**`）頂層只允許 import／export／宣告：需自訂規則。
- [ ] 路徑與檔案操作改用 `@kikiutils/shared/classes/path` 的 `Path`：禁止從 `node:fs`、`node:fs/promises`、`node:path` 匯入 `Path` 已提供的成員（selector 依 `ImportSpecifier` 名稱，白名單只留 `Path` 沒有的，如 `mkdtemp`、`constants`）。
- [ ] 雜湊改用 `@kikiutils/shared/crypto-hash`（`cryptoSha256` 等）：禁止 `node:crypto` 的 `createHash`／`hash`（selector：`ImportDeclaration[source.value=/^(?:node:)?crypto$/] > ImportSpecifier[imported.name=/^(?:createHash|hash)$/]`）。
- [ ] `apt-get update` 必須帶 `--error-on=any`：否則來源抓取失敗仍回傳 0，後續 install 會靜默裝到發行版的套件。需自訂規則檢查 execa 呼叫的參數陣列（第一個參數 `apt-get`、陣列含 `update` 卻沒有 `--error-on=any`）。
- [ ] `fetch` 的回應必須先檢查 `response.ok` 再讀 body：需型別感知的自訂規則，等出現第二個漏檢案例再評估。

## 檢查工具

- [ ] Bash 檔案（`kit/run.sh`、`kit/update.sh`、各 repo 頂層的 `*.sh`）納入檢查：`lint` script 加 `shellcheck` 與 `shfmt -d`，或併入 ESLint 以外的一個 `check` script；目前只靠手動執行。

## 驗證

- [ ] Windows：execa 在 Bun 1.4 下執行 `.cmd` shim（隨 `run.ps1` 一起測）。
