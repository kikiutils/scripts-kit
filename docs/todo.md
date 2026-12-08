# TODO

## `kit/RULES.md` 中可改由 lint 檢查的規範（做完就從 RULES 刪掉該條）

- [ ] kit 已提供的不另寫：在 kit 以外禁止重寫 helper 的特徵寫法，訊息指向對應模組。`execa({ stdio: 'inherit' })` 指向 `run`；`execa` 選項含 `env.LC_ALL` 指向 `execaParsed`；字串 `/etc/os-release` 指向 `readSupportedOsRelease`；`process.getuid`、`Bun.which` 只比對「不符就 throw」的守衛句（`IfStatement > ThrowStatement`），各指向 `assertRoot`、`requireCommand`；條件分支裡的用法是正當的。kit 自己的 `kit/src` 不套用，需從 `createScriptsConfigs` 拆出或以 `ignores` 排除。lcas 改用 kit 模組之前，命中的多半是它自己的本地副本，屆時再量測。
- [ ] 共用路徑的匯入形式：來源以 `constants/paths` 結尾的 `ImportDeclaration` 必須是 `import * as paths`（`:not(:has(ImportNamespaceSpecifier[local.name="paths"]))`）。

## 已從 `kit/RULES.md` 移除的風格規範（純格式，要跨 repo 一致時才做成 lint）

- [ ] `.opts()` 的結果不解構，存成 `options`：`VariableDeclarator[id.type="ObjectPattern"] > CallExpression[callee.property.name="opts"]`。
- [ ] `Command` 的鏈式呼叫一行一個：`style/newline-per-chained-call`，只套用在入口檔。
- [ ] `logger` 與 `Error` 的訊息，以及 `validate*` 函式、`validate:` callback 回傳的字串，以字母結尾時要加句號（進行中的用 `...`）；validator 訊息另要求大寫開頭（lcas 的 `ssh.ts`、`mail-relay.ts`、`libs/prompt.ts` 曾為小寫或缺句號）：第一個參數是 `Literal[value=/[A-Za-z]$/]`，或 `TemplateLiteral` 最後一個 `TemplateElement[tail=true][value.raw=/[A-Za-z]$/]`；以插值結尾的不報。

## Windows

- [ ] RULES 列為支援、`kit/run.sh` 也指向 `run.ps1`，但 `run.ps1` 不存在：寫 `run.ps1` 並驗證 execa 在 Bun 1.4 下執行 `.cmd` shim，或決定不支援，移除 RULES 與 `run.sh` 的 Windows 說明。
