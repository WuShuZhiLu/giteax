# 更新日志 / Changelog

[English](./CHANGELOG.en.md)

本文件由维护者主动编写；发布流程只引用本文件对应版本的内容作为 Release 说明。

格式说明：

- 流程：**先 commit 代码，再在下一次提交里把这次提交的变更写进 `## Unreleased`**，条目末尾标注对应提交的短 hash。
- `## Unreleased` 永远在最上方：目前尚未发布任何版本，变更一直累积在这里；条目可绑定 issue 与 commit。
- 到要发版时，把 `## Unreleased` 改名为 `## vX.Y.Z - YYYY-MM-DD`，再在它上方新建一个空的 `## Unreleased`。
- 条目按类型分组：新增 / 修复 / 优化 / 文档 / 重构 / 其他。
- 条目末尾的 `短 hash` 为对应提交；issue 用 `#N` 标注。

## Unreleased

### 新增

**仓库与工程**

- 初始化本地 Git 仓库：`master` 仅保留空 README 与 MIT 协议，全部开发内容进入 `develop`（`67a52b4`）

**客户端**

- 面向自托管 Gitea 的 Android 客户端（Flutter）：登录（自定义端口 / HTTP 明文 / 自签证书 + Personal Access Token）、首页（未读通知摘要 / 最近访问 / 我的仓库）、仓库（按组织分组、服务端搜索、最近访问）、通知（单条与全部已读）、我的（主题切换 / 连接开关 / 退出登录）（`ba01577`）
- 仓库详情 5 个 tab：代码（分支切换、目录、README 预览）、提交（分页、详情与 unified diff）、Issues / PR（状态过滤、详情与评论、PR 对话 / 提交 / 文件）、关于（`ba01577`）
- 文件阅读：Markdown 渲染、轻量语法高亮（C/Dart/JS/TS/Python/Go/Rust/Java/Kotlin/Shell/YAML/JSON/SCAD/CMake 等）、图片预览、二进制与大文件占位（`ba01577`）

**Markdown 链接**

- 新增 `core/links.dart` 链接解析：同实例的仓库 / Issue / PR（含 `files`、`commits` 子页）/ 提交 / `src/branch|tag|commit` 链接直接跳应用内页面；仓库内相对路径按当前文件目录解析；其余 http(s) 与 mailto 走外部（`8df23c4`）
- Markdown 渲染接入链接上下文（文件页、关于页 README、Issue / PR 正文与评论）：内部链接直达，外部链接改用系统浏览器打开，失败时回落为复制链接；无上下文的场景保持原复制行为（`8df23c4`）
- 目录页发现目标其实是文件时自动转到文件页，承接链接解析无法预判文件/目录的情况（`8df23c4`）
- 新增依赖 `url_launcher ^6.3.3`；新增 `links_test`、`markdown_links_test`（`8df23c4`）

**Markdown 图片**

- 新增 `resolveMarkdownImage`：仓库内相对图片按当前文件目录解析为 `api/v1/repos/.../raw/...` 地址；同源绝对图片与根相对图片（如 `/attachments/...`）请求带 Token，外域图片不发送 Token（`87ec263`）
- `MarkdownView` 接入 `imageBuilder`，文件页、关于页 README、Issue / PR 正文与评论的图片统一走新逻辑；加载失败显示占位与 alt 文本（`87ec263`）
- 新增 `markdown_image_test` 并补充 `links_test` 图片解析用例（`87ec263`）

**通知中心**

- 通知列表按仓库分组并显示各组未读数；头部新增「全部 / 未读」筛选 chip，未读清空时显示空态（`3f459de`）
- 未读通知支持左滑「标为已读」，标已读后原地更新样式并保留条目（`3f459de`）
- 新增 `notif_tab_test` 覆盖分组计数、筛选切换、未读空态与左滑标已读（`3f459de`）

**代码浏览 · 分支与标签**

