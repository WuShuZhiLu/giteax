<p align="center">
  <b>简体中文</b> · <a href="./README.md">English</a>
</p>

<p align="center">
  <img src="docs/icon.png" width="96" alt="Giteax 图标">
</p>

<h1 align="center">Giteax</h1>

<p align="center">
  <b>面向自托管 Gitea 的 Android 客户端，简洁、顺手。</b><br>
  使用 Flutter 打造，为单人 / 小团队自部署场景设计。
</p>

<p align="center">
  <a href="https://github.com/WuShuZhiLu/giteax/actions/workflows/test.yml"><img src="https://img.shields.io/github/actions/workflow/status/WuShuZhiLu/giteax/test.yml?branch=develop&amp;label=tests&amp;style=flat-square" alt="测试工作流"></a>
  <img src="https://img.shields.io/badge/Flutter-02569B?style=flat-square&amp;logo=flutter&amp;logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Android-3DDC84?style=flat-square&amp;logo=android&amp;logoColor=white" alt="Android">
  <a href="./LICENSE"><img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="MIT 许可证"></a>
  <a href="https://github.com/WuShuZhiLu/giteax/stargazers"><img src="https://img.shields.io/github/stars/WuShuZhiLu/giteax?style=flat-square" alt="GitHub Stars"></a>
</p>

<p align="center">
  <a href="#截图">截图</a> ·
  <a href="#功能">功能</a> ·
  <a href="#安装">安装</a> ·
  <a href="giteax-prototype.html">可点击原型</a> ·
  <a href="./CHANGELOG.md">更新日志</a>
</p>

<p align="center">
  <img src="docs/screenshots/hero.png" width="100%" alt="Giteax 预览：首页待办中心、Issue 对话与关于弹窗">
</p>

<p align="center">
  <sub>预览图由 <a href="giteax-prototype.html">可点击 HTML 原型</a> 渲染，演示数据均为虚构；原型随 Flutter 实现同步更新。</sub>
</p>

<table>
  <tr>
    <td align="center" width="25%"><b>4</b><br><sub>个一级 tab</sub></td>
    <td align="center" width="25%"><b>5</b><br><sub>个仓库详情 tab</sub></td>
    <td align="center" width="25%"><b>2</b><br><sub>种语言：简体中文 / English</sub></td>
    <td align="center" width="25%"><b>0</b><br><sub>遥测与跟踪</sub></td>
  </tr>
</table>

Giteax 把日常真正会看的 Gitea 内容集中到一处：分配给你的 Issue 与 PR、待我评审、失败的 CI、未读通知、仓库、代码、Issue 与 PR，以及让事情继续推进所需的写操作。它是一个第三方开源的 Flutter 客户端：填上你自己的服务器地址，用 Personal Access Token 登录即可开始使用。

## 为什么选择 Giteax？

- **围绕真实的 Gitea 工作流** — 首页直接呈现需要处理的事项；仓库页覆盖代码、提交、Issue、PR、Actions、发布与 Wiki，不用在手机浏览器里来回折腾。
- **不只是浏览** — 评论与编辑、新建 / 关闭 Issue、PR 评审与行内评论、合并（merge / squash / rebase）、新建 / 删除分支，以及重跑 / 取消 Actions 运行。
- **对旧版服务端友好** — 能力探测与优雅降级：接口不支持时隐藏入口或引导到浏览器打开，而不是静默失败。
- **隐私优先** — 没有统计、没有遥测、不需要 Giteax 账号。Token 只保存在本机加密存储中，应用只与你配置的服务器通信。
- **舒服的阅读体验** — 同实例的 Markdown 链接在应用内直达；图片与 SVG 带鉴权预览；代码与 Diff 语法高亮、可折叠、按可视行懒构建；内置 Blame、文件历史与行号永久链接。
- **按你的习惯来** — 支持简体中文 / English、跟随系统 / 深色 / 浅色主题、多账号保存与切换，以及后台通知的检查间隔与免打扰时段。

