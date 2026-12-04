## Shell script rules

`<kit>`：下游 `scripts/libs/public/`（git subtree，禁改，修 bash-kit 後同步）；bash-kit 本身 `public/`。

### 結構

- Bash ≥ 5.1（Ubuntu 22.04、Debian 11、RHEL 9 以上；macOS 用 Homebrew bash）。
- 腳本放 `scripts/<用途>/`，單一平台由路徑或檔名表明；repo helper 放 `scripts/libs/*.sh`；封裝模板 `packaging/`，產物 `dist/`，cache／工具集中於單一 `.build/`、`.cache/` 或 `.tool/`。
- 執行時取得到 `<kit>` 就 source，不重寫其功能；取不到才獨立（自訂最小 logging，註明原因）。POSIX `sh` 用 `.`。

```bash
#!/usr/bin/env bash

set -euo pipefail
shopt -s inherit_errexit

script_parent="${BASH_SOURCE[0]%"${BASH_SOURCE[0]##*/}"}"
SCRIPT_DIR="$(CDPATH='' cd -P -- "${script_parent:-.}" && pwd && printf .)"
readonly SCRIPT_DIR="${SCRIPT_DIR%$'\n.'}"
unset script_parent
source "${SCRIPT_DIR}/libs/public/common.sh"

# Constants/Variables
readonly EXAMPLE_VALUE='example'

# Functions
helper() {
    :
}

# Run
main() {
    helper
}

main "$@"
```

- 省略空 section；需 local trap 或環境隔離時用 `main() ( ... )`。
- 無參數腳本不做 `--help`；debug 輸出只由 `VERBOSE=1|yes|true` 開啟。

### 執行陷阱

- 在條件式（`if`、`!`、`&&`、`||`）中呼叫的函式內 `set -e` 失效：可失敗步驟顯式 `|| return`。
- 路徑可能以 `-` 開頭：目標平台都支援才用 `--`，否則加 `./`。
- 可失敗指令不放 process substitution（`< <(cmd)`，失敗被忽略）：先寫入 `mktemp` 檔或賦值。
- 解析指令輸出設 `LC_ALL=C`。

### 流程

- 預檢只用於分支，或昂貴、不可逆流程前集中一次；invariant 只驗一次。不支援的 OS／架構在修改前退出。
- 最終 foreground 程序 `exec`；管理 child 時轉送 TERM、INT、HUP。
- Cleanup 以 `bk_cleanup_add_*` 註冊（`bk_mktemp_*` 自動註冊），`main` 開頭 `trap bk_cleanup_run EXIT`；獨立腳本合併進單一 EXIT trap，重設時含全部資源。
- 可重複執行：不重複 append、不破壞已完成狀態。
- 需要 root 時入口檢查一次；破壞性操作前確認，預設 no，非互動時只有 `--force` 才執行。

### 檔案

- 不可 partial update 的產物：同一 filesystem staging 後 `mv` 替換。
- 以 root 寫入使用者指定的路徑前，確認實體路徑在預期 root 下且不經 symlink；系統檔明確設 owner 與 mode。
- `bk_require_under` 只檢查當下狀態，擋不住檢查後被換掉的路徑：其他使用者可寫的位置不以 root 寫入。

### 外部內容

- 下載到 `mktemp -d`，驗證後才用：pin 版本，或先把 latest 解析成具體版本，再驗上游 SHA-256 或 signature。Git branch 記錄實際 commit。
- Archive 解到空目錄，只取預期成員。
- API 回應、檔名、版本字串用於路徑或指令前以嚴格格式驗證。

### Secret

- `umask 077`；parent `0700`、檔案 `0600`，設好權限才寫入。
- 不覆蓋既有 signing identity；破壞性重新產生須 warning 並確認。

### 輸出

- `echo`／`printf` 只用於 stdout 回傳值。
- Log：English sentence case，保留產品官方大小寫；進行中以 `...` 結尾；值前用冒號。

### Checker

- 修改 shell 後執行 `<kit>/lint/check.sh`；它強制的規則本文件不重述。
- 誤報：上一行 `# ast-grep-ignore: <rule-id>`，原因寫在其上；規則有誤修 bash-kit。