- 代码页「切换分支 / 标签」面板同时列出分支与标签，选中标签后按该 ref 浏览代码、提交与关于页（`ae3e1e4`）
- 新增 `api.tags()` 循环拉取标签名；标签接口失败（旧版或无权限）时自动忽略，仅显示分支（`ae3e1e4`）
- 新增 `branch_tag_test` 覆盖标签列表、选中标签返回与标签接口失败降级（`ae3e1e4`）

**Diff 阅读**

- Diff 文件块支持点击标题栏折叠 / 展开该文件的差异，各文件块互不影响，标题栏带展开状态图标（`0dedb38`）
- 新增 `diff_view_test` 验证折叠与再展开（`0dedb38`）

**首页待办与全局搜索**

- 新增 `api.issueSearch`（`GET /repos/issues/search`），支持 `state` / `type` / `assigned` / `q`；旧版 Gitea 不识别 `type` 时去掉该参数并在客户端按 `pull_request` 过滤，`Issue` 增加 `repoFullName` 字段（`f3baeee`）
- `Session` 增加 `todos` 状态与 `refreshTodos()`（分配给我且开放的 Issue / PR），登录、启动与下拉刷新时加载，退出时清空（`f3baeee`）
- 首页新增「待处理通知」（最多 5 条未读，点击标已读并直达详情）与「待办 · 分配给我」区块；通知跳转提取为 `core/nav.dart` 的 `openNotification`，首页与通知页共用（`f3baeee`）
- 新增 `home_todo_test`、`issue_search_test`（`f3baeee`）

**全局搜索**

- 搜索页新增「仓库 / Issue / PR」范围切换；Issue / PR 调用全局 `issueSearch(q, state=all, type=...)`，结果行显示状态与所属仓库，点击直达对应详情（`e74cf2d`）
- 切换范围时用 `scope + query` 作为防竞态键，避免旧请求覆盖新结果；空查询保留仓库的「全部 / 最近访问」筛选（`e74cf2d`）
- 新增 `global_search_test`（`e74cf2d`）

**Issue / PR 多维筛选**

- `Issue` 与 `Pull` 模型补充 `labels` / `assignees` 字段（旧版只有单个 `assignee` 时自动回退）；新增 `api.issuesAll` / `api.pullsAll` 循环拉全量（`ace65e3`）
- 实测 Gitea 28.5.0 会忽略 `labels` / `assignee` 查询参数，因此改为全量拉取后客户端筛选：新增 `core/filters.dart`（状态、标签 AND 多选、作者、指派人）与筛选面板 `issue_filter_sheet.dart`（`ace65e3`）
- Issues / Prs tab 头部增加筛选按钮与结果计数，状态切换无需重新请求；新增 `issue_filter_test`（`ace65e3`）

**事件时间线**

- 新增 `TimelineEvent` 模型与 `api.timeline`（`GET /repos/{o}/{r}/issues/{n}/timeline`），覆盖评论、关闭/重开/合并、标签、指派、标题变更、里程碑与引用事件（`f6a3ee8`）
- 新增 `TimelineView`：评论复用 `CommentCard`（含 Markdown 与链接上下文），其余事件渲染为带操作人和时间的紧凑行；Issue 页与 PR 对话页优先显示时间线，旧版不支持时自动回退 `/comments`（`f6a3ee8`）
- 新增 `timeline_test` 覆盖事件渲染、时间线优先与旧版降级（`f6a3ee8`）

**PR 文件已读标记**

- `Session` 新增 `prViewedFiles` 本地记录（按 `server + owner/repo#number` 隔离，持久化到 SharedPreferences，登录/退出清空）；只记本地、不调用写接口（`f9897b4`）
- `DiffView` 新增 `viewedPaths` / `onToggleViewed`：已读文件默认折叠、标题弱化，标题栏复选框切换已读状态；PR 文件 tab 显示「已读 X / N」进度并实时刷新（`f9897b4`）
- 新增 `pr_viewed_test`（`f9897b4`）

