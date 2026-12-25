#!/bin/sh
set -eu

# 把本地项目的 Flutter / Gradle / Maven / pub 下载源持久切换到国内镜像（默认动作），
# 或恢复到官方源（off）。只影响本项目，GitHub 等海外环境无需运行，默认官方源可直接使用。
# 国内网络 / 国内 CI：运行一次后直接执行 flutter pub get / flutter build。
# CI 中请执行 `sh tool/flutter-mirror.sh`，或在同一 shell 中 `. tool/flutter-mirror.sh`。

PUB_MIRROR="https://pub.flutter-io.cn"
STORAGE_MIRROR="https://storage.flutter-io.cn"
BLOCK_START="# >>> giteax flutter mirror >>>"
BLOCK_END="# <<< giteax flutter mirror <<<"

ACTION="on"
case "${1:-}" in
    ""|on|--on) ACTION="on" ;;
    off|--off|restore|--restore) ACTION="off" ;;
    status|--status) ACTION="status" ;;
    -h|--help)
        echo "用法: sh tool/flutter-mirror.sh [on|off|status]"
        exit 0
        ;;
    *)
        echo "未知参数: $1" >&2
        echo "用法: sh tool/flutter-mirror.sh [on|off|status]" >&2
        exit 2
        ;;
esac

SOURCED_SELF=${BASH_SOURCE:-$0}
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$SOURCED_SELF")" 2>/dev/null && pwd || true)
if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/flutter-mirror.sh" ]; then
    REPO_ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
elif [ -f "$PWD/tool/flutter-mirror.sh" ]; then
    REPO_ROOT=$PWD
elif [ -f "$PWD/flutter-mirror.sh" ]; then
    REPO_ROOT=$(CDPATH= cd -- "$PWD/.." && pwd)
else
    echo "无法定位仓库根目录，请从仓库根目录执行: sh tool/flutter-mirror.sh" >&2
    exit 1
fi

WRAPPER="$REPO_ROOT/android/gradle/wrapper/gradle-wrapper.properties"
MARKER="$REPO_ROOT/.giteax-mirror"
GRADLE_HOME=${GRADLE_USER_HOME:-$HOME/.gradle}
INIT_DIR="$GRADLE_HOME/init.d"
INIT_FILE="$INIT_DIR/giteax-flutter-mirror.gradle"

wrapper_url() {
    sed -n 's/^distributionUrl=\(.*\)$/\1/p' "$WRAPPER" | tr -d '\r' | head -n 1
}

update_wrapper() {
    mode=$1
    if [ ! -f "$WRAPPER" ]; then
        echo "找不到 $WRAPPER" >&2
        exit 1
    fi
    file=$(wrapper_url | sed 's#.*/##')
    if [ -z "$file" ]; then
        echo "在 $WRAPPER 中找不到 distributionUrl" >&2
        exit 1
    fi
    if [ "$mode" = mirror ]; then
        url="https\\://mirrors.cloud.tencent.com/gradle/$file"
    else
        url="https\\://services.gradle.org/distributions/$file"
    fi
    tmp="${WRAPPER}.tmp.$$"
    cr_count=$(tr -cd '\r' < "$WRAPPER" | wc -c | tr -d ' ')
    if [ "$cr_count" -gt 0 ]; then
        cr=$(printf '\r')
    else
        cr=''
    fi
    while IFS= read -r line || [ -n "$line" ]; do
        line=${line%"$cr"}
        case "$line" in
            distributionUrl=*) printf 'distributionUrl=%s%s\n' "$url" "$cr" ;;
            *) printf '%s%s\n' "$line" "$cr" ;;
        esac
    done < "$WRAPPER" > "$tmp"
    mv "$tmp" "$WRAPPER"
}

write_init_script() {
    mkdir -p "$INIT_DIR"
    cat > "$INIT_FILE" <<'GRADLE_INIT'
def hasMarker = { File start ->
    def dir = start
    while (dir != null) {
        if (new File(dir, ".giteax-mirror").isFile()) {
            return true
        }
        dir = dir.parentFile
    }
    return false
}

def isMirrorBuild = false
try {
    def candidates = [gradle.startParameter.currentDir, gradle.startParameter.projectDir]
    // included build（如 Flutter 自带的 flutter_tools/gradle）会在独立 Gradle 实例中再次执行
    // init 脚本，其 startParameter 指向插件目录；沿 parent 链检查根构建是否带项目标记。
    def parent = gradle.parent
    while (parent != null) {
        candidates << parent.startParameter.currentDir
        candidates << parent.startParameter.projectDir
        parent = parent.parent
    }
    isMirrorBuild = candidates.any { it != null && hasMarker(it.canonicalFile) }
} catch (Throwable ignored) {
    isMirrorBuild = false
}

if (isMirrorBuild) {
    def tencent = "https://mirrors.cloud.tencent.com/nexus/repository/maven-public/"
    def aliyunGradlePlugin = "https://maven.aliyun.com/repository/gradle-plugin/"

    def mirrorFor = { url ->
        def s = url.toString()
        if (s.contains("plugins.gradle.org")) {
            return aliyunGradlePlugin
        }
        if (s.contains("repo.maven.apache.org") || s.contains("repo1.maven.org") ||
            s.contains("dl.google.com") || s.contains("maven.google.com")) {
            return tencent
        }
        return null
    }

    def redirectToMirror = { repositories ->
        repositories.all { repo ->
            if (repo instanceof MavenArtifactRepository) {
                def mirror = mirrorFor(repo.url)
                if (mirror != null) {
                    repo.url = uri(mirror)
                }
            }
        }
    }

    beforeSettings { settings ->
        def pluginRepos = settings.pluginManagement.repositories
        if (pluginRepos.isEmpty()) {
            // 没有 settings 脚本的 included build（如 Flutter 自带的 flutter_tools/gradle）
            // 只会默认查询 Gradle Plugin Portal，先放入国内镜像避免回落到官方源。
            pluginRepos.maven {
                name = "GiteaxPluginMirror"
                url = uri(aliyunGradlePlugin)
            }
        }
        redirectToMirror(pluginRepos)
        redirectToMirror(settings.dependencyResolutionManagement.repositories)
    }

    allprojects {
        redirectToMirror(buildscript.repositories)
        redirectToMirror(repositories)
    }
}
GRADLE_INIT
}

