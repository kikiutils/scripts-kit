# scripts 規範

適用於導入 kit 的 repo 的 `scripts/`。頂層的簡單腳本（docker entrypoint、`modify-files-permissions.sh` 等）不強制。

## 語言分工

- 有邏輯的腳本用 TypeScript，以 `scripts/kit/run.sh scripts/<name>.ts` 執行。
- Bash 只用於：Bun 可用前的前置作業、放到 `/etc` 等系統位置的檔案、薄的外部指令串接。出現分支、迴圈、解析或錯誤處理就改用 TS。

## 平台

- Windows 10 19045+、Ubuntu 24.04+、Debian 12+（PVE 8+）、macOS。不支援 Alpine 等其他系統。
- macOS 執行 Bash 腳本需要 Homebrew 的 Bash（≥ 4.4）。`kit/run.sh` 是 POSIX sh，不需要。

## Bash 開頭

```bash
#!/usr/bin/env bash

set -euo pipefail
shopt -s inherit_errexit

SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"
```

接收使用者路徑參數的腳本不 `cd`，改用 `"${SCRIPT_DIR}/..."` 組路徑。

## 安全

- 腳本內不自行提權；需要 root 時直接報錯並說明。例外：`kit/run.sh` 以 `sudo apt-get` 安裝缺少的 curl、unzip。
