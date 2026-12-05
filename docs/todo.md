# TODO

## lint 規則（需自訂規則或等下游實際寫腳本後評估）

- [ ] 入口檔禁止 shebang：hashbang 是註解，`no-restricted-syntax` 選不到，需自訂規則。
- [ ] 入口檔開頭必須有 `// Usage:` 註解：需自訂規則檢查第一個註解。
- [ ] 入口檔（`scripts/<name>.ts`）不可被 import：`no-restricted-imports` 的相對路徑 regex 依目錄深度判斷會誤報（`scripts/libs/` 內的同層 import），需自訂規則解析實際路徑。
- [ ] lib 檔（`scripts/libs/**`、`kit/src/**`）頂層只允許 import／export／宣告：需自訂規則。
- [ ] 輸出方式：`console.log`（base 已允許）或 `@kikiutils/shared` 的 logger，等下游寫幾支腳本後決定是否限制。
- [ ] 不限於 scripts 的規則（execa `shell: true`、允許 execa 的 `e18e/ban-dependencies` 例外）是否搬到 `@kikiutils/eslint-config`。

## 驗證

- [ ] Windows：execa 在 Bun 1.4 下執行 `.cmd` shim（隨 `run.ps1` 一起測）。
