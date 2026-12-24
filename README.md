# giteax

面向自托管 Gitea 的 Android 客户端（Flutter）。交互对标 GitHub Android：底部 4 个 tab 直达，仓库内顶部 tab 平铺；当前版本聚焦浏览阅读，写操作尚未实现。

## 功能（v1）

- 登录：服务器地址（支持自定义端口 / HTTP 明文 / 自签证书）+ Personal Access Token 校验；Token 存于 `flutter_secure_storage`
- 多实例 / 多账号：已保存账号列表（`core/accounts.dart`，按 `server#login` 区分）持久化于安全存储，可在「我的」页或登录页一键切换（切换前校验 Token，失败不改变当前会话），支持添加账号与移除账号；退出登录会移除当前账号并清空本机 Token 与本地记录，其他已保存账号保留
- 首页：未读通知摘要、最近访问、按更新时间排序的「我的仓库」
- 仓库：我的仓库（按组织分组）、服务端搜索、全部 / 最近访问过滤
- 仓库详情 5 个 tab：代码 / 提交 / Issues / PR / 关于
  - 代码：分支切换、最新提交、目录浏览、README 预览
  - 文件：Markdown 渲染、代码高亮（C/Dart/JS/TS/Python/Go/Rust/Java/Kotlin/Shell/YAML/JSON/SCAD/CMake 等）、图片预览、二进制提示
  - 提交：分页列表、提交详情、unified diff 渲染（行号 / 增删统计 / 截断保护）
  - Issues / PR：打开 / 已关闭 / 全部过滤、分页、详情与评论（Markdown）、PR 对话 / 提交 / 文件三个子 tab
  - 关于：仓库信息 + 完整 README
- 通知：未读蓝点与底部红点联动、点击直达 Issue / PR / 提交、单条已读、全部已读（API 失败时静默降级为本地已读）
- 我的：跟随系统 / 暗色 / 亮色主题、信任自签证书与 HTTP 开关、清除最近访问、退出登录

## Token 权限

在 Gitea → 设置 → 应用 → 生成令牌，至少勾选：

- `repository`（读取仓库、提交、文件）
- `issue`（读取 Issue / PR 与评论）
- `notification`（读取并标记通知已读）
- `user`（读取当前用户信息，部分版本为默认权限）

若缺少 scope，界面会表现为「能登录但列表为空或缺数据」。

## 工程结构

```
lib/
  main.dart / app.dart        启动、路由（go_router）与主题
  core/
    api.dart                   Gitea API 封装（分页、错误映射、通知重试）
    session.dart               会话与缓存（SharedPreferences + 安全存储 + Dio）
    accounts.dart              已保存账号模型（多实例 / 多账号）
    models.dart                数据模型
    diff.dart                  unified diff 解析
    highlighter.dart           轻量语法高亮
    theme.dart / util.dart / nav.dart / providers.dart
  pages/                       登录、RootShell、4 个 tab、仓库/目录/文件/提交/Issue/PR
  widgets/                     通用组件、Markdown、代码视图、Diff 视图、分页列表
tool/
  verify.dart                  针对真实 Gitea 接口的模型 / diff 解析验证脚本
  icon.html                    启动图标生成模板
  flutter-mirror.sh            切换本地项目到国内镜像源（sh / CI）
  flutter-mirror.ps1           切换本地项目到国内镜像源（Windows PowerShell）
test/widget_test.dart          组件测试
```

## 本地构建

```bash
flutter pub get
flutter test
flutter build apk --release
# 产物：build/app/outputs/flutter-apk/app-release.apk
```

环境：Flutter 3.50.x（Dart 3.14）、JDK 17、Android SDK Platform 36 / 35、build-tools 36.0.0。

国内网络访问官方源较慢时，可执行一次镜像切换脚本，把**当前本地项目**的 Gradle wrapper、Gradle / Maven 仓库、pub 与 Flutter 产物下载源持久切到国内镜像；之后直接执行 `flutter pub get`、`flutter build` 即可使用镜像。仓库默认提交的仍是官方源，GitHub 等海外环境无需运行脚本。

```bash
# Linux / macOS / Git Bash（也适用于 CI；GitHub Actions 会写入 GITHUB_ENV）
sh tool/flutter-mirror.sh
# 若要在当前 shell 立即生效（尤其是点源方式）：
. tool/flutter-mirror.sh
```

```powershell
# Windows PowerShell；会持久写入用户环境变量，并修改当前仓库的 Gradle wrapper 地址
powershell -ExecutionPolicy Bypass -File tool\flutter-mirror.ps1
# 若要在当前 PowerShell 窗口立即生效：
. .\tool\flutter-mirror.ps1
```

切换后的状态：`android/gradle/wrapper/gradle-wrapper.properties` 的 `distributionUrl` 改为腾讯云 Gradle 镜像；仓库根目录写入被忽略的 `.giteax-mirror` 标记；`~/.gradle/init.d/giteax-flutter-mirror.gradle` 按该标记为本项目重定向 Gradle / Maven 仓库（含 Flutter 内置 Gradle 插件构建）；`PUB_HOSTED_URL` / `FLUTTER_STORAGE_BASE_URL` 指向国内镜像。恢复官方源：

```bash
sh tool/flutter-mirror.sh off
```

```powershell
powershell -ExecutionPolicy Bypass -File tool\flutter-mirror.ps1 -Off
```

切换只会改动本地环境（其中 `gradle-wrapper.properties` 会出现在本地 `git diff` 中，请勿提交镜像地址）；可用 `status`（PowerShell 为 `-Status`）查看当前状态。

## 已知边界

- 当前版本聚焦浏览阅读：发帖、评论、合并 PR、改文件、星标等写操作尚未实现（通知已读除外）。
- release 包当前使用模板的 debug 签名，个人安装可用；上架或长期分发需替换为正式签名。
- 大文件（> 约 1 MB 且服务端不返回 content）与二进制文件只显示占位提示；图片在 content 为空时回退到 raw 地址 + Token 请求头加载。
- 仓库 / Issue 描述里的相对图片链接可能无法在客户端内解析（依赖服务端返回的 Markdown 图片地址）。
