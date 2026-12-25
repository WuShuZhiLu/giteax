# 更新日志 / Changelog

[English](./CHANGELOG.en.md)

记录 Giteax 各版本面向用户的主要变更。尚未发布的内容累积在 `## Unreleased`；发版时将其改为 `## vX.Y.Z - YYYY-MM-DD`，并在上方新建空的 `## Unreleased`。

## Unreleased

## v0.1.0 - 2026-12-25

### 新增

- 面向自托管 Gitea 的移动客户端（Flutter）：支持自定义服务器与端口、Personal Access Token 登录、保存多个账号并切换 / 移除、简体中文 / English 界面、深色 / 浅色 / 跟随系统主题
- 首页待办中心：未读通知摘要（支持一键已读）、分配给我的 Issue / PR、待我评审、CI 失败、最近访问与我的仓库
- 仓库浏览：代码（分支 / 标签切换、目录、README 预览、文件搜索、行内搜索与复制）、提交列表与 diff（文件折叠、按可视行懒加载）、Blame、文件历史与行号永久链接
- Issues / PR：状态 / 标签 / 作者 / 指派人筛选、时间线、评论与编辑、新建工单、带评论关闭、本地草稿、Markdown 编辑器、PR 评审与行内评论、合并（merge / squash / rebase）、新建 / 删除分支、请求评审人、并排 diff 与忽略空白
- 发布与 Wiki：仓库发布页（说明、附件、标签列表）与只读 Wiki 浏览
- 提交状态与 Actions：提交检查状态、运行列表、任务与日志查看、重跑与取消运行
- Actions 手动触发与快捷重跑：在 Actions 页选择工作流文件与分支触发 `workflow_dispatch`（暂不支持 inputs），运行列表可直接重跑已结束的运行；README 功能列表同步说明（`bcea0c6`）
- Markdown 阅读：同实例链接直达应用内页面、外部链接交给系统浏览器；仓库相对图片带鉴权加载；图片与 SVG 全屏缩放预览；常见内嵌 HTML 渲染
- 全局搜索：仓库 / Issue / PR 范围切换、服务端搜索、搜索历史与输入防抖；按路径 / 文件名搜索仓库文件
- 通知中心与后台提醒：按仓库分组、未读筛选、左滑标为已读；后台周期轮询并按设置的间隔与免打扰时段发送系统通知
- 组织与多账号：组织资料与成员列表、账号切换与移除、登录页账号列表与添加账号模式
- 兼容旧版 Gitea：能力探测与负缓存，接口不支持时自动隐藏入口或降级到浏览器 / 只读回退
- 「我的」页与「关于」弹窗按原型重做：用户信息（头像、管理员标记、切换账号弹层、退出登录）、服务器信息（地址 / 版本 / 连接状态 / Token 权限）、分组应用设置（外观与语言、通知、数据：清除搜索历史与本地草稿入口）与关于弹窗（自绘 Giteax 图标、开发版版本行、检查更新、Git 仓库 / 问题反馈 / Star 支持链接）；展示品牌统一为 Giteax（`2d45885`）
- 通知页「全部已读」按钮始终显示（无未读时禁用），一键将全部通知标为已读并提示结果；应用图标更换为绿色圆角底 + 白色茶包标签的自绘 Giteax 标识，同步原型、关于弹窗、启动图标与 README 截图（`3902ad1`）

### 修复

- 修复点击 Markdown 相对超链接报 `object does not exist`：百分号编码的中文 / 空格文件名不再被二次编码，相对链接、根相对链接与同实例网页链接均可直达应用内页面
- 修复仓库代码页 README 预览点击无响应：整卡可点，并新增可点击的「查看全文」按钮
- 修复首次安装时服务器为空导致停在启动页；有已保存 Token 时在启动页自动登录，Token 失效自动清除，网络 / 服务器错误保留 Token 供重试
- 修复列表分页在客户端过滤或服务端压缩 `limit` 时提前停止翻页、漏数据的问题
- 修复 diff / README 等接口在旧版 Gitea 上不可用时错误显示「没有可显示的差异」或静默失败，改为明确提示与降级
- 登录未带协议时优先尝试 HTTPS，失败且开启「允许 HTTP 明文」时才回落到 HTTP
- 仓库列表、首页最近访问与底部导航的仓库图标改用与原型相同的 SVG 路径（`e7afa8d`）
- 应用图标主体整体上移，并重新生成原型、README 图标与 Android 各密度启动图标（`9a3724e`）
- 启动页跟随已保存主题或系统主题，读取本地偏好后立即刷新（`1a832e7`）

