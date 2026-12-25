<p align="center">
  <b>简体中文</b> · <a href="./README.md">English</a>
</p>

<p align="center">
  <img src="docs/icon.png" width="88" alt="Giteax 图标">
</p>

<h1 align="center">Giteax</h1>

<p align="center">
  <b>面向自托管 Gitea 的移动客户端，简洁、顺手。</b><br>
  使用 Flutter 打造，适合单人 / 小团队自部署。
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=flat-square&amp;logo=flutter&amp;logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Android-3DDC84?style=flat-square&amp;logo=android&amp;logoColor=white" alt="Android">
  <a href="./LICENSE"><img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="MIT 许可证"></a>
</p>

<p align="center">
  <a href="giteax-prototype.html">可点击原型</a> ·
  <a href="./CHANGELOG.md">更新日志</a>
</p>

<p align="center">
  <img src="docs/screenshots/hero-zh.png" width="100%" alt="Giteax 预览：亮色首页、暗色启动页与暗色关于弹窗">
</p>

Giteax 是一个第三方 Flutter 客户端，面向自托管 Gitea。填上自己的服务器地址、用 Personal Access Token 登录，就能在手机上浏览仓库、Issue、Pull Request、Actions、发布与通知，也能直接评论、评审、合并和新建工单。不需要 Giteax 账号，没有遥测。

## 功能

- **账号** — 自定义服务器与端口、Personal Access Token、信任自签证书、保存多个账号并切换。
- **首页** — 未读通知、分配给我的 Issue / PR、待我评审、CI 失败与最近访问。
- **仓库** — 代码、提交、Issue、PR 与仓库信息；分支 / 标签切换、README、文件搜索、Blame、文件历史与 Diff。
- **Issue 与 PR** — 筛选、时间线、评论、Markdown 编辑器、本地草稿、新建 / 编辑 / 关闭、评审与行内评论、合并、分支与评审人。
- **Actions、发布与 Wiki** — CI 状态、工作流运行、任务与日志；手动触发工作流、重跑或取消运行；发布与附件；只读 Wiki。
- **通知** — 按仓库分组、未读筛选、单条已读 / 全部已读，可选后台轮询与免打扰时段。
- **搜索与阅读** — 仓库 / Issue / PR 全局搜索、搜索历史、Markdown、图片、SVG 与语法高亮。
- **界面与兼容** — 简体中文 / English、跟随系统 / 深色 / 浅色主题、旧版 Gitea 优雅降级。

## 安装

从 [Releases](https://github.com/WuShuZhiLu/giteax/releases) 下载最新 APK。所有版本使用同一签名，后续版本可直接覆盖安装；安装前请核对 `.sha256` 校验值。

目前只提供 Android 版。项目使用 Flutter 构建，如有需要可移植到 iOS。

### 从源码构建

国内网络如遇依赖下载缓慢，可先把本项目切换到镜像源（Gradle、Maven、pub 与 Flutter 产物）：

```bash
# Windows PowerShell
.\tool\flutter-mirror.ps1
# Linux / macOS / Git Bash
sh tool/flutter-mirror.sh
```

构建完成后恢复官方源：

```bash
# Windows PowerShell
.\tool\flutter-mirror.ps1 -Off
# Linux / macOS / Git Bash
sh tool/flutter-mirror.sh off
```

海外网络无需使用。提交前请确认已恢复官方源，且 `android/gradle/wrapper/gradle-wrapper.properties` 与 `pubspec.lock` 没有镜像相关的改动。

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Release 构建必须使用自己的签名密钥。首次构建前先生成一份 keystore：

```bash
keytool -genkeypair -v -keystore giteax-release.jks -alias giteax -keyalg RSA -keysize 2048 -validity 10000
```

把生成的 `giteax-release.jks` 放到 `android/keystore/` 并妥善保存：后续版本都要使用同一份密钥，才能覆盖安装；密钥和密码不要提交到仓库。然后复制 `android/key.properties.example` 为 `android/key.properties`，填写：

```properties
storePassword=你的密钥库密码
keyPassword=你的密钥密码
keyAlias=giteax
storeFile=keystore/giteax-release.jks
```

`storeFile` 相对于 `android/` 目录。也可以改用环境变量 `GITEAX_KEYSTORE_FILE`、`GITEAX_STORE_PASSWORD`、`GITEAX_KEY_ALIAS`、`GITEAX_KEY_PASSWORD`。`android/key.properties` 和 `android/keystore/` 已在 `.gitignore` 中忽略；缺少签名配置时 release 构建会直接失败，不会回退到 debug 签名。

### CI 构建

GitHub Actions 与 Gitea Actions 使用同一组 Secrets：

| Secret | 说明 |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | keystore 文件的 Base64 编码 |
| `ANDROID_KEYSTORE_PASSWORD` | keystore 密码 |
| `ANDROID_KEY_ALIAS` | 密钥别名 |
| `ANDROID_KEY_PASSWORD` | 密钥密码 |

工作流会读取这组 Secrets 恢复 keystore 并执行 release 构建；推送 `v*` 标签时自动创建 Release，手动触发只做测试构建。

## Token 权限

在 Gitea → 设置 → 应用中生成令牌。下表是推荐授予的权限，可按实际需要勾选；缺少某项权限时，对应功能将无法使用：

| 权限 | 启用的功能 |
| --- | --- |
| `repository` | 仓库、代码、提交、分支、标签、发布、Wiki、Actions |
| `issue` | Issue、Pull Request、评论、评审、标签、里程碑 |
| `notification` | 通知与后台轮询 |
| `user` | 用户资料与登录 |

Token 只保存在本机加密存储中，只会发送给你自己的 Gitea 服务器。

## 说明

非官方客户端，与 Gitea 项目无关。截图来自[可点击原型](giteax-prototype.html)。

## 许可证

本项目采用 MIT 许可证，详情请参阅 [LICENSE](./LICENSE)。
