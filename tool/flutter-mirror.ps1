param(
    [switch]$NoGradleProxy,
    [string]$Flutter = "flutter",
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$FlutterArgs
)

# 仅在本次调用期间把 Flutter / Gradle / Maven 的下载源切到镜像，退出时恢复项目文件。
# 不带参数时默认执行 debug APK 构建；可传任意 flutter 命令（注意 PowerShell 会吞掉
#   -Debug 等公共参数名，带 --debug 时请在参数前加 --%）：
#   powershell -File tool\flutter-mirror.ps1
#   powershell -File tool\flutter-mirror.ps1 --% analyze --no-pub
# 若本机 Gradle 配置了不可用代理，可加 -NoGradleProxy 在本次运行期间临时跳过。

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$wrapperProps = Join-Path $repoRoot "android\gradle\wrapper\gradle-wrapper.properties"
$gradleUserHome = if ($env:GRADLE_USER_HOME) { $env:GRADLE_USER_HOME } else { Join-Path $HOME ".gradle" }
$initDir = Join-Path $gradleUserHome "init.d"
$initScript = Join-Path $initDir ("giteax-mirror-{0}.gradle" -f $PID)
$gradleProps = Join-Path $gradleUserHome "gradle.properties"

if (-not (Test-Path $wrapperProps)) {
    throw "找不到 $wrapperProps"
}

if (-not $FlutterArgs -or $FlutterArgs.Count -eq 0) {
    $FlutterArgs = @("build", "apk", "--debug", "--no-pub")
}

# 没有有效 JAVA_HOME 时，从当前 java 可执行文件推断 JDK 根目录。
$javaHomeOk = $env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME "bin\java.exe"))
if (-not $javaHomeOk) {
    $java = Get-Command java.exe -ErrorAction SilentlyContinue
    if ($java) {
        $env:JAVA_HOME = Split-Path -Parent (Split-Path -Parent $java.Source)
    }
}

# 没有 ANDROID_HOME 时，尝试读取 android/local.properties 中的 sdk.dir。
if (-not $env:ANDROID_HOME) {
    $localProps = Join-Path $repoRoot "android\local.properties"
    if (Test-Path $localProps) {
        $line = Get-Content $localProps | Where-Object { $_ -match '^sdk\.dir\s*=' } | Select-Object -First 1
        if ($line) {
            $sdk = ($line -replace '^sdk\.dir\s*=\s*', '') -replace '\\:', ':' -replace '\\\\', '\'
            if (Test-Path $sdk) { $env:ANDROID_HOME = $sdk }
        }
    }
}
if ($env:ANDROID_HOME -and -not $env:ANDROID_SDK_ROOT) {
    $env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
}

$mirrorInit = @'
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
    redirectToMirror(settings.pluginManagement.repositories)
    redirectToMirror(settings.dependencyResolutionManagement.repositories)
}

allprojects {
    redirectToMirror(buildscript.repositories)
    redirectToMirror(repositories)
}
'@

$wrapperBytes = [System.IO.File]::ReadAllBytes($wrapperProps)
$gradlePropsBytes = $null
$gradlePropsExisted = $false
$exitCode = 1

try {
    $env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"
    $env:FLUTTER_STORAGE_BASE_URL = "https://storage.flutter-io.cn"

    $wrapperText = [System.Text.Encoding]::UTF8.GetString($wrapperBytes)
    $wrapped = $wrapperText.Replace(
        'https\://services.gradle.org/distributions/',
        'https\://mirrors.cloud.tencent.com/gradle/'
    )
    if ($wrapped -ne $wrapperText) {
        [System.IO.File]::WriteAllText($wrapperProps, $wrapped, (New-Object System.Text.UTF8Encoding($false)))
    }

    if (-not (Test-Path $initDir)) {
        New-Item -ItemType Directory -Path $initDir -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($initScript, $mirrorInit, (New-Object System.Text.UTF8Encoding($false)))

    if ($NoGradleProxy -and (Test-Path $gradleProps)) {
        $gradlePropsExisted = $true
        $gradlePropsBytes = [System.IO.File]::ReadAllBytes($gradleProps)
        Remove-Item -Force $gradleProps
    }

    & $Flutter @FlutterArgs
    $exitCode = $LASTEXITCODE
} finally {
    if ($gradlePropsExisted) {
        [System.IO.File]::WriteAllBytes($gradleProps, $gradlePropsBytes)
    }
    if (Test-Path $initScript) {
        Remove-Item -Force $initScript -ErrorAction SilentlyContinue
    }
    [System.IO.File]::WriteAllBytes($wrapperProps, $wrapperBytes)
}

exit $exitCode