**多实例 / 多账号**

- 新增 `SavedAccount` 模型（`core/accounts.dart`），以 `server#login` 作为唯一 id，账号列表整体以 JSON 存入 `flutter_secure_storage`（`b64e918`）
- `Session` 新增 `accounts` / `activeAccountId`，登录或启动校验成功后自动记住当前账号；`switchAccount` 先验证目标 Token 再切换会话并清空旧账号状态，失败时保持原账号不变；`removeAccount` 移除账号（移除当前账号时同步登出）（`b64e918`）
- 「我的」页新增账号区块：展示已保存账号与「当前」标记，点击切换、可确认移除，并支持进入登录页添加账号；登录页新增已保存账号列表与 `/login?add=1` 添加模式（新增账号时不再被重定向回首页），同时展示返回按钮（`b64e918`）
- 「我的」页修改「信任自签证书 / 允许 HTTP 明文」时同步回写当前已保存账号，避免切换账号后丢失设置；退出登录确认文案明确会移除当前账号并保留其他已保存账号（`b64e918`）
- 新增 `accounts_test`：覆盖模型 JSON 往返、切换成功/失败、移除账号、开关回写、「我的」页账号切换/添加入口与登录页账号切换（`b64e918`）

**账号切换体验**

- 「我的」页与登录页切换账号时，目标行显示「正在验证并切换…」与行内 spinner，其余账号行弱化并禁用点击，切换期间重复点击不会发起第二次请求（`5ab25f2`）
- 切换返回 401/403 时弹出「Token 已失效」对话框，可直接移除失效账号或取消；弹窗前先结束加载态，避免 spinner 阻塞交互（`5ab25f2`）
- 补充 `accounts_test`：切换中加载态与防重复请求、失效 Token 弹窗移除、登录页失效 Token 移除（`5ab25f2`）

**阅读增强**

- 代码视图头部新增搜索：大小写不敏感，匹配行与匹配片段高亮，显示「当前 / 总数」，上下箭头跳转并自动滚动到对应行，关闭搜索清空状态（`7536c2d`）
- 代码视图头部新增「复制代码」按钮：一键复制当前展示代码并提示复制的行数（`7536c2d`）
- 新增 `ImagePreviewDialog` / `showImagePreview`（`widgets/image_viewer.dart`）：全屏黑色背景、`InteractiveViewer` 双指缩放（1–5 倍）、顶部说明与关闭按钮，带加载与失败占位（`7536c2d`）
- Markdown 图片（README / Issue / PR / 评论）与文件页图片支持点击全屏预览，文件页图片增加放大镜角标提示（`7536c2d`）
- 新增 `reading_enhance_test`：覆盖文件内搜索高亮/计数/上下跳转、复制代码、Markdown 图片与文件页图片的全屏预览（`7536c2d`）

**搜索增强**

- `Session` 新增全局搜索历史 `searchHistory`（本机 SharedPreferences 保存，去重置顶、最多 12 条，支持 `recordSearch` / `clearSearchHistory`）；仅在回车提交、点击历史或点击搜索结果时记录，输入防抖搜索不记录（`ebe350f`）
- 全局搜索页空查询时展示搜索历史 chip 与「清除」入口，点击历史 chip 回填查询并重新搜索；`RepoRow` 支持自定义 `onTap`，便于点击结果时记录历史（`ebe350f`）
- 新增 `GiteaApi.treeRecursive`（`GET /repos/{o}/{r}/git/trees/{ref}?recursive=1`）：只返回 blob 文件条目，按 `page` / `per_page` 自动翻页并按路径去重，兼容忽略分页参数的旧版本（`ebe350f`）
- 新增文件搜索页 `FileSearchPage`（路由 `/repo/:owner/:name/files`）：按路径 / 文件名多关键字过滤（空格 AND、大小写不敏感），点击结果直达文件页；接口不支持时明确提示（`ebe350f`）
- 代码 tab 分支行与目录页 AppBar 新增「搜索文件」入口；新增 `search_enhance_test` 覆盖历史持久化/上限/清除、文件树接口、文件搜索过滤/跳转/降级提示与两个入口（`ebe350f`）

