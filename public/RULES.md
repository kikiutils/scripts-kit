## Shell script rules

`<kit>`：下游 `scripts/libs/public/`（git subtree，禁改，修 bash-kit 後同步）；bash-kit 本身 `public/`。

### 結構

- Bash ≥ 4.4（macOS 用 Homebrew bash）。
- Repo 腳本放 `scripts/` 依用途分子目錄；單一平台腳本由路徑或檔名表明平台。Repo 專屬 helper 放 `scripts/libs/*.sh`。封裝模板放 `packaging/`，交付產物放 `dist/`，repo-local cache／工具集中於單一 `.build/`、`.cache/` 或 `.tool/`。
- 路徑由腳本位置推導，不依賴 cwd。
- 執行時取得到 `<kit>` 就 source，不重寫 library 已有功能；取不到的（不一定引入 bash-kit 的範本腳本、遠端主機腳本、POSIX maintainer scripts、checker）才獨立，自訂最小 logging 並註明原因。POSIX `sh` 用 `.`。
- Library 只定義函式、常數、必要狀態，無副作用。

```bash
#!/usr/bin/env bash

set -euo pipefail
shopt -s inherit_errexit

SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SCRIPT_DIR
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
- 不加 `BASH_SOURCE` guard；無參數腳本不做 `--help`；debug 輸出只由 `VERBOSE=1|yes|true` 開啟。

### 執行陷阱

- 在條件式（`if`、`!`、`&&`、`||`）中呼叫的函式內 `set -e` 失效：可失敗步驟顯式 `|| return`。
- `pipefail` 下 `head`、`grep -q` 提早關 pipe 會使上游 SIGPIPE（141）。
- 路徑可能以 `-` 開頭：目標平台都支援才用 `--`，否則加 `./`。
- 解析指令輸出設 `LC_ALL=C`；會在 macOS 跑的程式碼不用 GNU-only 選項。

### 流程

- 預檢只用於分支，或昂貴、不可逆流程開始前集中一次；每個 invariant 只驗一次。不支援的 OS／架構在修改任何東西前退出。
- `|| true` 只用於非致命 cleanup；刻意忽略錯誤須註明原因。
- 最終 foreground 程序 `exec`；管理 child 時轉送 TERM、INT、HUP 並 `wait`。
- EXIT trap 只設一次，cleanup 合併進去。
- 腳本可重複執行：不重複 append、不破壞已完成狀態。
- 需要 root 時入口檢查一次；破壞性操作前確認，預設 no，非互動時只有 `--force` 才執行。

### 檔案

- 刪除含外部輸入或計算結果的路徑前，確認位於預期 root 之下且不是 root 本身。
- 不可 partial update 的產物：同一 filesystem staging 後 `mv` 替換。
- 以 root 寫入使用者可寫位置前，確認實體路徑在預期 root 之下且不經 symlink；系統檔明確設 owner 與 mode。

### 外部內容

- 下載到 `mktemp -d`，驗證後才用：pin 版本並驗上游 SHA-256 或 signature；latest 先解析具體版本再驗。Git branch 記錄實際 commit。
- Archive 解到空目錄，只取預期成員。
- API 回應、檔名、版本字串用於路徑或指令前以嚴格格式驗證；JSON 用 `jq`。

### Secret

- `umask 077`，parent 顯式 `0700`、檔案顯式 `0600`，設好權限才寫入。
- 不經 argv、log、錯誤訊息；用 stdin、fd 或受限檔案。互動輸入用 `read -rs`。
- 不覆蓋既有 signing identity；破壞性重新產生須 warning 並確認。

### 輸出

- 診斷訊息經 log 函式送 stderr；`echo`／`printf` 只用於 stdout 回傳值。
- English sentence case，保留產品官方大小寫；進行中以 `...` 結尾；值前用冒號。

### Checker

- 可機械判定的規則由 `<kit>/lint/check.sh`（shfmt、ShellCheck、ast-grep、`git diff --check`）強制，本文件不重述；修改 shell 後執行。
- 誤報以行內 ignore 註明原因；規則有誤修 bash-kit。
