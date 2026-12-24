# giteax

面向自托管 Gitea 的只读 Android 客户端（Flutter）。交互对标 GitHub Android：底部 4 个 tab 直达，仓库内顶部 tab 平铺；v1 只做浏览，不写入仓库内容。

## 功能（v1）

- 登录：服务器地址（支持自定义端口 / HTTP 明文 / 自签证书）+ Personal Access Token 校验；Token 存于 `flutter_secure_storage`
- 多实例 / 多账号：已保存账号列表（`core/accounts.dart`，按 `server#login` 区分）持久化于安全存储，可在「我的」页或登录页一键切换（切换前校验 Token，失败不改变当前会话），支持添加账号与移除账号；退出登录会移除当前账号并清空本机 Token 与本地记录，其他已保存账号保留
- 首页：未读通知摘要、最近访问、按更新时间排序的「我的仓库」
- 仓库：我的仓库（按组织分组）、服务端搜索、全部 / 最近访问过滤
- 仓库详情 5 个 tab：代码 / 提交 / Issues / PR / 关于
  - 代码：分支切换、最新提交、目录浏览、README 预览
  - 文件：Markdown 渲染、代码高亮（C/Dart/JS/TS/Python/Go/Rust/Java/Kotlin/Shell/YAML/JSON/SCAD/CMake 等）、图片预览、二进制提示、只读展示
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
  flutter-mirror.ps1           临时切换镜像源执行 Flutter 命令（退出恢复默认配置）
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

国内网络访问官方源较慢时，可使用镜像脚本；它只在本次执行期间临时替换 Gradle / Maven / pub 下载源，退出时自动恢复，不修改仓库默认配置：

```powershell
powershell -ExecutionPolicy Bypass -File tool\flutter-mirror.ps1
```

默认构建 debug APK；也可用 `--%` 传入其他 Flutter 命令（如 `--% analyze --no-pub`）。若本机 Gradle 的代理配置不可用，可加 `-NoGradleProxy` 临时跳过。

## 已知边界

- 只读：不支持发帖、评论、合并 PR、改文件、星标等写操作（通知已读除外）。
- release 包当前使用模板的 debug 签名，个人安装可用；上架或长期分发需替换为正式签名。
- 大文件（> 约 1 MB 且服务端不返回 content）与二进制文件只显示占位提示；图片在 content 为空时回退到 raw 地址 + Token 请求头加载。
- 仓库 / Issue 描述里的相对图片链接可能无法在客户端内解析（依赖服务端返回的 Markdown 图片地址）。