## 截图

<p align="center"><sub>原型预览图，演示数据为虚构；应用本身支持简体中文 / English 即时切换。</sub></p>

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/home.png" width="320" alt="首页待办中心"><br>
      <b>首页待办中心</b><br>
      <sub>待我评审、CI 失败、未读通知、分配给我的 Issue 与最近访问一目了然。</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/home-light.png" width="320" alt="浅色主题首页"><br>
      <b>浅色 &amp; 深色主题</b><br>
      <sub>可跟随系统，或在「我的」里切换深色 / 浅色，以及简体中文 / English。</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/repos.png" width="320" alt="仓库页"><br>
      <b>仓库</b><br>
      <sub>搜索仓库或直接搜 Issue / PR，浏览组织入口与搜索历史。</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/repo-code.png" width="320" alt="仓库代码页"><br>
      <b>代码 &amp; README</b><br>
      <sub>切换分支与标签、浏览目录、预览 README，搜索文件、Blame、历史与行号永久链接。</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/issue.png" width="320" alt="Issue 详情"><br>
      <b>Issue 与对话</b><br>
      <sub>事件时间线、Markdown 评论、标签 / 指派 / 里程碑、带评论关闭、编辑与本地草稿。</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/pull-request.png" width="320" alt="Pull Request"><br>
      <b>PR 与评审</b><br>
      <sub>行内评审评论、批准 / 请求修改、合并方式、分支操作、并排 Diff 与已读进度。</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/actions.png" width="320" alt="Actions 运行"><br>
      <b>Actions 与 CI 状态</b><br>
      <sub>运行列表、任务与日志、重跑 / 取消，提交与 PR 上显示检查状态徽标。</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/me.png" width="320" alt="我的与设置"><br>
      <b>我的与设置</b><br>
      <sub>用户与服务器信息、外观与语言、通知、搜索历史与草稿，以及关于弹窗。</sub>
    </td>
  </tr>
</table>

## 功能

- **登录与账号** — 自定义服务器地址与端口、Personal Access Token、信任自签证书、优先 HTTPS（可选允许 HTTP 回落）；支持保存多个账号，随时切换或移除。
- **首页待办中心** — 未读通知、分配给我的 Issue / PR、待我评审、CI 失败、最近访问与我的仓库；没有内容的区块自动隐藏。
- **仓库浏览** — 每个仓库 5 个 tab：代码、提交、Issues、PR、关于。支持分支 / 标签切换、目录树、README 预览、文件搜索、源码 / 原始内容查看。
- **代码与 Diff** — 常见语言语法高亮、文件内搜索、复制代码、行号与提交永久链接、Blame 分段、文件历史；Diff 按可视行懒构建，文件块可折叠，支持并排视图、忽略空白变更与已读进度。
- **Issue 与 Pull Request** — 按状态、标签、作者、指派人筛选；事件时间线；评论；Markdown 编辑器；新建工单；编辑 Issue / PR 字段；带评论关闭；本地草稿；PR 评审与行内评论；合并（merge / squash / rebase、删除源分支）；新建 / 删除分支；请求评审人。
- **Actions、发布与 Wiki** — 提交检查状态、工作流运行列表、任务与日志、重跑 / 取消；发布说明、附件与标签列表；只读 Wiki 页面。
- **通知** — 按仓库分组、未读筛选、左滑标为已读、全部已读；可选后台周期轮询与系统通知，支持检查间隔与免打扰时段。
- **搜索** — 全局按仓库 / Issue / PR 范围搜索，服务端搜索与本地搜索历史；仓库内按路径 / 文件名搜索文件。
- **阅读与媒体** — Markdown 支持常见内嵌 HTML 与表格；仓库相对图片带鉴权加载；SVG 预览；全屏缩放图片查看器；外部链接交给系统浏览器。
- **界面与语言** — 跟随系统 / 深色 / 浅色主题，简体中文 / English 即时切换，适配窄屏布局。
- **旧版 Gitea 兼容** — 对不支持的接口优雅降级（只读回退、隐藏入口、「在浏览器打开」提示），分页兼容服务端压缩 `limit` 的情况。

