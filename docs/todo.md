# TODO

## lint 規則（需自訂規則或等下游實際寫腳本後評估）

- [ ] 路徑與檔案操作改用 `@kikiutils/shared/classes/path` 的 `Path`：禁止從 `node:fs`、`node:fs/promises`、`node:path` 匯入 `Path` 已提供的成員（selector 依 `ImportSpecifier` 名稱，白名單只留 `Path` 沒有的，如 `mkdtemp`、`constants`）。
- [ ] 入口檔頂層順序（`kit/RULES.md`「入口檔」）：「執行語句之後不可再宣告 function」已由 lint 檢查；type、常數與 CLI 定義的相對順序需自訂規則（以 `await` 初始化的常數與執行語句難以區分，先觀察下游實際寫法）。
- [ ] 模組層級 `Path` 常數的命名（檔案 `…Path`、目錄 `…Dir`）：`new Path(...)` 直接初始化的已由 lint 檢查；經 `.join()` 等方法取得的需型別感知的自訂規則。

## 驗證

- [ ] Windows：execa 在 Bun 1.4 下執行 `.cmd` shim（隨 `run.ps1` 一起測）。
