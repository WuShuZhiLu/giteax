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
  <img src="docs/screenshots/hero.png" width="100%" alt="Giteax 预览">
</p>

Giteax 是一个第三方 Flutter 客户端，面向自托管 Gitea。填上自己的服务器地址、用 Personal Access Token 登录，就能在手机上浏览仓库、Issue、Pull Request、Actions、发布与通知，也能直接评论、评审、合并和新建工单。不需要 Giteax 账号，没有遥测。

## 截图

<p align="center"><sub>截图由可点击原型渲染，演示数据均为虚构。</sub></p>

<table>
  <tr>
    <td width="50%" align="center"><img src="docs/screenshots/repos.png" width="280" alt="仓库"><br><b>仓库</b></td>
    <td width="50%" align="center"><img src="docs/screenshots/repo-code.png" width="280" alt="代码与 README"><br><b>代码与 README</b></td>
  </tr>
  <tr>
    <td width="50%" align="center"><img src="docs/screenshots/pull-request.png" width="280" alt="Pull Request"><br><b>PR 与评审</b></td>
    <td width="50%" align="center"><img src="docs/screenshots/me.png" width="280" alt="我的与设置"><br><b>我的与设置</b></td>
  </tr>
</table>

## 功能

- **账号** — 自定义服务器与端口、Personal Access Token、信任自签证书、保存多个账号并切换。
- **首页** — 未读通知、分配给我的 Issue / PR、待我评审、CI 失败与最近访问。
- **仓库** — 代码、提交、Issue、PR 与仓库信息；分支 / 标签切换、README、文件搜索、Blame、文件历史与 Diff。
- **Issue 与 PR** — 筛选、时间线、评论、Markdown 编辑器、本地草稿、新建 / 编辑 / 关闭、评审与行内评论、合并、分支与评审人。
- **Actions、发布与 Wiki** — CI 状态、工作流运行、任务与日志；发布与附件；只读 Wiki。
- **通知** — 按仓库分组、未读筛选、单条已读 / 全部已读，可选后台轮询与免打扰时段。
- **搜索与阅读** — 仓库 / Issue / PR 全局搜索、搜索历史、Markdown、图片、SVG 与语法高亮。
- **界面与兼容** — 简体中文 / English、跟随系统 / 深色 / 浅色主题、旧版 Gitea 优雅降级。

## 安装

从 [Releases](https://github.com/WuShuZhiLu/giteax/releases) 下载最新 APK。所有版本使用同一签名，后续版本可直接覆盖安装；安装前请核对 `.sha256` 校验值。

目前只提供 Android 版。项目使用 Flutter 构建，如有需要可自行移植到 iOS。

从源码构建：

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Release 构建需要签名密钥：复制 `android/key.properties.example` 为 `android/key.properties` 并指向你的 keystore，或设置 `GITEAX_KEYSTORE_FILE`、`GITEAX_STORE_PASSWORD`、`GITEAX_KEY_ALIAS`、`GITEAX_KEY_PASSWORD`。CI 通过 `ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD` 恢复同一份密钥。

## Token 权限

在 Gitea → 设置 → 应用中生成令牌，至少勾选：

| 权限 | 用途 |
| --- | --- |
| `repository` | 仓库、代码、提交、分支、标签、发布、Wiki、Actions |
| `issue` | Issue、Pull Request、评论、评审、标签、里程碑 |
| `notification` | 通知与后台轮询 |
| `user` | 用户资料与登录 |

Token 只保存在本机加密存储中，只会发送给你自己的 Gitea 服务器。

## 说明

非官方客户端，与 Gitea 项目无关。截图来自[可点击原型](giteax-prototype.html)，演示数据均为虚构。

## 许可证

[MIT](./LICENSE)