**界面、筛选与组织**

- 登录页新增 HTTPS / HTTP 协议选择，两种协议使用相同的地址占位提示，预填上次服务器地址并显示自动登录错误与重试（`030f0ee`）
- 仓库页搜索范围与列表筛选（全部 / 最近访问）默认折叠到筛选按钮后，减少对列表的遮挡（`030f0ee`）
- 仓库页新增组织入口，组织页展示组织资料与组织下仓库并支持刷新重试（`030f0ee`）
- 移除界面、文档中的“只读模式 / v1 只读”等宣传文案与星标占位按钮；修复长分支名导致的代码 / 提交 tab 顶部溢出（`030f0ee`）
- 首页通知区块加载失败时显示错误与重试；新增 `orgs_test` 并更新登录页、筛选与文件页相关测试（`030f0ee`）
- 组织页新增成员列表：通过 `GET /orgs/{org}/members` 分页加载并以头像 + 名称展示，成员接口不可用时不影响组织资料与仓库显示（`3b1dfee`）

**国际化**

- 新增 key 索引的 `core/l10n.dart` 中英文资源表与命名占位符，接入 `Session.localeMode` / `effectiveLang` / `setLocaleMode`（跟随系统 / 简体中文 / English），「我的」页可切换语言并即时重建界面（`bbc0cb0`）
- 登录、首页、仓库、组织、通知、工单 / 合并请求、提交、文件、弹窗、错误与相对时间等全部界面文案迁移为 key（Issue=工单，PR=合并请求）；补齐英文翻译（`bbc0cb0`）
- 测试固定中文 locale，新增 `i18n_test` 覆盖中英文资源表 key 与占位符一致性、语言切换及英文登录页 / Diff 文案（`bbc0cb0`）

**文档阅读**

- Markdown 图片、文件页与全屏预览支持渲染 SVG：按 `.svg` 路径或字节头识别，使用 `flutter_svg`，保留同源鉴权请求头、加载占位与失败提示（`f4af8fc`）
- Markdown 支持常见内嵌 HTML 子集：`img`、`a`、`br`、`hr`、`details/summary`、`kbd`、`b/strong`、`i/em`、`code`、`sub/sup` 与简单表格 / 列表转换为 Markdown 渲染；移除 `script/style`，`iframe` 转为浏览器外链；围栏代码块内 HTML 保持原样；新增 `markdown_html_test`（`476ea96`）

**写操作**

- 工单与合并请求支持发表评论；工单支持关闭 / 重新打开，合并请求支持合并（带确认框）；仓库工单列表新增「新建工单」入口与新建页面（标题 + 描述）（`b0096d9`）
- 新增 `createComment` / `setIssueState` / `createIssue` / `mergePull` 接口方法与中英文文案；新增 `write_ops_test` 覆盖写接口请求与工单页评论 / 关闭交互（`b0096d9`）

**Issue / PR 编辑、分拣与草稿**

- 新增服务端能力负缓存 `core/capabilities.dart`（对 404/405/501 做会话级标记并在登录 / 切换账号时重置）与本地草稿存储（按服务器 + 目标隔离，最多 60 条，新建工单、评论输入自动保存与恢复，提交成功后清除）（`5e597e5`）
- 新增 `MarkdownEditor`：加粗 / 斜体 / 行内代码 / 标题 / 列表 / 引用 / 链接工具栏与编辑 / 预览切换，用于工单编辑、新建工单等场景（`5e597e5`）
- 新增编辑页 `EditIssuePage`：可修改 Issue / PR 的标题、正文、状态、标签、指派人、里程碑与截止日期；标签 / 里程碑 / 指派接口不支持时自动隐藏对应区块；工单页与 PR 页均提供编辑入口（`5e597e5`）
- 支持修改 / 删除自己的评论（时间线评论与回退评论列表均可），支持「带评论关闭」工单（先发评论再改状态），详情页展示指派、里程碑与截止日期（`5e597e5`）
- 新增 `edit_triage_test` 覆盖能力探测、草稿、编辑 / 评论 / 标签里程碑指派 API、编辑页保存、菜单进入编辑刷新、评论改删、带评论关闭、新建工单草稿与 MarkdownEditor（`5e597e5`）

