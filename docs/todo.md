# TODO

- [ ] `kit/eslint` restricted-syntax（`runtime.mjs`）：`await p.exists() ? … p.readFile(…)` 改用 `readFileIfExists`，消除檢查與讀取之間的競態。
  - selector：`ConditionalExpression[test.argument.callee.property.name="exists"] CallExpression[callee.property.name="readFile"]`
  - message：`Read with Path#readFileIfExists, which returns undefined for a missing file; checking exists first races with its removal.`
  - esquery 無法確認兩邊是同一物件；`if (!await p.exists()) return; … readFile` 形式抓不到。
- [ ] `kit/eslint` restricted-syntax（`execution.mjs`）：既有 apt install/purge 規則漏掉 `remove`、`autoremove` 與 `remove --purge`（`--purge` 前是 `-` 不是空白）。TemplateElement regex 改為 `/(?:^|\s)(?:auto-?remove|install|purge|remove|--purge)(?:\s|$)/`，message 補上 remove/autoremove。
- [ ] `kit/eslint` restricted-syntax（`runtime.mjs`）：`if (!process.stdin.isTTY) throw …` 改用 `prompt` 的 `assertInteractive`（訊息一致、支援 `--yes`）。
  - selector：`IfStatement[test.operator="!"][test.argument.object.object.name="process"][test.argument.object.property.name="stdin"][test.argument.property.name="isTTY"]:matches([consequent.type="ThrowStatement"], [consequent.body.0.type="ThrowStatement"])`
  - message：`Call assertInteractive(hint, yes) from @kikiutils/scripts-kit/prompt, so every script stops the same way before asking without a terminal.`
  - 只報丟錯形式；return 或分支用法不報。`prompt.ts` 的 `assertInteractive` 本身以 `eslint-disable-next-line` 註明。
- [ ] `kit/eslint` 新自訂規則 `update-text-file.mjs`（加入 `scripts-kit/scripts`）：讀檔後改寫同一檔改用 `files` 的 `updateTextFile`（內容沒變不寫、保留權限與擁有者）。
  - 偵測：`const v = await X.readFile('utf8')`，以 scope references 追蹤 v 及由 v 衍生的 const；同函式內 `X.replaceFile(arg)` 的 arg 引用到它們且 X 原始碼文字相同 → 回報。`JSON.parse` 包住的讀取不算。
  - message：`Edit a text file with updateTextFile from @kikiutils/scripts-kit/files, which writes only when the text changed and keeps the file's mode and owner.`
  - 誤報風險中等，先寫測試。讀與寫在不同時機計算者（如先算計畫後寫入）以 `eslint-disable` 註明。
- [ ] `kit/eslint` restricted-syntax（`runtime.mjs`）：不直接從 `@inquirer/prompts` 匯入 `confirm`／`password`，改用 `prompt` 的 `confirm`／`assertConfirmed`／`resolveValue({ secret: true })`（支援 `--yes` 與環境變數，無終端先停）。
  - selector：`ImportDeclaration[source.value="@inquirer/prompts"]:has(> ImportSpecifier[imported.name=/^(?:confirm|password)$/])`
  - message：`Ask with confirm or assertConfirmed, and read secrets with resolveValue({ secret: true }), from @kikiutils/scripts-kit/prompt; they take --yes and the environment and stop before asking without a terminal.`
  - `input`／`select` 不報（kit 無對應）。`kit/src/prompt.ts` 的 wrapper 匯入以 `eslint-disable-next-line` 註明。
