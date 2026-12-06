# TODO

## lint 規則（需自訂規則或等下游實際寫腳本後評估）

- [ ] 路徑與檔案操作改用 `@kikiutils/shared/classes/path` 的 `Path`：禁止從 `node:fs`、`node:fs/promises`、`node:path` 匯入 `Path` 已提供的成員（selector 依 `ImportSpecifier` 名稱，白名單只留 `Path` 沒有的，如 `mkdtemp`、`constants`）。
- [ ] 入口檔頂層順序（`kit/RULES.md`「入口檔」）：「執行語句之後不可再宣告 function」已由 lint 檢查；type、常數與 CLI 定義的相對順序需自訂規則（以 `await` 初始化的常數與執行語句難以區分，先觀察下游實際寫法）。
- [ ] 模組層級 `Path` 常數的命名（檔案 `…Path`、目錄 `…Dir`）：`new Path(...)` 直接初始化的已由 lint 檢查；經 `.join()` 等方法取得的需型別感知的自訂規則。

### `kit/RULES.md` 中可改由 lint 檢查的規範（做完就從 RULES 刪掉該條）

- [ ] 失敗時 `throw new Error`：禁止 `process.exit`（`CallExpression[callee.object.name="process"][callee.property.name="exit"]`）與指定 `process.exitCode`。訊息：丟出寫明原因與下一步的 Error。
- [ ] execa 綁定實例的命名：`VariableDeclarator[init.type="CallExpression"][init.callee.name=/^(?:execa|run)/][init.arguments.length=1][init.arguments.0.type="ObjectExpression"]:not([id.name=/^(?:execa|run)/])`。訊息：以 `execa` 或 `run` 開頭命名，template 的檢查才認得。現況：`scripts/publish.ts` 的 `git` 會被報，要一併改名。
- [ ] axios 必須設 `validateStatus`：`CallExpression[callee.object.name="axios"]:not(:has(Property[key.name="validateStatus"]))`，只認得直接寫在呼叫裡的設定物件。訊息：設 `validateStatus: null` 後自行檢查狀態碼並丟出自己的錯誤訊息。
- [ ] `Command` 必須有 `.description()`：併入 `entry-command`，檔案內找不到 `CallExpression[callee.property.name="description"]` 時報錯。
- [ ] 不自行提權：禁止以 `sudo` 為指令，`TaggedTemplateExpression > TemplateLiteral > TemplateElement[value.raw=/^\s*sudo\b/]` 與 `CallExpression[arguments.0.value="sudo"]`。訊息：需要 root 時報錯並說明，由使用者以 sudo 執行整支腳本。
- [ ] 共用路徑的匯入形式：來源以 `constants/paths` 結尾的 `ImportDeclaration` 必須是 `import * as paths`（`:not(:has(ImportNamespaceSpecifier[local.name="paths"]))`）。
- [ ] Bash 開頭：`kit/bin/lint-shell.ts` 對 shebang 是 bash 的檔案檢查含有 `set -euo pipefail` 與 `shopt -s inherit_errexit` 兩行；`cd "${SCRIPT_DIR}"` 依腳本是否收路徑參數而定，不檢查。

### 已從 `kit/RULES.md` 移除的風格規範（純格式，要跨 repo 一致時才做成 lint）

- [ ] `.opts()` 的結果不解構，存成 `options`：`VariableDeclarator[id.type="ObjectPattern"] > CallExpression[callee.property.name="opts"]`。
- [ ] `Command` 的鏈式呼叫一行一個：`style/newline-per-chained-call`，只套用在入口檔。
- [ ] 只有一個 `throw` 的守衛句寫成一行：`IfStatement[alternate=null] > BlockStatement[body.length=1] > ThrowStatement`。訊息很長時一行會過寬，lcas 目前有 2 處是多行寫法。
- [ ] `logger` 與 `Error` 的訊息以字母結尾時要加句號（進行中的用 `...`）：第一個參數是 `Literal[value=/[A-Za-z]$/]`，或 `TemplateLiteral` 最後一個 `TemplateElement[tail=true][value.raw=/[A-Za-z]$/]`；以插值結尾的不報。

## 驗證

- [ ] Windows：execa 在 Bun 1.4 下執行 `.cmd` shim（隨 `run.ps1` 一起測）。
