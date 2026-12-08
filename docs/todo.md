# TODO

## lint 規則（需自訂規則或等下游實際寫腳本後評估）

- [ ] 路徑與檔案操作改用 `@kikiutils/shared/classes/path` 的 `Path`：禁止從 `node:fs`、`node:fs/promises`、`node:path` 匯入 `Path` 已提供的成員（selector 依 `ImportSpecifier` 名稱，白名單只留 `Path` 沒有的，如 `mkdtemp`、`constants`）。
- [ ] 入口檔頂層順序（`kit/RULES.md`「入口檔」）：「執行語句之後不可再宣告 function」已由 lint 檢查；type、常數與 CLI 定義的相對順序需自訂規則（以 `await` 初始化的常數與執行語句難以區分，先觀察下游實際寫法）。另兩項較易檢查：CLI 定義（頂層 `new Command()…` 宣告或 `.parse()` 敘述）前要空一行，可用 `style/padding-line-between-statements` 或自訂規則（lcas 曾有 4 個入口檔漏空行）；只讀 `options`、`processedArgs` 的 `if (…) throw` 要在 `assertRoot()` 之前（參數錯誤先報，不必先 sudo），檢查頂層 `assertRoot()` 之後、test 只引用這兩者的 `IfStatement > ThrowStatement`。
- [ ] 模組層級 `Path` 常數的命名（檔案 `…Path`、目錄 `…Dir`）：`new Path(...)` 直接初始化的已由 lint 檢查；經 `.join()` 等方法取得的需型別感知的自訂規則。
- [ ] 建檔、建目錄指定的權限會被 umask 遮罩：root 的 umask 為 077 時，`mkdir({ mode })`、`writeFile(data, { mode })` 得到的權限比指定的嚴，`mkdir({ recursive: true })` 建出的上層目錄也只看 umask。lcas 曾因此把 `/etc/opendkim` 建成 0700，OpenDKIM 降權後讀不到金鑰，reload 失敗、郵件未簽章就送出（daa85e1）。selector：`CallExpression[callee.property.name=/^(?:appendFile|mkdir|open|writeFile)$/] > ObjectExpression > Property[key.name=/^(?:mode|recursive)$/]`，`node:fs` 的同名函式另以 `callee.name` 比對。訊息：mode 會被 umask 遮罩，建立後逐一 chmod（`mkdir` 回傳第一個新建的目錄）。現況：lcas 命中 `scripts/libs/fs.ts` 的 `makeDirectory` 與 `replaceFile`（helper 本身，之後已 chmod，需 disable 註解），以及 `scripts/issue/acme-cert/index.ts` 的 `certDir.mkdir({ recursive: true })`（只 chmod 最末層）。若把這兩個 helper 移進 kit，訊息可直接指向它們。
- [ ] 不從 `HOME` 取家目錄：`ImportDeclaration[source.value=/^(?:node:)?os$/] > ImportSpecifier[imported.name="homedir"]`、`MemberExpression[property.name="homedir"]:not([object.type="CallExpression"])`、`MemberExpression[property.name="HOME"]:matches([object.object.name="process"], [object.object.name="Bun"])[object.property.name="env"]`。訊息：以 sudo 執行時 HOME 可能仍是呼叫者的（`sudo -E`、`--preserve-env`），改用 `os.userInfo().homedir`（依 uid 查 passwd）或寫死目標帳號的家目錄。lcas 的 `install/acme.ts` 曾用 `homedir()`，acme.sh 裝進呼叫者的家目錄、排程卻寫進 root 的 crontab，`acme-cert` 找不到它（a99c102）。現況 lcas 0 處。
- [ ] execa 只用 template 語法：`CallExpression:matches([callee.name=/^(?:execa|run)/], [callee.callee.name=/^(?:execa|run)/])[arguments.1.type="ArrayExpression"]`。訊息：以 template 呼叫，引號檢查只看得到 template。以第二個參數是陣列判斷，是為了避開同樣以 `run` 開頭的一般函式（lcas 的 `runScript`）。lcas 在 aa65f03 已全部改成 template，現況 0 處；做了之後 apt-get 檢查的陣列版 selector 可刪。
- [ ] lint-shell 加開 shellcheck 的選用檢查：`-o require-variable-braces,require-double-brackets,quote-safe-variables,avoid-nullary-conditions,deprecate-which,check-unassigned-uppercase`。`check-unassigned-uppercase` 能抓到 lcas 65b3a9d 修掉的錯：`bootstrap/ubuntu/setup.sh` 引用從未賦值的 `SCRIPTS_REPO_DIR`，在 `set -u` 下中止（預設檢查不報大寫變數）；其餘對應 lcas 曾整批改過的寫法（e136dd2 把 `$var` 改成 `${var}`，舊 Bash 規範要求 `[[ ]]`）。現況：lcas 與 scripts-kit 的 `.sh` 皆 0 處。不含 `add-default-case`（kit 的 `run.sh` 4 處）、`check-extra-masked-returns` 與 `check-set-e-suppressed`（lcas 共 12 處，多為已用 `|| return` 處理的刻意寫法）。
- [ ] CLI 文字不用 Markdown 反引號、選項寫成「pass --flag」：`:matches(NewExpression[callee.name=/Error$/], CallExpression[callee.object.name="logger"], CallExpression[callee.property.name=/^(?:argument|description|option|requiredOption)$/]) :matches(Literal[value=/`|\buse --[a-z]/i], TemplateElement[value.cooked=/`|\buse --[a-z]/i])`。訊息：終端機不轉譯反引號，指令直接寫；選項用 pass 而非 use。lcas 在 9fec081、283bb37 整批改過，現況 0 處；套在 283bb37 之前的 `install/ufw-docker.ts`、`install/docker.ts` 各報 2 處。
- [ ] 註解不手動換行：一段寫成一行，連續兩行註解且前一行不以 `.:;!?` 結尾、不是 URL 或 `Usage:` 時報（ESLint 自訂規則檢查 `Line` comment，lint-shell 以同條件檢查 `#` 註解）。lcas 原本按 120 欄換行，8f8496c 改為不換行並整批合併。現況：lcas 0 處；kit 本身（`run.sh`、`update.sh`、`eslint/` 下）至少 6 處、eslint-config 也有，要先決定是否跨 repo 採用。`conf/` 下的設定檔兩種檢查都不涵蓋。

### `kit/RULES.md` 中可改由 lint 檢查的規範（做完就從 RULES 刪掉該條）

- [ ] execa 綁定實例的命名：`VariableDeclarator[init.type="CallExpression"][init.callee.name=/^(?:execa|run)/][init.arguments.length=1][init.arguments.0.type="ObjectExpression"]:not([id.name=/^(?:execa|run)/])`。訊息：以 `execa` 或 `run` 開頭命名，template 的檢查才認得。現況：`scripts/publish.ts` 的 `git` 會被報，要一併改名。
- [ ] 不自行提權：禁止以 `sudo` 為指令，`TaggedTemplateExpression > TemplateLiteral > TemplateElement[value.raw=/^\s*sudo\b/]` 與 `CallExpression[arguments.0.value="sudo"]`。訊息：需要 root 時報錯並說明，由使用者以 sudo 執行整支腳本。
- [ ] 共用路徑的匯入形式：來源以 `constants/paths` 結尾的 `ImportDeclaration` 必須是 `import * as paths`（`:not(:has(ImportNamespaceSpecifier[local.name="paths"]))`）。

### 已從 `kit/RULES.md` 移除的風格規範（純格式，要跨 repo 一致時才做成 lint）

- [ ] `.opts()` 的結果不解構，存成 `options`：`VariableDeclarator[id.type="ObjectPattern"] > CallExpression[callee.property.name="opts"]`。
- [ ] `Command` 的鏈式呼叫一行一個：`style/newline-per-chained-call`，只套用在入口檔。
- [ ] 只有一個 `throw` 的守衛句寫成一行：`IfStatement[alternate=null] > BlockStatement[body.length=1] > ThrowStatement`。訊息很長時一行會過寬，lcas 目前有 2 處是多行寫法。
- [ ] `logger` 與 `Error` 的訊息，以及 `validate*` 函式、`validate:` callback 回傳的字串，以字母結尾時要加句號（進行中的用 `...`）；validator 訊息另要求大寫開頭（lcas 的 `ssh.ts`、`mail-relay.ts`、`libs/prompt.ts` 曾為小寫或缺句號）：第一個參數是 `Literal[value=/[A-Za-z]$/]`，或 `TemplateLiteral` 最後一個 `TemplateElement[tail=true][value.raw=/[A-Za-z]$/]`；以插值結尾的不報。

## 驗證

- [ ] Windows：execa 在 Bun 1.4 下執行 `.cmd` shim（隨 `run.ps1` 一起測）。
