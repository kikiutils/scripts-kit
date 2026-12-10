# TODO

- [ ] `kit/eslint` restricted-syntax（`runtime.mjs`，`scripts/**/*.ts`）：統一取得檔案位置的寫法。本模組位置只用 `import.meta.dir`／`import.meta.path`，入口腳本路徑只用 `Bun.main`（例如模組內要知道是哪個入口在跑）。
  - selector：`Identifier[name=/^__(?:dirname|filename)$/]`、`MemberExpression[object.type="MetaProperty"][property.name=/^(?:dirname|filename|url)$/]`、`ImportSpecifier[imported.name="fileURLToPath"]`
  - message：`Use import.meta.dir or import.meta.path for this module's location, and Bun.main for the entry script's path.`
  - `process.argv`／`Bun.argv` 已由 `entry.mjs` 擋下；`import.meta.main` 已有規則。`eslint.config.mjs`（Node 執行）不在範圍內。
- [ ] `kit/eslint` restricted-syntax（`execution.mjs`）：指令導向 kit 函式。和既有的 `apt-get update`／`install`／`purge` 規則同一做法：template 第一段以指令開頭，任一靜態段含子命令就回報。
  - `systemctl show --property`／`is-active`／`is-enabled`／`list-units`／`mask` → `linux/systemd` 的 `getUnitProperty`／`isUnitActive`／`isUnitEnabled`／`listUnits`／`maskUnits`
  - `dpkg-query`、`apt-cache policy` → `linux/apt` 的 `listInstalledPackages`／`isPackageInstalled`／`isPackageOwnedPath`／`hasAptCandidate`
  - `debconf-set-selections` → `setDebconfSelections`；`systemd-sysctl` → `applySysctl`；`systemd-detect-virt --container` → `isContainer`
  - `getent passwd|group` → `linux/users` 的 `getPasswdEntry`／`getGroupEntry`／`listPasswdEntries`
  - `tar -x`／`--extract` → `files` 的 `extractTar`／`replaceDirectoryFromArchive`
  - `cargo binstall`、`cargo install` → `cargo` 的 `installCargoTools`
  - 例外：kit 自身的包裝以 `eslint-disable-next-line` 註明，同 `updateAptIndex`。
- [ ] `kit/eslint` 規則 `execa`：以型別判斷的 execa 綁定選項導向 `exec`。`execa({ stdio: 'inherit' })` → `runInherited`；`env` 含 `LC_ALL`／`LANGUAGE` → `runParsed`。只看只有這些選項的綁定，帶 `cwd`、`input` 等其他選項的不報。
- [ ] `kit/eslint` restricted-syntax（`runtime.mjs`）：輪詢迴圈改用 `waitUntil`（`wait`）。迴圈（`for`／`while`）的本體 await `sleep`（`node:timers/promises` 的 `setTimeout`）或 `Bun.sleep`。
- [ ] `kit/eslint` restricted-syntax（`runtime.mjs`）：`node:net` 的 `connect`／`createConnection` → `canConnect`（`net`）。scripts 裡只會拿來探測連接埠。
- [ ] `kit/eslint` 規則 `path-names` 或 restricted-syntax：`new Path(import.meta.dir, '..', ...)` 這種從自己往上找專案根目錄或 `scripts/` 的寫法 → `constants/paths` 的 `projectDir`／`scriptsDir`。模組內往下找自己旁邊的檔案（不含 `'..'`）不在範圍內。
- [ ] `kit/eslint` restricted-syntax：讀→改→比對→寫回的寫法 → `updateTextFile`（`files`）。selector 方向：`IfStatement[test.operator="!=="]` 的 consequent 只呼叫 `replaceFile`，且 `test` 一側是 `readFile` 的結果；先確認下游誤報量再決定要不要做。
