# TODO

- [ ] `kit/eslint` 新自訂規則 `update-text-file.mjs`（加入 `scripts-kit/scripts`）：讀檔後改寫同一檔改用 `files` 的 `updateTextFile`（內容沒變不寫、保留權限與擁有者）。
  - 偵測：`const v = await X.readFile('utf8')`，以 scope references 追蹤 v 及由 v 衍生的 const；同函式內 `X.replaceFile(arg)` 的 arg 引用到它們且 X 原始碼文字相同 → 回報。`JSON.parse` 包住的讀取不算。
  - message：`Edit a text file with updateTextFile from @kikiutils/scripts-kit/files, which writes only when the text changed and keeps the file's mode and owner.`
  - 誤報風險中等，先寫測試。讀與寫在不同時機計算者（如先算計畫後寫入）以 `eslint-disable` 註明。
