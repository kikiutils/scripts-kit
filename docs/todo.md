# TODO

## lint 規則（需自訂規則或等下游實際寫腳本後評估）

- [ ] 路徑與檔案操作改用 `@kikiutils/shared/classes/path` 的 `Path`：禁止從 `node:fs`、`node:fs/promises`、`node:path` 匯入 `Path` 已提供的成員（selector 依 `ImportSpecifier` 名稱，白名單只留 `Path` 沒有的，如 `mkdtemp`、`constants`）。
- [ ] 入口檔：只讀 `options`、`processedArgs` 的 `if (…) throw` 要在 `assertRoot()` 之前（參數錯誤先報，不必先 sudo），檢查頂層 `assertRoot()` 之後、test 只引用這兩者的 `IfStatement > ThrowStatement`。
- [ ] 建檔、建目錄指定的權限會被 umask 遮罩：root 的 umask 為 077 時，`mkdir({ mode })`、`writeFile(data, { mode })` 得到的權限比指定的嚴，`mkdir({ recursive: true })` 建出的上層目錄也只看 umask。lcas 曾因此把 `/etc/opendkim` 建成 0700，OpenDKIM 降權後讀不到金鑰，reload 失敗、郵件未簽章就送出（daa85e1）。selector：`CallExpression[callee.property.name=/^(?:appendFile|mkdir|open|writeFile)$/] > ObjectExpression > Property[key.name=/^(?:mode|recursive)$/]`，`node:fs` 的同名函式另以 `callee.name` 比對。訊息：mode 會被 umask 遮罩，建立後逐一 chmod（`mkdir` 回傳第一個新建的目錄）。現況：lcas 命中 `scripts/libs/fs.ts` 的 `makeDirectory` 與 `replaceFile`（helper 本身，之後已 chmod，需 disable 註解），以及 `scripts/issue/acme-cert/index.ts` 的 `certDir.mkdir({ recursive: true })`（只 chmod 最末層）。`@kikiutils/shared` 24.1.0 起 `Path` 提供 `makeDirectory`、`replaceFile`，訊息指向它們；lcas 改用後只剩 acme-cert 一處。
- [ ] lint-shell 加開 shellcheck 的選用檢查：`-o require-variable-braces,require-double-brackets,quote-safe-variables,avoid-nullary-conditions,deprecate-which,check-unassigned-uppercase`。`check-unassigned-uppercase` 能抓到 lcas 65b3a9d 修掉的錯：`bootstrap/ubuntu/setup.sh` 引用從未賦值的 `SCRIPTS_REPO_DIR`，在 `set -u` 下中止（預設檢查不報大寫變數）；其餘對應 lcas 曾整批改過的寫法（e136dd2 把 `$var` 改成 `${var}`，舊 Bash 規範要求 `[[ ]]`）。現況：lcas 與 scripts-kit 的 `.sh` 皆 0 處。不含 `add-default-case`（kit 的 `run.sh` 4 處）、`check-extra-masked-returns` 與 `check-set-e-suppressed`（lcas 共 12 處，多為已用 `|| return` 處理的刻意寫法）。
- [ ] CLI 文字不用 Markdown 反引號（終端機不轉譯，指令直接寫）：`:matches(NewExpression[callee.name=/Error$/], CallExpression[callee.object.name="logger"], CallExpression[callee.property.name=/^(?:argument|description|option|requiredOption)$/]) :matches(Literal[value=/`/], TemplateElement[value.cooked=/`/])`。lcas 在 9fec081、283bb37 整批改過，現況 0 處。

### `kit/RULES.md` 中可改由 lint 檢查的規範（做完就從 RULES 刪掉該條）

- [ ] execa 綁定實例的命名：`VariableDeclarator[init.type="CallExpression"][init.callee.name=/^(?:execa|run)/][init.arguments.length=1][init.arguments.0.type="ObjectExpression"]:not([id.name=/^(?:execa|run)/])`。訊息：以 `execa` 或 `run` 開頭命名，template 的檢查才認得。
- [ ] 不自行提權：禁止以 `sudo` 為指令，`TaggedTemplateExpression > TemplateLiteral > TemplateElement[value.raw=/^\s*sudo\b/]` 與 `CallExpression[arguments.0.value="sudo"]`。訊息：需要 root 時報錯並說明，由使用者以 sudo 執行整支腳本。
- [ ] kit 已提供的不另寫：在 kit 以外禁止重寫 helper 的特徵寫法，訊息指向對應模組。`execa({ stdio: 'inherit' })` 指向 `run`；`execa` 選項含 `env.LC_ALL` 指向 `execaParsed`；字串 `/etc/os-release` 指向 `readSupportedOsRelease`；template 中的 `apt-get update` 指向 `updateAptIndex`，取代現有的 `--error-on=any` 檢查。`process.getuid`、`Bun.which` 只比對「不符就 throw」的守衛句（`IfStatement > ThrowStatement`），各指向 `assertRoot`、`requireCommand`；條件分支裡的用法是正當的。kit 自己的 `kit/src` 不套用，需從 `createScriptsConfigs` 拆出或以 `ignores` 排除。lcas 改用 kit 模組之前，命中的多半是它自己的本地副本，屆時再量測。
- [ ] async action 要用 `parseAsync`：`.parse()` 不等待 async 的 `.action()`，錯誤變成未處理的 rejection。在 `entry-command` 中，檔內有 `.action(async …)` 時，`.parse()` 改報要用 `await .parseAsync()`。
- [ ] axios 設 `validateStatus: null` 後要檢查 `status`：自訂規則，請求結果須以解構或成員存取讀取 `status`，只取 `data` 的報錯。

### 已從 `kit/RULES.md` 移除的風格規範（純格式，要跨 repo 一致時才做成 lint）

- [ ] 共用路徑的匯入形式：來源以 `constants/paths` 結尾的 `ImportDeclaration` 必須是 `import * as paths`（`:not(:has(ImportNamespaceSpecifier[local.name="paths"]))`）。
- [ ] `.opts()` 的結果不解構，存成 `options`：`VariableDeclarator[id.type="ObjectPattern"] > CallExpression[callee.property.name="opts"]`。
- [ ] `Command` 的鏈式呼叫一行一個：`style/newline-per-chained-call`，只套用在入口檔。
- [ ] `logger` 與 `Error` 的訊息，以及 `validate*` 函式、`validate:` callback 回傳的字串，以字母結尾時要加句號（進行中的用 `...`）；validator 訊息另要求大寫開頭（lcas 的 `ssh.ts`、`mail-relay.ts`、`libs/prompt.ts` 曾為小寫或缺句號）：第一個參數是 `Literal[value=/[A-Za-z]$/]`，或 `TemplateLiteral` 最後一個 `TemplateElement[tail=true][value.raw=/[A-Za-z]$/]`；以插值結尾的不報。

## 驗證

- [ ] Windows：execa 在 Bun 1.4 下執行 `.cmd` shim（隨 `run.ps1` 一起測）。