### 优化

- 代码视图与 Diff 改为按可视行懒构建，大文件不再一次性铺开数千行；Diff 单文件块限制高度并支持折叠
- 新增进程内只读缓存与骨架屏占位，切页更快，下拉刷新可强制刷新
- 仓库页筛选（范围 / 全部 / 最近访问）默认折叠到筛选按钮，减少对列表的遮挡；补齐组织入口
- 修复长分支名导致代码 / 提交页顶部溢出；移除界面与文档中的「只读模式 / v1 只读」等占位文案
- 全部界面文案完成中英文国际化，语言切换即时生效
- 「关于」弹窗改为读取构建时的应用版本号（`pubspec.yaml` 的 `version`），显示如 `0.1.0+1`；release 构建不再显示「开发版 / 不绑定发布版本」，debug 构建保留「开发版」标记（`0937e68`）
- 应用内品牌统一为 GiteaX：标题、关于弹窗、我的页、通知渠道名、图标语义与 Android 应用名保持一致（`98e9c97`）

### 文档

- 新增中英文更新日志（本文件）
- 更新可点击原型 `giteax-prototype.html`：对齐 Flutter 实现的仓库页与「我的」页信息架构，重做居中悬浮的「关于」弹窗，使用虚构演示数据与自绘 Giteax 图标，不绑定固定发布版本
- 精简双语 README：`README.md` 默认英文、`README.zh-CN.md` 为简体中文，顶部可切换；只保留简介、截图、功能、安装、Token 权限与许可证，附原型渲染的界面截图（`docs/screenshots`），不绑定固定发布版本（`3902ad1`）
- 产品文案统一为「面向自托管 Gitea 的移动客户端」；README 说明目前只提供 Android 版，可基于 Flutter 自行移植到 iOS（`84052ff`）
- 中英文 README 的界面截图改为三屏 banner（亮色首页 / 深色启动页 / 深色关于弹窗），删除旧裁切截图；补充本地 keystore 生成与 `key.properties` 配置、CI Secrets 表格，Token 权限说明改为推荐授予、按需选择（`59372f9`）

### 其他

- 新增 GitHub / Gitea 各一套 CI：PR 与手动触发测试（`flutter analyze` / `flutter test`），推送 `v*` 标签或手动触发构建 release APK
- Release 自动附上 APK、`.sha256` 校验文件与中英文 Changelog 说明；提供版本段落提取与 Release 说明生成脚本
- Release 改为固定发布密钥签名：本地读取 git 忽略的 `android/key.properties`，GitHub / Gitea 工作流从 `ANDROID_KEYSTORE_BASE64` / `ANDROID_KEYSTORE_PASSWORD` / `ANDROID_KEY_ALIAS` / `ANDROID_KEY_PASSWORD` 恢复同一 keystore；未配置签名时构建直接失败，不再退回 debug 签名，后续版本可直接覆盖安装（`a9bbaa0`）
- 补齐单元 / 组件测试与旧版 Gitea 兼容用例；Gitea 工作流支持国内镜像与镜像切换脚本
- Gitea build 工作流安装 JDK 17 改为始终从清华 TUNA 的 Adoptium 镜像下载，不再通过 setup-java 访问 GitHub（`88a2900`）
- Gitea build 工作流补充从腾讯云镜像安装 Android SDK / NDK / CMake 的步骤（`f1ad40b`）
- Gitea build 工作流改用 Docker Hub 镜像 `gmeligio/flutter-android:3.50.4`（Flutter 3.50.4 / Android SDK 36 / JDK 21 / Gradle 缓存），仅保留 Node（npmmirror）与 platform 35（腾讯镜像）补装步骤（`f665fbd`）
- GitHub Test / Build 工作流同样改用 `gmeligio/flutter-android:3.50.4` 容器，不使用国内镜像源（`8017759`）
- Gitea 手动构建通过 `actions/upload-artifact@v4` 上传 APK 与 `.sha256`，可在运行页下载（`b27d33a`）
- Release 说明追加版本区间内全部 commit 记录（上一个 `v*` 标签到当前标签；首个版本列出全部），构建工作流拉取完整历史与标签（`5823c29`）
- GitHub 容器任务中的 build 步骤显式使用 `bash`，修复 `sh` 下 `pipefail` / 间接变量展开失败（`3c99d34`）
