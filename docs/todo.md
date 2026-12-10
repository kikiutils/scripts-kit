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
