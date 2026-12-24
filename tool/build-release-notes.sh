#!/bin/sh
# 生成 Release 说明：
# - 顶部提示当前 APK 使用 debug 签名（未使用正式发布签名），需对照 .sha256 校验；
# - 中英文 CHANGELOG 的对应版本段落分别放进可折叠的 <details> 区块。
# 用法: sh tool/build-release-notes.sh <tag>
set -eu

TAG="${1:-}"
if [ -z "$TAG" ]; then
    echo "usage: $0 <tag>" >&2
    exit 2
fi

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)

ZH=$(sh "$SCRIPT_DIR/extract-changelog.sh" "$TAG" "$ROOT/CHANGELOG.md" || true)
EN=$(sh "$SCRIPT_DIR/extract-changelog.sh" "$TAG" "$ROOT/CHANGELOG.en.md" || true)
[ -n "$ZH" ] || ZH="（\`CHANGELOG.md\` 中暂无 $TAG 的记录）"
[ -n "$EN" ] || EN="(No entry for $TAG in \`CHANGELOG.en.md\` yet)"

cat <<EOF
> **校验提示**：当前 APK 未使用正式发布签名（模板 debug 签名），请下载同名的 \`.sha256\` 文件核对 SHA-256 后再安装。
>
> **Verification**: This APK is not signed with a production key (debug signing template). Compare its SHA-256 checksum with the bundled \`.sha256\` file before installing.

<details>
<summary>简体中文</summary>

$ZH

</details>

<details>
<summary>English</summary>

$EN

</details>
EOF
