param(
    [switch]$Off,
    [switch]$Status
)

# 把本地项目的 Flutter / Gradle / Maven / pub 下载源持久切换到国内镜像（默认动作），
# 或恢复到官方源（-Off）。只影响本仓库，不改仓库默认提交的官方源配置。
# 国内网络：运行一次即可，之后直接执行 flutter pub get / flutter build。
# GitHub 等海外环境无需运行，默认官方源可直接使用。

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$wrapperProps = Join-Path $repoRoot "android\gradle\wrapper\gradle-wrapper.properties"
$markerFile = Join-Path $repoRoot ".giteax-mirror"
$gradleHome = if ($env:GRADLE_USER_HOME) { $env:GRADLE_USER_HOME } else { Join-Path $HOME ".gradle" }
$initDir = Join-Path $gradleHome "init.d"
$initFile = Join-Path $initDir "giteax-flutter-mirror.gradle"

$pubMirror = "https://pub.flutter-io.cn"
$storageMirror = "https://storage.flutter-io.cn"

$mirrorInit = @'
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
'@

function Get-WrapperUrl {
    $text = [System.IO.File]::ReadAllText($wrapperProps, [System.Text.Encoding]::UTF8)
    $match = [regex]::Match($text, '(?m)^distributionUrl=([^\r\n]*)(?=\r?$)')
    if (-not $match.Success) {
        throw "在 $wrapperProps 中找不到 distributionUrl"
    }
    return $match.Groups[1].Value
}

function Update-WrapperUrl {
    param([bool]$UseMirror)

    if (-not (Test-Path $wrapperProps)) {
        throw "找不到 $wrapperProps"
    }

    $text = [System.IO.File]::ReadAllText($wrapperProps, [System.Text.Encoding]::UTF8)
    $match = [regex]::Match($text, '(?m)^distributionUrl=([^\r\n]*)(?=\r?$)')
    if (-not $match.Success) {
        throw "在 $wrapperProps 中找不到 distributionUrl"
    }

    $fileName = ($match.Groups[1].Value -split '/')[-1].Trim()
    if (-not $fileName) {
        throw "无法解析 Gradle 分发包文件名"
    }

    if ($UseMirror) {
        $line = "distributionUrl=https\://mirrors.cloud.tencent.com/gradle/$fileName"
    } else {
        $line = "distributionUrl=https\://services.gradle.org/distributions/$fileName"
    }

    $newText = $text.Substring(0, $match.Index) + $line + $text.Substring($match.Index + $match.Length)
    if ($newText -ne $text) {
        [System.IO.File]::WriteAllText($wrapperProps, $newText, (New-Object System.Text.UTF8Encoding($false)))
    }
}

function Get-UserEnv {
    param([string]$Name)
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey("Environment")
    if ($null -eq $key) {
        return $null
    }
    try {
        return $key.GetValue($Name, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
    } finally {
        $key.Close()
    }
}

function Set-UserEnv {
    param(
        [string]$Name,
        [AllowNull()][object]$Value
    )
    # 直接写注册表：.NET 的 SetEnvironmentVariable("User") 会同步广播 WM_SETTINGCHANGE，
    # 在个别桌面环境下会被无响应窗口卡住。
    $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey("Environment")
    try {
        if ($null -eq $Value -or "$Value" -eq "") {
            $key.DeleteValue($Name, $false)
        } else {
            $key.SetValue($Name, "$Value", [Microsoft.Win32.RegistryValueKind]::String)
        }
    } finally {
        $key.Close()
    }
}

function Set-PersistentEnv {
    param(
        [string]$Name,
        [string]$Value
    )
    Set-UserEnv -Name $Name -Value $Value
    Set-Item -Path "Env:$Name" -Value $Value
}

function Clear-MirrorEnv {
    param(
        [string]$Name,
        [string]$MirrorValue
    )
    $userValue = Get-UserEnv -Name $Name
    if ($userValue -eq $MirrorValue) {
        Set-UserEnv -Name $Name -Value $null
    }
    $processValue = [Environment]::GetEnvironmentVariable($Name, "Process")
    if ($processValue -eq $MirrorValue) {
        Remove-Item -Path "Env:$Name" -ErrorAction SilentlyContinue
    }
}

function Show-Status {
    $url = Get-WrapperUrl
    $hasMarker = Test-Path $markerFile
    $hasInit = Test-Path $initFile
    $userPub = Get-UserEnv -Name "PUB_HOSTED_URL"
    $userStorage = Get-UserEnv -Name "FLUTTER_STORAGE_BASE_URL"
    Write-Host "Gradle wrapper: $url"
    Write-Host "项目镜像标记: $hasMarker ($markerFile)"
    Write-Host "Gradle 镜像 init: $hasInit ($initFile)"
    Write-Host "用户环境 PUB_HOSTED_URL: $userPub"
    Write-Host "用户环境 FLUTTER_STORAGE_BASE_URL: $userStorage"
}

if ($Status) {
    Show-Status
    exit 0
}

if ($Off) {
    Update-WrapperUrl -UseMirror $false
    if (Test-Path $markerFile) {
        Remove-Item -Force $markerFile
    }
    if (Test-Path $initFile) {
        Remove-Item -Force $initFile
    }
    Clear-MirrorEnv -Name "PUB_HOSTED_URL" -MirrorValue $pubMirror
    Clear-MirrorEnv -Name "FLUTTER_STORAGE_BASE_URL" -MirrorValue $storageMirror
    Write-Host "已恢复官方下载源（Gradle wrapper / Maven 仓库 / pub 源）。"
    Write-Host "若当前 PowerShell 窗口需要立即取消环境变量，请重开终端，或点源执行： . .\tool\flutter-mirror.ps1 -Off"
    exit 0
}

Update-WrapperUrl -UseMirror $true

if (-not (Test-Path $initDir)) {
    New-Item -ItemType Directory -Path $initDir -Force | Out-Null
}
[System.IO.File]::WriteAllText($initFile, $mirrorInit, (New-Object System.Text.UTF8Encoding($false)))

if (-not (Test-Path $markerFile)) {
    [System.IO.File]::WriteAllText($markerFile, "")
}

Set-PersistentEnv -Name "PUB_HOSTED_URL" -Value $pubMirror
Set-PersistentEnv -Name "FLUTTER_STORAGE_BASE_URL" -Value $storageMirror

Write-Host "已切换本地项目到国内镜像源（持久生效）："
Write-Host "  - Gradle wrapper: Tencent Gradle mirror"
Write-Host "  - Gradle / Maven 仓库: 通过 $initFile 按项目标记重定向"
Write-Host "  - pub / Flutter 产物: 已写入用户环境变量 PUB_HOSTED_URL / FLUTTER_STORAGE_BASE_URL"
Write-Host "之后直接执行 flutter pub get / flutter build 即可；GitHub 等海外环境无需运行本脚本。"
Write-Host "若当前 PowerShell 窗口需要立即生效，请重开终端，或点源执行： . .\tool\flutter-mirror.ps1"
