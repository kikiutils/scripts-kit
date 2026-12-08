# TODO

## 已從 `kit/RULES.md` 移除的風格規範（純格式，要跨 repo 一致時才做成 lint）

- [ ] `.opts()` 的結果不解構，存成 `options`：`VariableDeclarator[id.type="ObjectPattern"] > CallExpression[callee.property.name="opts"]`。
- [ ] `Command` 的鏈式呼叫一行一個：`style/newline-per-chained-call`，只套用在入口檔。
- [ ] `logger` 與 `Error` 的訊息，以及 `validate*` 函式、`validate:` callback 回傳的字串，以字母結尾時要加句號（進行中的用 `...`）；validator 訊息另要求大寫開頭：第一個參數是 `Literal[value=/[A-Za-z]$/]`，或 `TemplateLiteral` 最後一個 `TemplateElement[tail=true][value.raw=/[A-Za-z]$/]`；以插值結尾的不報。

## Windows

- [ ] RULES 列為支援、`kit/run.sh` 也指向 `run.ps1`，但 `run.ps1` 不存在：寫 `run.ps1` 並驗證 execa 在 Bun 1.4 下執行 `.cmd` shim，或決定不支援，移除 RULES 與 `run.sh` 的 Windows 說明。
