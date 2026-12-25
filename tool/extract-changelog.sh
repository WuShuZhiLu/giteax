#!/bin/sh
# 从 CHANGELOG.md 中提取指定 tag 对应的版本段落（含 `## <tag> ...` 标题行）。
# 用法: sh tool/extract-changelog.sh <tag> [changelog-file]
set -eu

TAG="${1:-}"
FILE="${2:-CHANGELOG.md}"

if [ -z "$TAG" ] || [ ! -f "$FILE" ]; then
    exit 0
fi

awk -v tag="$TAG" '
    /^## / {
        if (found) exit
        if ($0 ~ "^## " tag "([[:space:]]|$)") found = 1
    }
    found { print }
' "$FILE"