**PR 合并、分支与评审**

- 合并对话框支持 merge / squash / rebase、合并标题与说明、合并后删除源分支；PR 不可合并时显示冲突提示并禁用确认；分支面板支持新建分支（从当前 ref）与删除非默认分支，接口不支持时自动隐藏入口（`2835eae`）
- PR 评审闭环：提交评论 / 批准 / 请求修改评审（说明自动草稿，成功后清除）；对话页展示评审记录卡片；diff 行可添加行内评论并随评审一并提交，已有行内评论挂到对应行下方，过期评论附在文件块末尾（`2835eae`）
- 新增请求评审人入口（按服务端支持情况显示）；PR 文件 tab 新增路径筛选、并排视图与忽略纯空白变更开关（`2835eae`）
- 新增 `pr_merge_review_test` 覆盖分支 / 评审 / 请求评审人 / 合并 API 请求体、合并对话框、冲突禁用、批准评审、行内评论、请求评审人与分支面板新建 / 删除（`2835eae`）

**提交状态与 Actions**

- 新增提交状态 / Actions 模型与接口：合并状态、状态列表、运行列表、任务列表、任务日志、重跑运行与取消运行（`83eca58`）
- 提交详情页与 PR 头部 / 合并对话框展示检查状态；提交列表按行懒加载合并状态徽标；接口不支持时静默隐藏并记录能力（`83eca58`）
- 新增 Actions 页面与入口：运行列表（状态 / 事件 / 分支 / 时间）、运行详情与任务列表、任务日志查看（复制、超长截断）、重跑与取消运行；API 不支持时提示并可跳浏览器打开（`83eca58`）
- 新增 `ci_actions_test` 覆盖模型解析、状态 / Actions API、提交页检查状态与降级、PR 头部与合并框状态、提交行徽标、Actions 列表 / 日志 / 重跑 / 取消与不支持降级（`83eca58`）

**代码溯源与 Diff 阅读**

- 新增 `BlameLine` 模型与宽松的响应解析、`api.blame` 接口；新增 Blame 页按连续提交分段展示作者 / 提交 / 行文本，点击提交头进入提交详情，接口不支持时降级为浏览器打开并记录能力（`466ba40`）
- 新增单文件历史页：`commitsPage` 支持 `path` 过滤，文件页菜单提供「追溯（Blame）」与「文件历史」入口，历史列表带提交状态徽标（`466ba40`）
- 代码视图行号支持点击复制 commit 级永久链接（`…/src/commit/{sha}/{path}#Lx`），文件页解析当前 ref 的最新提交用于生成链接（`466ba40`）
- PR 文件页新增「跳转到文件」面板（全部文件 / 单文件快速定位）与路径筛选输入；并排视图、忽略纯空白变更开关接入 Diff 视图（`466ba40`）
- 新增 `provenance_test` 覆盖 blame 解析、Blame 页渲染 / 跳转提交 / 降级、行号永久链接、文件历史 path 过滤与 Blame 入口、PR 并排视图 / 忽略空白 / 跳转文件（`466ba40`）

**首页自适应、发布与 Wiki**