profile_remove_block() {
    f=$1
    [ -f "$f" ] || return 0
    tmp="${f}.tmp.$$"
    awk -v s="$BLOCK_START" -v e="$BLOCK_END" '
        $0 == s { skip = 1; next }
        $0 == e { skip = 0; next }
        !skip { print }
    ' "$f" > "$tmp"
    mv "$tmp" "$f"
}

profile_add_block() {
    f=$1
    if [ ! -f "$f" ]; then
        : > "$f"
    fi
    profile_remove_block "$f"
    {
        printf '%s\n' "$BLOCK_START"
        printf 'export PUB_HOSTED_URL="%s"\n' "$PUB_MIRROR"
        printf 'export FLUTTER_STORAGE_BASE_URL="%s"\n' "$STORAGE_MIRROR"
        printf '%s\n' "$BLOCK_END"
    } >> "$f"
}

profile_files() {
    printf '%s\n' "$HOME/.profile"
    printf '%s\n' "$HOME/.bashrc"
    if [ -f "$HOME/.bash_profile" ]; then
        printf '%s\n' "$HOME/.bash_profile"
    fi
    if [ -f "$HOME/.zshrc" ]; then
        printf '%s\n' "$HOME/.zshrc"
    fi
}

persist_profile_env() {
    if [ -n "${CI:-}" ]; then
        return 0
    fi
    if [ -z "${HOME:-}" ] || [ ! -d "$HOME" ]; then
        return 0
    fi
    profile_files | while IFS= read -r f; do
        profile_add_block "$f"
    done
}

remove_profile_env() {
    if [ -n "${CI:-}" ]; then
        return 0
    fi
    if [ -z "${HOME:-}" ] || [ ! -d "$HOME" ]; then
        return 0
    fi
    for f in "$HOME/.profile" "$HOME/.bashrc" "$HOME/.bash_profile" "$HOME/.zshrc"; do
        if [ -f "$f" ]; then
            profile_remove_block "$f"
        fi
    done
}

append_github_env() {
    if [ -n "${GITHUB_ENV:-}" ]; then
        {
            printf 'PUB_HOSTED_URL=%s\n' "$1"
            printf 'FLUTTER_STORAGE_BASE_URL=%s\n' "$2"
        } >> "$GITHUB_ENV"
    fi
}

show_status() {
    echo "Gradle wrapper: $(wrapper_url)"
    if [ -f "$MARKER" ]; then
        echo "项目镜像标记: 已启用 ($MARKER)"
    else
        echo "项目镜像标记: 未启用 ($MARKER)"
    fi
    if [ -f "$INIT_FILE" ]; then
        echo "Gradle 镜像 init: 已存在 ($INIT_FILE)"
    else
        echo "Gradle 镜像 init: 不存在 ($INIT_FILE)"
    fi
    echo "PUB_HOSTED_URL=${PUB_HOSTED_URL:-<未设置>}"
    echo "FLUTTER_STORAGE_BASE_URL=${FLUTTER_STORAGE_BASE_URL:-<未设置>}"
}

if [ "$ACTION" = status ]; then
    show_status
    exit 0
fi

if [ "$ACTION" = off ]; then
    update_wrapper official
    rm -f "$MARKER" "$INIT_FILE"
    remove_profile_env
    if [ "${PUB_HOSTED_URL:-}" = "$PUB_MIRROR" ]; then
        unset PUB_HOSTED_URL
    fi
    if [ "${FLUTTER_STORAGE_BASE_URL:-}" = "$STORAGE_MIRROR" ]; then
        unset FLUTTER_STORAGE_BASE_URL
    fi
    if [ -n "${GITHUB_ENV:-}" ]; then
        append_github_env "https://pub.dev" "https://storage.googleapis.com"
    fi
    echo "已恢复官方下载源（Gradle wrapper / Maven 仓库 / pub 源）。"
    echo "当前 shell 如仍保留环境变量，请重开终端或执行: . tool/flutter-mirror.sh off"
    exit 0
fi

update_wrapper mirror
: > "$MARKER"
write_init_script

export PUB_HOSTED_URL="$PUB_MIRROR"
export FLUTTER_STORAGE_BASE_URL="$STORAGE_MIRROR"
append_github_env "$PUB_MIRROR" "$STORAGE_MIRROR"
persist_profile_env

echo "已切换本地项目到国内镜像源（持久生效）："
echo "  - Gradle wrapper: Tencent Gradle mirror"
echo "  - Gradle / Maven 仓库: 通过 $INIT_FILE 按项目标记重定向"
echo "  - pub / Flutter 产物: $PUB_MIRROR / $STORAGE_MIRROR（当前 shell、shell 配置或 GITHUB_ENV）"
echo "之后直接执行 flutter pub get / flutter build 即可；GitHub 等海外环境无需运行本脚本。"
if [ -z "${BASH_SOURCE:-}" ] || [ "${BASH_SOURCE:-}" = "$0" ]; then
    echo "当前 shell 如未立即生效，请重开终端或执行: . tool/flutter-mirror.sh"
fi
