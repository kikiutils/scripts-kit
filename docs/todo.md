# TODO

## lint 規則（需自訂規則或等下游實際寫腳本後評估）

- [ ] 入口檔禁止 shebang：`#!/usr/bin/env bun` 讓人直接 `./x.ts` 執行，用的是 PATH 上的 Bun 而非 `run.sh` 固定的版本。hashbang 是註解，`no-restricted-syntax` 選不到，需自訂規則。
- [ ] 入口檔開頭必須有 `// Usage:` 註解：寫出完整執行方式（是否需要 `sudo`、經 `run.sh`、參數），這些從程式碼看不出來。需自訂規則檢查第一個註解。
- [ ] 入口檔（`scripts/<name>.ts`）不可被 import：`no-restricted-imports` 的相對路徑 regex 依目錄深度判斷會誤報（`scripts/libs/` 內的同層 import），需自訂規則解析實際路徑。
- [ ] 路徑與檔案操作改用 `@kikiutils/shared/classes/path` 的 `Path`：禁止從 `node:fs`、`node:fs/promises`、`node:path` 匯入 `Path` 已提供的成員（selector 依 `ImportSpecifier` 名稱，白名單只留 `Path` 沒有的，如 `mkdtemp`、`constants`）。
- [ ] execa template 寫法（``run`apt-get update` ``）不經過現有以陣列為準的 selector，補兩條 `no-restricted-syntax`：
  - `apt-get update` 缺 `--error-on=any`：`TaggedTemplateExpression > TemplateLiteral > TemplateElement[value.raw=/apt-get\s+update(?![^\n]*--error-on=any)/]`，訊息同現有 apt-get 規則。
  - 字面文字含引號：`TaggedTemplateExpression[tag.name=/^(?:execa|execaParsed|run)$/] > TemplateLiteral > TemplateElement[value.raw=/["']/]`（另需涵蓋 `execa({...})` 形式的 tag），訊息：execa template 不解讀引號，含空白的值用 `${...}` 插值。
- [ ] 入口檔頂層順序（`kit/RULES.md`「入口檔」）：`no-restricted-syntax` 可先擋最常見的一種：`Program > ExpressionStatement ~ FunctionDeclaration`（執行語句之後又宣告 function），訊息：function 宣告放在執行語句之前；沒有參數的入口檔在 function 前有 `new Command()….parse();`，selector 要排除它。type、常數與 CLI 定義的相對順序需自訂規則。
- [ ] 入口檔必須以 commander 解析參數：禁止從 `node:util` 匯入 `parseArgs`（`no-restricted-imports`）與讀取 `process.argv`（`MemberExpression[object.name="process"][property.name="argv"]`）；「每支入口檔都有 `new Command()`」需自訂規則（`Program` 內找不到 `NewExpression[callee.name="Command"]` 時報錯）。訊息：以 `@commander-js/extra-typings` 的 `Command` 解析，`--help` 才不會執行腳本。
- [ ] `commander`、`@commander-js/extra-typings` 加進 `kit/package.json` 的 dependencies，下游不必各自安裝；加入前「入口檔」的 CLI 規範要下游自行安裝這兩個套件。
- [ ] 入口檔檔頭只能有一行 `// Usage:` 註解，說明寫在 `.description()`：併入上面檢查第一個註解的自訂規則（`// Usage:` 之後、第一個 import 之前不可再有註解）。
- [ ] 模組層級 `Path` 常數的命名（檔案 `…Path`、目錄 `…Dir`）：`Program > VariableDeclaration > VariableDeclarator[init.type="NewExpression"][init.callee.name="Path"]:not([id.name=/(?:Path|Dir)$/])` 可擋 `new Path(...)` 直接初始化的；經 `.join()` 等方法取得的需型別感知的自訂規則。
- [ ] `fetch` 的回應必須先檢查 `response.ok` 再讀 body：需型別感知的自訂規則，等出現第二個漏檢案例再評估。

## 驗證

- [ ] Windows：execa 在 Bun 1.4 下執行 `.cmd` shim（隨 `run.ps1` 一起測）。
