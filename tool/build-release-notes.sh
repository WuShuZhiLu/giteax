#!/bin/sh
# 生成 Release 说明：
# - 顶部提示 APK 使用固定的发布签名密钥（后续版本可覆盖安装），安装前建议对照 .sha256 校验；
# - 中英文 CHANGELOG 的对应版本段落分别放进可折叠的 <details> 区块；
# - 追加当前版本相对上一个 v* 标签的全部提交记录；没有上一个标签时列出直到当前标签的全部提交。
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

PREV_TAG=""
COMMITS=""
RANGE_LABEL=""
COMMIT_COUNT=0
if git -C "$ROOT" rev-parse -q --verify "refs/tags/$TAG" >/dev/null 2>&1; then
    PREV_TAG=$(git -C "$ROOT" describe --tags --abbrev=0 --match 'v*' "${TAG}^" 2>/dev/null || true)
    if [ -n "$PREV_TAG" ]; then
        RANGE="${PREV_TAG}..${TAG}"
        RANGE_LABEL="${PREV_TAG} → ${TAG}"
    else
        RANGE="${TAG}"
        RANGE_LABEL="→ ${TAG}"
    fi
    COMMIT_COUNT=$(git -C "$ROOT" rev-list --count "$RANGE")
    COMMITS=$(git -C "$ROOT" log --reverse --pretty=format:'- `%h` %s' "$RANGE")
fi

cat <<EOF
> **签名提示**：APK 使用固定的发布签名密钥，后续版本可直接覆盖安装；安装前仍建议对照同名 \`.sha256\` 文件核对 SHA-256。
>
> **Signing**: This APK is signed with the stable release key, so newer versions install as in-place updates; still compare its SHA-256 checksum with the bundled \`.sha256\` file before installing.

<details>
<summary>简体中文</summary>

$ZH

</details>

<details>
<summary>English</summary>

$EN

</details>
EOF

if [ -n "$COMMITS" ]; then
    cat <<EOF

## 完整变更 / Full Changelog

**${RANGE_LABEL}** · ${COMMIT_COUNT}

$COMMITS
EOF
fi