## 安装

从 [GitHub Releases](https://github.com/WuShuZhiLu/giteax/releases) 获取最新 APK。CI 构建会附带 `.sha256` 校验文件与中英文发布说明，安装前请先校验。

> **签名说明**：每个 Release APK 都使用同一把发布密钥签名，后续版本可直接覆盖安装，无需卸载旧版。请务必备份 keystore 与密码——丢失后将无法为已安装用户发布可升级的新版本；不要把 keystore、`key.properties` 或密码提交到仓库。

### 从源码构建

环境要求：Flutter（Dart 3.14+）、JDK 17、Android SDK。

```bash
git clone https://github.com/WuShuZhiLu/giteax.git
cd giteax
flutter pub get
flutter analyze
flutter test
flutter build apk --release
# 产物：build/app/outputs/flutter-apk/app-release.apk
```

本地构建已签名 Release 时，复制 `android/key.properties.example` 为 `android/key.properties` 并把 `storeFile` 指向你的发布 keystore，或设置 `GITEAX_KEYSTORE_FILE`、`GITEAX_STORE_PASSWORD`、`GITEAX_KEY_ALIAS`、`GITEAX_KEY_PASSWORD`。未配置签名密钥时 Release 构建会直接报错，不会退回 debug 签名。GitHub / Gitea Actions 需要添加 secrets：`ANDROID_KEYSTORE_BASE64`（`.jks` 的 base64）、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD`；构建工作流每次都会恢复同一份 keystore。

如果国内访问官方 Flutter / Gradle 源较慢，可执行一次 `sh tool/flutter-mirror.sh`（Linux、macOS、Git Bash）或 `powershell -ExecutionPolicy Bypass -File tool\flutter-mirror.ps1`（Windows），把当前本地项目与用户环境切到国内镜像；恢复官方源用 `off` / `-Off`。这些脚本只改动本地文件与环境变量，请勿提交镜像相关改动。

## Token 权限

在 Gitea → 设置 → 应用 → 生成令牌，至少勾选：

| 权限 | 用途 |
| --- | --- |
| `repository` | 仓库、提交、文件、分支、标签、发布、Wiki 与 Actions |
| `issue` | Issue、Pull Request、评论、评审、标签与里程碑 |
| `notification` | 通知中心与后台通知轮询 |
| `user` | 用户资料、账号校验与启动自动登录 |

缺少 scope 时，应用可能能登录但列表为空或显示降级视图。Token 只保存在本机加密存储中，只会发送给你自己的 Gitea 服务器。

## 说明

- **非官方客户端** — Giteax 与 Gitea 项目没有隶属或背书关系；Gitea 是其各自权利人的商标，应用图标使用 Gitea 官方 logo。
- **后台通知** — 周期轮询是尽力而为：Android 可能限制后台任务，如果长时间收不到通知，请在系统设置中关闭 Giteax 的电池优化；设备仍需能访问你的服务器（局域网 / VPN）。
- **原型预览图** — 以上截图均来自仓库内的 [可点击原型](giteax-prototype.html)，原型不绑定固定发布版本，演示数据均为虚构；它是设计与预览物料，不是 Android 应用本身。
- **更新日志** — 面向用户的变更见 [CHANGELOG.md](./CHANGELOG.md)。

## 参与贡献

欢迎提交 Issue 与 Pull Request。提交前请运行 `flutter analyze` 与 `flutter test`；如果改动涉及界面，也建议同步更新可点击原型，让预览图保持同步。

## 许可证

[MIT](./LICENSE) © wushuzhilu