- 首页新增「待我评审」与「CI 失败」区块：`Session` 遍历最近 / 我的仓库（评审最多 8 个、CI 最多 6 个）汇总 `requested_reviewers` 含当前用户的开放 PR 与默认分支最新提交检查失败；列表为空时整块隐藏，单人部署保持安静（`f95330c`）
- 新增发布页：展示 Release 标题 / 标签 / 作者 / 时间、预发布与草稿标记、Markdown 说明与附件（大小、下载次数，点击用浏览器打开），下方列标签并可跳转对应提交；接口不支持时降级到浏览器（`f95330c`）
- 新增 Wiki 只读浏览：页面列表与 Markdown 页面渲染，页面内容接口不支持时提示并跳转浏览器（`f95330c`）
- 仓库页更多菜单新增「发布」与「Wiki」入口及路由；移除首页残留的占位提示；新增 `home_releases_wiki_test`（`f95330c`）

**后台通知轮询**

- 新增 `core/notification_poller.dart` 纯逻辑：首次轮询只建立基线不补发历史未读；后续只提醒新的未读通知并排除本地已读；已见集合上限 500；支持跨午夜免打扰时段；通知点击路由与通知页一致（`9392e24`）
- 接入 `workmanager` 与 `flutter_local_notifications`：后台周期任务读取本地偏好与安全存储 Token 后拉取通知，经统一通道发送系统通知并记录已见；新增 `NotificationScheduler` 在开启 / 间隔变化 / 关闭 / 登出时注册、更新或取消周期任务；`SystemNotifications` 封装通道创建、Android 13+ 通知权限申请、启动参数与点击 payload 跳转（`9392e24`）
- 「我的」页新增通知设置：后台通知开关、检查间隔（15 / 30 / 60 分钟）、免打扰时段开关与起止时间选择，并提示系统电池优化与局域网 / VPN 访问注意事项（`9392e24`）
- `Session` 新增通知偏好持久化、变化回调与后台会话加载 `loadForBackground`；Android 清单添加 `POST_NOTIFICATIONS` 权限，启用 core library desugaring（`9392e24`）
- 新增 `background_notify_test` 覆盖轮询基线 / 去重 / 上限 / 免打扰 / 路由、`processBackgroundPoll`、通知偏好读写与回调、「我的」页设置交互；并使用 debug APK 构建验证 Android 原生插件与 desugaring 配置（`9392e24`）

**持续集成**

- 新增 GitHub / Gitea 各一套分离的 CI 工作流：`test.yml` 在 PR 时自动执行 `flutter pub get`、`flutter analyze`、`flutter test`，其余时候手动触发；`build.yml` 在推送 `v*` 标签时自动构建 release APK 并创建 Release（附带 APK 与 `CHANGELOG.md` 版本说明），手动触发仅构建、不发布（`7ae4074`）
- Gitea 工作流使用国内镜像源（`PUB_HOSTED_URL` / `FLUTTER_STORAGE_BASE_URL` 环境变量，并在步骤内执行 `tool/flutter-mirror.sh` 切换 Gradle wrapper 与 Maven 仓库镜像）；Gitea 侧 `actions/cache` 兼容性因 runner 而异，默认关闭 Flutter SDK 缓存（`7ae4074`）
- 新增 `tool/extract-changelog.sh`，按 tag 从 `CHANGELOG.md` 提取版本段落，供 GitHub / Gitea 的 Release 步骤共用（`7ae4074`）
- Release 产物补齐校验与说明：构建后生成 `giteax-<tag>.apk.sha256` 并随 APK 一起上传 / 作为 Release 附件；新增 `tool/build-release-notes.sh` 生成 Release 说明，顶部提示当前 APK 未使用正式发布签名、需对照 `.sha256` 校验，并把中英文 CHANGELOG 对应版本段落分别放进可折叠的 `<details>` 区块（`eb1f03a`）

### 优化

