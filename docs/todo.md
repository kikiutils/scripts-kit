# TODO

- [ ] `kit/src/prompt.ts`：`ConfirmOptions.message` 必須是問句，以型別限制，不寫 lint：lint 看不到經過下游包裝函式（如 linux-configs-and-scripts 的 `resolveYesNo`，5 個名詞片語提問都在那裡）傳入的訊息。
  - 型別：``export type Question = `${string}${'?' | '？'}${string}`;``，`message: Question`；問號不必在句尾，後面可以接說明。
  - 在 linux-configs-and-scripts 的暫存副本以 `tsc` 試過（`resolveYesNo` 也改用 `Question`）：只有 `scripts/system/add-user.ts` 的 `ask` 參數與 `scripts/system/prune-cloud-image.ts` 的問題陣列報錯，因為型別是 `string`；預計前者改用 `Question`、後者加 `as const`，尚未試。
- [ ] `kit/eslint` restricted-syntax（`runtime.mjs`）：`confirm`／`assertConfirmed` 不寫多餘的 `default: true`。
  - selector：`CallExpression[callee.name=/^(?:assertConfirmed|confirm)$/] > ObjectExpression > Property[key.name="default"][value.value=true]`
  - message：`Leave out default: true, which confirm and assertConfirmed already default to; write default only where the answer should start at No.`
  - 量測：linux-configs-and-scripts 改寫前命中 6 處，全都多餘；目前使用 kit 的 repo 皆 0 處。以變數傳入的 `default` 不報。