- 代码视图与 Diff 改为按可视行懒构建（`ListView.builder` + 固定行高）：大文件不再一次性铺开数千行 widget，滚动时仅构建可见窗口；代码页支持下拉刷新（`635f9e8`）
- Diff 单文件块限制最大高度 360px 并在块内滚动，折叠时释放行构建；`FilePage` 代码分支改为 `Column + Expanded`，消除嵌套垂直滚动（`635f9e8`）
- 新增 `code_view_virtual_test` 并扩展 `diff_view_test`：验证 5000 行 / 500 行 diff 的构建数量、手势滚动、末行可达与折叠后释放（`635f9e8`）

- 新增进程内响应缓存 `core/cache.dart`（TTL 90 秒、LRU 160 条、按 server / token / path / query 隔离），仅缓存仓库元数据、目录、文件内容、分支与标签、提交详情和 diff；通知与 Issue / PR 列表保持实时，登录或退出时自动清空（`5a236eb`）
- 文件、目录、提交、代码页、关于页与 PR 文件页首次加载改用 `SkeletonView` 骨架占位，替换整页 spinner；下拉刷新时清空缓存强制重拉（`5a236eb`）
- 新增 `cache_test` 覆盖 LRU 淘汰、TTL 过期、命中、强刷与实时接口不缓存（`5a236eb`）

### 修复

**Markdown 链接与图片**

- 修复点击文档（Markdown）里的相对超链接跳转报 `object does not exist`：`Uri.path` 保留百分号编码，中文/空格文件名（如 `00-AI%E4%B8%8E...md`）被拼进路由后再次编码成 `%25E4...`，请求到仓库内不存在的路径；改为用已解码的 `pathSegments` 解析相对 / 根相对链接与图片地址，只编码一次，并补充百分号编码链接/图片及点击跳转测试（`1e510e7`）

**启动与登录**

- 修复首次安装打开应用停在启动页：`server` 为空时 `_makeDio` 使用相对 `baseUrl` 构造 Dio 抛异常，导致 `init()` 在设置 `ready` 前失败；空服务器改用占位地址（`8e91379`）
- 保留启动页，但只用于读取本地偏好与加密存储中的 Token（均带超时）；有已保存 Token 时在启动页内调用 `/user` 自动登录，成功直接进入主页，失败进入登录页显示错误并可重试（`8e91379`）
- 登录态只由服务器响应决定，不再信任本地缓存的用户或登录标记；Token 失效（401/403）会自动清除已保存的 Token，网络或服务器错误则保留 Token 供重试（`8e91379`）
- 新增 `startup_test`：覆盖首次安装无请求、自动登录成功直接进首页、401 清理已保存 Token、服务器错误后重试（`8e91379`）

**差异查看与服务器版本**

- `ApiException` 增加 `unsupported` 标记（404/405/501），错误映射区分「端点不支持」与「资源不存在」，不再把接口缺失说成资源不存在（`2bbbcda`）
- 提交页与 PR 文件页的 diff 改为单独加载：服务器不支持在线差异时给出明确提示，网络错误可重试，不再静默显示成「没有可显示的差异」（`2bbbcda`）
- 登录与启动时通过 `GET /version` 记录并持久化服务器版本，「我的」页显示 Gitea 版本号（`2bbbcda`）
- 登录无协议输入优先 HTTPS、失败且允许明文才回落 HTTP 的行为补充测试（`Session.debugMakeDio` 注入）；新增 `version_compat_test`、`diff_degrade_test`（`2bbbcda`）

**分页与多版本兼容**

- 列表分页改用响应头 `X-Total-Count` 累计原始条数判定结束，修复客户端过滤 PR 后条数变少导致提前停止翻页、以及服务端压缩 `limit` 时漏数据的问题；没有该响应头时按本页原始条数兜底（`882211a`）
- 新增 `PageResult`（items / rawCount / total），`issues` / `pulls` / `commits` 提供分页版本，`PagedListView`、Issues / PR / 提交列表与 PR 提交页同步改造；`userRepos` / `branches` / `issueComments` 改为达到总数或翻到空页为止（`882211a`）
- README 改为先列根目录条目、按 `^readme(\.扩展名)?$`（忽略大小写）挑选，支持 `README.rst` / `README.txt` / `Readme.md` 等命名，不再只探测三个固定文件名；代码页与「关于」tab 共用 `api.readme()`（`882211a`）
- 新增 `api_compat_test`、`paged_list_test` 与 `fake_gitea` 测试适配器：覆盖 `X-Total-Count` 分页、服务端压缩 `limit`、PR 过滤、README 发现与 `userRepos` 合并组织仓库（`882211a`）

**仓库 README**

- 仓库代码页 README 预览改为整卡可点，并把标题右侧的静态文案换成可点击的「查看全文」按钮；此前 Markdown 的文字选择手势会吞掉外层点击，点正文没有任何反应（`0a5fe16`）
- README 预览内容包 `IgnorePointer`、由上层透明 `InkWell` 接管点击，抽为独立 `ReadmePreviewCard` 组件并补充按钮语义（`0a5fe16`）
- 新增 `readme_preview_test` 与 `readme_flow_test`：覆盖预览高度、点击正文/空白、按钮与正文跳转文件页并显示完整 README（`0a5fe16`）

**服务器地址**

- 移除硬编码的默认实例地址：`Session.defaultServer` 置空，登录页占位改为示例域名 `https://gitea.example.com`（`ba01577`）
- 登录输入未带协议时优先尝试 `https://`，连接失败且开启「允许 HTTP 明文」时再回落 `http://`（`ba01577`）
- `tool/verify.dart` 的服务器与仓库改为从环境变量 `GITEA_SERVER` / `GITEA_REPO` 读取；原型页演示域名改为 `gitea.example.com`（`ba01577`）
- 登录页组件测试改为先填服务器再校验 Token 提示（`ba01577`）

### 文档

- 新增中英文更新日志（本文件），采用 `Unreleased` 累积、发版时归档为版本的格式
- 更新可点击原型 `giteax-prototype.html`（与发布版本解耦、随开发进展更新，演示数据为虚构）：首页待办 / 待我评审 / CI 失败 / 待处理通知区块与通知筛选；Issue / PR 编辑与关闭、自己的评论操作、评审记录与评审弹层、合并弹层（合并方式 / 删除分支）；行内评审评论与 diff 控件；仓库更多菜单（Actions 运行 / 任务 / 日志、发布与 `.sha256` 附件 / 标签、只读 Wiki）；文件 Blame / 文件历史 / 行号永久链接提示；我的页通知设置与语言切换；同步更新演示 CI 工作流文件与侧边说明（`7b178c2`）
- 原型重做「我的」页信息架构与「关于」弹窗：一级分区固定为用户信息 → 服务器信息 → 应用设置 → 关于；账号操作（切换账号、退出登录）收进用户信息卡片，移除「信任自签证书」「允许 HTTP 明文」开关；用户信息展示头像、显示名、角色、@登录名与邮箱，服务器信息展示地址、Gitea 版本、连接状态与 Token 权限，应用设置按外观与语言 / 通知 / 数据分组；原关于页改为居中悬浮弹窗，含应用图标、「面向自托管 Gitea 的移动客户端」、开发版版本行（不绑定固定版本号）、检查更新、Git 仓库 / 问题反馈 / Star 支持链接（无眼睛图标，问题反馈在 Star 上方）（`dd18b52`）
- 原型仓库页对齐 Flutter 实现：标题栏改为刷新按钮，搜索框 + 清空按钮 + 折叠式筛选按钮（范围 仓库 / Issue / PR，全部 / 最近访问，移除星标筛选），补充组织横向卡片条、搜索历史、仓库 / Issue / PR 搜索与结果卡片，仓库卡片改为圆角描边样式；首页品牌改为 `Gitea x` 并统一展示名 `Giteax`；应用图标改用 Gitea 官方 logo（白底圆角，不再自绘）（`664cbb1`）
