# Changelog

[简体中文](./CHANGELOG.md)

This file is maintained by hand; the release process only quotes the corresponding version section as the release notes.

Format:

- Workflow: **commit the code first, then record that commit's changes under `## Unreleased` in the next commit**, tagging each entry with the short hash of the commit it describes.
- `## Unreleased` always stays at the top: no version has been released yet, so changes accumulate here; entries may reference issues and commits.
- When releasing, rename `## Unreleased` to `## vX.Y.Z - YYYY-MM-DD` and add a fresh empty `## Unreleased` above it.
- Group entries by type: Added / Fixed / Improved / Docs / Refactored / Other.
- Trailing short hashes reference the corresponding commits; issues are marked as `#N`.

## Unreleased

### Added

**Repository & tooling**

- Initialized the local Git repository: `master` holds only an empty README and the MIT license; all development content lives on `develop` (`67a52b4`)

**Client**

- Android client for self-hosted Gitea (Flutter): sign-in (custom port / plain HTTP / self-signed certificate + Personal Access Token), home (unread summary / recents / my repos), repositories (grouped by organization, server-side search, recents), notifications (mark one / mark all as read), me (theme / connection toggles / sign out) (`ba01577`)
- Five repository tabs: Code (branch switch, directory browsing, README preview), Commits (paging, detail and unified diff), Issues / PRs (state filter, detail and comments, PR conversation / commits / files), About (`ba01577`)
- File reading: Markdown rendering, lightweight syntax highlighting (C/Dart/JS/TS/Python/Go/Rust/Java/Kotlin/Shell/YAML/JSON/SCAD/CMake, etc.), image preview, placeholders for binary and oversized files (`ba01577`)

**Markdown links**

- Added `core/links.dart`: links to the same instance (repo / issue / PR including the `files` and `commits` sub-pages / commit / `src/branch|tag|commit`) now resolve to in-app routes; relative repo paths resolve against the current file's directory; other http(s) and mailto links open externally (`8df23c4`)
- Markdown rendering now receives a link context (file page, About README, issue / PR bodies and comments): internal links navigate in-app, external links open in the system browser with copy fallback; contexts without a link context keep the copy-only behaviour (`8df23c4`)
- The tree page now forwards to the file page when the target turns out to be a file, covering link targets whose type cannot be decided upfront (`8df23c4`)
- Added dependency `url_launcher ^6.3.3`; added `links_test` and `markdown_links_test` (`8df23c4`)

**Markdown images**

- Added `resolveMarkdownImage`: relative repo images resolve against the current file's directory to `api/v1/repos/.../raw/...`; same-origin absolute images and root-relative images (e.g. `/attachments/...`) send the Token, while third-party images never receive it (`87ec263`)
- `MarkdownView` now provides `imageBuilder`, so images in the file page, About README, issue / PR bodies and comments all use the new logic; failed loads show a placeholder with the alt text (`87ec263`)
- Added `markdown_image_test` and image resolution cases in `links_test` (`87ec263`)

**Notification center**

- Notifications are grouped by repository with per-group unread counts; added "All / Unread" filter chips and an empty state when nothing is unread (`3f459de`)
- Unread notifications can be swiped to mark as read; the row updates in place and stays in the list (`3f459de`)
- Added `notif_tab_test` covering grouping counts, filter switching, the unread empty state and swipe-to-read (`3f459de`)

**Code browsing · branches & tags**

- The "Switch branch / tag" sheet now lists both branches and tags; picking a tag browses code, commits and the About tab at that ref (`ae3e1e4`)
- Added `api.tags()` paging tag names; when the tags endpoint fails (older server or missing scope) it is ignored and only branches are shown (`ae3e1e4`)
- Added `branch_tag_test` covering the tag list, selecting a tag and graceful fallback when tags fail (`ae3e1e4`)

**Diff reading**

- Diff file blocks can be collapsed / expanded by tapping the header, independently per file, with a state icon in the header (`0dedb38`)
- Added `diff_view_test` covering collapsing and re-expanding (`0dedb38`)

**Home todo & global search**

- Added `api.issueSearch` (`GET /repos/issues/search`) supporting `state` / `type` / `assigned` / `q`; on older Gitea servers that reject `type`, the parameter is dropped and PRs are filtered client-side; `Issue` gained `repoFullName` (`f3baeee`)
- `Session` now holds `todos` and `refreshTodos()` (open issues / PRs assigned to me), loaded at sign-in, startup and pull-to-refresh, and cleared on sign-out (`f3baeee`)
- Home now shows a "Pending notifications" section (up to 5 unread, tapping marks read and opens the target) and an "Assigned to me" todo section; notification navigation is shared via `openNotification` in `core/nav.dart` (`f3baeee`)
- Added `home_todo_test` and `issue_search_test` (`f3baeee`)

**Global search**

- The search page now switches between "Repositories / Issues / PRs"; Issue and PR scopes call global `issueSearch(q, state=all, type=...)` and show status plus repository name, navigating straight to the detail page (`e74cf2d`)
- Scope changes use a `scope + query` race key so stale responses cannot overwrite newer results; empty queries keep the repository "All / Recent" filters (`e74cf2d`)
- Added `global_search_test` (`e74cf2d`)

**Issue / PR multi-dimension filters**

- `Issue` and `Pull` gained `labels` / `assignees` (falling back to the legacy single `assignee`); added `api.issuesAll` / `api.pullsAll` to fetch every page (`ace65e3`)
- Gitea 28.5.0 ignores the `labels` / `assignee` query parameters in practice, so filtering is done client-side after fetching all pages: added `core/filters.dart` (state, AND-combined labels, author, assignee) and the `issue_filter_sheet.dart` panel (`ace65e3`)
- The Issues / Prs tabs now have a filter button and result counter, and switching state no longer refetches; added `issue_filter_test` (`ace65e3`)

**Event timeline**

- Added the `TimelineEvent` model and `api.timeline` (`GET /repos/{o}/{r}/issues/{n}/timeline`), covering comments, close/reopen/merge, labels, assignments, title changes, milestones and references (`f6a3ee8`)
- Added `TimelineView`: comments reuse `CommentCard` (with Markdown and link context), other events render as compact rows with actor and relative time; Issue and PR conversation tabs prefer the timeline and fall back to `/comments` on older servers (`f6a3ee8`)
- Added `timeline_test` covering event rendering, timeline preference and legacy fallback (`f6a3ee8`)

**PR file viewed marks**

- `Session` now stores `prViewedFiles` locally (isolated by `server + owner/repo#number`, persisted in SharedPreferences, cleared on sign-in / sign-out); local only with no server writes (`f9897b4`)
- `DiffView` gained `viewedPaths` / `onToggleViewed`: viewed files start collapsed with a muted header, and a checkbox in the header toggles the mark; the PR files tab shows "Viewed X / N" progress and refreshes immediately (`f9897b4`)
- Added `pr_viewed_test` (`f9897b4`)

**Multi-instance / multi-account**

- Added the `SavedAccount` model (`core/accounts.dart`) keyed by `server#login`; the account list is stored as JSON in `flutter_secure_storage` (`b64e918`)
- `Session` gained `accounts` / `activeAccountId`: successful login or startup verification remembers the current account; `switchAccount` validates the target token first, then switches the session and clears old-account state, leaving the current account untouched on failure; `removeAccount` removes an account (signing out when it is the active one) (`b64e918`)
- The Me tab now has an Accounts section showing saved accounts with a "Current" badge, tap-to-switch, confirmed removal, and an entry to add an account via the login page; the login page lists saved accounts and supports `/login?add=1` add mode (no longer redirected home while adding) with a back button (`b64e918`)
- Toggling "Trust self-signed certificates / Allow HTTP" on the Me tab now writes back to the active saved account so settings survive account switches; the logout confirmation now states that the current account is removed while other saved accounts are kept (`b64e918`)
- Added `accounts_test`: covers model JSON round-trip, switch success/failure, account removal, toggle write-back, Me tab switching / add-account entry, and login page account switching (`b64e918`)

**Account switching experience**

- Switching accounts on the Me tab and login page now shows "Verifying and switching…" plus an inline spinner on the target row, dims and disables other rows, and ignores repeated taps while a switch is in flight (`5ab25f2`)
- A 401/403 on switch opens a "Token expired" dialog that can remove the stale account directly or cancel; the loading state is cleared before the dialog opens so the spinner never blocks interaction (`5ab25f2`)
- Extended `accounts_test`: in-flight loading state and duplicate-tap guard, invalid-token dialog removal, and login page invalid-token removal (`5ab25f2`)

**Reading enhancements**

- Added in-file search to the code view header: case-insensitive, highlights matched lines and substrings, shows the current / total count, steps through matches with up/down arrows and auto-scrolls to the line, and clears state when closed (`7536c2d`)
- Added a "Copy code" button to the code view header that copies the displayed code and reports the copied line count (`7536c2d`)
- Added `ImagePreviewDialog` / `showImagePreview` (`widgets/image_viewer.dart`): fullscreen black backdrop, pinch-to-zoom (`InteractiveViewer`, 1–5x), top caption and close button, with loading and error placeholders (`7536c2d`)
- Markdown images (README / Issue / PR / comments) and file page images can now be tapped for fullscreen preview; file page images show a zoom badge (`7536c2d`)
- Added `reading_enhance_test`: covers in-file search highlighting/counting/navigation, copy code, and fullscreen preview from Markdown and the file page (`7536c2d`)

**Search enhancements**

- `Session` gained global search history (`searchHistory`, persisted locally in SharedPreferences, deduplicated with newest first, capped at 12 entries, with `recordSearch` / `clearSearchHistory`); entries are recorded only on keyboard submit, tapping a history chip or tapping a search result, never by debounced typing (`ebe350f`)
- The global search page now shows history chips and a "Clear" action for empty queries; tapping a chip refills the query and searches again; `RepoRow` accepts a custom `onTap` so result taps can record history (`ebe350f`)
- Added `GiteaApi.treeRecursive` (`GET /repos/{o}/{r}/git/trees/{ref}?recursive=1`): returns blob file entries only, pages through `page` / `per_page` automatically with path deduplication, and tolerates older servers that ignore pagination (`ebe350f`)
- Added the `FileSearchPage` file search page (route `/repo/:owner/:name/files`): filters by multiple space-separated keywords against the path / filename (AND, case-insensitive) and opens the file page on tap, with an explicit message when the endpoint is unsupported (`ebe350f`)
- Added "Search files" entries to the Code tab branch row and the tree page AppBar; added `search_enhance_test` covering history persistence/cap/clear, the tree API, file search filtering/navigation/unsupported handling and both entry points (`ebe350f`)

**UI, filters & organizations**

- Login page gained an HTTPS/HTTP scheme selector sharing the same address placeholder, prefills the last server address and shows auto-login errors with retry (`030f0ee`)
- Repos tab search scope and list filters (all / recent) are collapsed behind a filter button by default to keep the list unobstructed (`030f0ee`)
- Repos tab gained an organizations section; the organization page shows the org profile and its repositories with refresh and error states (`030f0ee`)
- Removed "read-only mode / v1 read-only" copy and the star placeholder across UI and docs; fixed branch row overflow on long branch names in Code / Commits tabs (`030f0ee`)
- Home notification section now shows loading errors with retry; added `orgs_test` and updated login, filter and file page tests (`030f0ee`)
- Organization page now lists members: paged `GET /orgs/{org}/members` rendered as avatar + name chips; failures in the members endpoint do not affect org profile or repositories (`3b1dfee`)

**Internationalization**

- Added the key-based `core/l10n.dart` zh/en resource table with named placeholders, wired `Session.localeMode` / `effectiveLang` / `setLocaleMode` (system / Simplified Chinese / English), and added an in-app language switch in the Me tab that rebuilds the UI immediately (`bbc0cb0`)
- Migrated all UI strings across sign-in, home, repositories, organizations, notifications, issues / PRs, commits, files, dialogs, errors and relative timestamps to keys (Issue, PR); completed the English translations (`bbc0cb0`)
- Tests now pin the Chinese locale; added `i18n_test` covering zh/en key and placeholder parity, language switching, and English sign-in / Diff copy (`bbc0cb0`)

**Reading**

- SVG images now render in Markdown, file pages and fullscreen preview: detected by `.svg` path or byte header and rendered with `flutter_svg`, keeping same-origin auth headers, loading placeholders and error fallbacks (`f4af8fc`)
- Markdown now supports a common inline HTML subset: `img`, `a`, `br`, `hr`, `details/summary`, `kbd`, `b/strong`, `i/em`, `code`, `sub/sup` and simple table/list tags are converted to Markdown; `script/style` are removed, `iframe` becomes an external browser link, HTML inside fenced code blocks is untouched; added `markdown_html_test` (`476ea96`)

**Write actions**

- Issues and pull requests support posting comments; issues can be closed / reopened and pull requests merged (with confirmation); the repository issues tab gained a "New issue" entry and page (title + description) (`b0096d9`)
- Added `createComment` / `setIssueState` / `createIssue` / `mergePull` API methods and zh/en strings; added `write_ops_test` covering write requests and issue page comment / close interactions (`b0096d9`)

**Issue / PR editing, triage & drafts**

- Added a session-scoped server capability negative cache (`core/capabilities.dart`, marks 404/405/501 and resets on sign-in / account switch) and a local draft store (isolated by server + target, up to 60 entries; new issues and comment composers autosave and restore drafts, cleared after a successful submit) (`5e597e5`)
- Added `MarkdownEditor`: bold / italic / inline code / heading / list / quote / link toolbar plus edit / preview toggle, used by the edit page and new issue page (`5e597e5`)
- Added `EditIssuePage`: edit an issue / PR's title, body, state, labels, assignees, milestone and due date; label / milestone / assignee sections are hidden when the server doesn't support the endpoints; both issue and PR pages have an edit entry (`5e597e5`)
- Own comments can now be edited or deleted (both timeline comments and fallback comment list); closing an issue with a comment posts the comment before updating state; issue detail shows assignees, milestone and due date (`5e597e5`)
- Added `edit_triage_test` covering capabilities, drafts, edit / comment / label milestone assignee APIs, edit page save, edit-from-menu refresh, comment edit/delete, close with comment, new issue draft and MarkdownEditor (`5e597e5`)

**PR merge, branches & reviews**

- Merge dialog supports merge / squash / rebase, merge title and message, and deleting the source branch after merge; non-mergeable PRs show a conflict notice and disable confirmation; the branch picker can create branches from the current ref and delete non-default branches, hiding entries when the endpoints are unsupported (`2835eae`)
- PR review loop: submit comment / approve / request-changes reviews (summary autosaved as draft, cleared on success); the conversation tab shows review cards; inline comments can be added on diff lines and are submitted with the review, existing inline comments are attached below their lines and outdated ones appear at the end of the file block (`2835eae`)
- Added a request-reviewers entry (shown when the server supports it); the PR files tab gained a path filter, split view and ignore-whitespace toggle (`2835eae`)
- Added `pr_merge_review_test` covering branch / review / reviewer-request / merge API payloads, the merge dialog, conflict disablement, approval review, inline comments, reviewer requests and branch creation / deletion (`2835eae`)

**Commit status & Actions**

- Added commit status / Actions models and API methods: combined status, status list, run list, job list, job logs, re-run and cancel run (`83eca58`)
- Commit detail, PR header and merge dialog show check status; commit rows lazily load a combined status pill; unsupported endpoints are hidden silently and recorded as capabilities (`83eca58`)
- Added Actions page and entry: run list (status / event / branch / time), run detail and jobs, job log viewer (copy, long-log truncation), re-run and cancel; unsupported APIs show a notice and a browser fallback (`83eca58`)
- Added `ci_actions_test` covering model parsing, status / Actions APIs, commit page checks and fallback, PR header and merge dialog status, commit row pill, Actions list / logs / re-run / cancel and unsupported fallback (`83eca58`)

**Code provenance & diff reading**

- Added the `BlameLine` model with a tolerant response parser and `api.blame`; added a Blame page grouped by consecutive commits showing author / commit / line text, tapping a commit header opens commit detail, and unsupported servers fall back to the browser while recording the capability (`466ba40`)
- Added a file history page: `commitsPage` accepts a `path` filter, the file page menu exposes "Blame" and "File history", and history rows show commit status pills (`466ba40`)
- Code view line numbers copy a commit-level permalink (`…/src/commit/{sha}/{path}#Lx`) on tap; the file page resolves the latest commit for the current ref to build the link (`466ba40`)
- PR files tab gained a "Jump to file" sheet (all files / single-file quick jump) and a path filter input; split view and ignore-whitespace toggle are wired into the diff view (`466ba40`)
- Added `provenance_test` covering blame parsing, Blame page rendering / commit navigation / fallback, line permalinks, file history path filter and Blame entry, PR split view / ignore whitespace / jump to file (`466ba40`)

**Adaptive home, releases & wiki**

- Home gained "Review requested" and "Failed CI" sections: `Session` scans recent / own repositories (up to 8 for review requests, 6 for CI) collecting open PRs whose `requested_reviewers` include the current user and failed checks on the latest default-branch commit; empty sections are hidden entirely so solo deployments stay quiet (`f95330c`)
- Added the releases page: release title / tag / author / time, pre-release and draft badges, Markdown notes and assets (size, download count, tap to open in browser), followed by tags that open the target commit; unsupported servers fall back to the browser (`f95330c`)
- Added read-only wiki browsing: page list and Markdown page rendering, with a notice and browser fallback when the page content endpoint is unsupported (`f95330c`)
- The repository overflow menu gained "Releases" and "Wiki" entries and routes; removed the leftover placeholder note on home; added `home_releases_wiki_test` (`f95330c`)

**Background notification polling**

- Added pure logic in `core/notification_poller.dart`: the first poll only establishes a baseline instead of replaying old unread items; later polls only alert for new unread notifications and skip locally read ones; the seen set is capped at 500; overnight quiet hours are supported; notification tap routes match the notification tab (`9392e24`)
- Integrated `workmanager` and `flutter_local_notifications`: a background periodic task reads local preferences and the token from secure storage, fetches notifications, posts system notifications through a shared channel and records seen ids; `NotificationScheduler` registers, updates or cancels the periodic task on enable / interval change / disable / sign-out; `SystemNotifications` wraps channel creation, Android 13+ notification permission, launch details and tap payload routing (`9392e24`)
- The Me tab gained notification settings: background notifications toggle, check interval (15 / 30 / 60 min), quiet-hours toggle with start / end time pickers, plus notes about battery optimization and LAN / VPN reachability (`9392e24`)
- `Session` now persists notification preferences, exposes a change callback and `loadForBackground`; the Android manifest adds `POST_NOTIFICATIONS` and core library desugaring is enabled (`9392e24`)
- Added `background_notify_test` covering poll baseline / dedupe / cap / quiet hours / routes, `processBackgroundPoll`, preference persistence and callback, and Me tab settings interactions; Android native plugins and desugaring were verified with a debug APK build (`9392e24`)

**Continuous integration**

- Added separate CI workflows for GitHub and Gitea: `test.yml` runs `flutter pub get`, `flutter analyze` and `flutter test` automatically on pull requests and on manual dispatch otherwise; `build.yml` builds a release APK on `v*` tag pushes and creates a Release with the APK and notes from `CHANGELOG.md`, while manual dispatch only builds without releasing (`7ae4074`)
- Gitea workflows use domestic mirrors (`PUB_HOSTED_URL` / `FLUTTER_STORAGE_BASE_URL` environment variables and run `tool/flutter-mirror.sh` in a step to switch the Gradle wrapper and Maven repositories); Flutter SDK caching is off by default because `actions/cache` support varies across Gitea runners (`7ae4074`)
- Added `tool/extract-changelog.sh` to extract the version section for a tag from `CHANGELOG.md`, shared by the GitHub and Gitea release steps (`7ae4074`)
- Release artifacts now include verification and notes: builds generate `giteax-<tag>.apk.sha256` and upload/attach it next to the APK; new `tool/build-release-notes.sh` builds release notes that warn the APK is not production-signed and must be verified against the `.sha256` file, with the zh/en CHANGELOG sections for the tag placed in collapsible `<details>` blocks (`eb1f03a`)

### Improved

- Code view and Diff now build only visible rows (`ListView.builder` with fixed item extent): large files no longer inflate thousands of row widgets at once, and the code page supports pull-to-refresh (`635f9e8`)
- Each expanded Diff file block is capped at 360px with internal scrolling and releases its rows when collapsed; the `FilePage` code branch uses `Column + Expanded` to avoid nested vertical scrolling (`635f9e8`)
- Added `code_view_virtual_test` and extended `diff_view_test`: verify widget counts, gesture scrolling, reaching the last line for 5000-line files / 500-line diffs, and row release on collapse (`635f9e8`)

- Added an in-process response cache (`core/cache.dart`, 90s TTL, 160-entry LRU, isolated by server / token / path / query) for repo metadata, directories, file contents, branches & tags, commit details and diffs; notifications and issue / PR lists stay live, and the cache is cleared on sign-in and sign-out (`5a236eb`)
- Replaced full-page spinners with `SkeletonView` on the file, tree, commit, code, About and PR files views; pull-to-refresh now invalidates the cache before reloading (`5a236eb`)
- Added `cache_test` covering LRU eviction, TTL expiry, cache hits, invalidation and live endpoints bypassing the cache (`5a236eb`)

### Fixed

**Markdown links & images**

- Fixed `object does not exist` when tapping a relative hyperlink in a Markdown document: `Uri.path` preserves percent escapes, so Chinese/space file names (e.g. `00-AI%E4%B8%8E...md`) were placed into routes and re-encoded into `%25E4...`, requesting a non-existent repository path; relative/root-relative links and image sources now use the decoded `pathSegments` so encoding happens only once, with tests for percent-encoded links/images and an encoded relative link tap (`1e510e7`)

**Startup & login**

- Fixed the splash screen hanging on a fresh install: with an empty `server`, `_makeDio` built Dio with a relative `baseUrl` and threw before `init()` could set `ready`; an empty server now falls back to a placeholder address (`8e91379`)
- Kept the splash page only while local preferences and the encrypted token are read (all bounded by timeouts); when a saved token exists, `/user` auto-login runs behind the splash, entering home directly on success or the login page with an error and retry on failure (`8e91379`)
- Login state is decided only by the server response; cached local user/session markers are no longer trusted. A 401/403 clears the saved token, while network or server errors keep it for retry (`8e91379`)
- Added `startup_test` covering fresh install without requests, auto-login success into home, 401 cleanup of the saved token and retry after a server error (`8e91379`)

**Diff viewing & server version**

- `ApiException` gained an `unsupported` flag (404/405/501); error mapping now distinguishes "endpoint not supported" from "resource not found" (`2bbbcda`)
- Diff loading on the commit page and PR files tab is now independent: unsupported servers get an explicit message and network errors can be retried, instead of silently showing "no differences" (`2bbbcda`)
- Sign-in and startup record and persist the server version via `GET /version`; the Me tab shows the Gitea version (`2bbbcda`)
- Added tests for HTTPS-first sign-in with HTTP fallback when plaintext is allowed (`Session.debugMakeDio` injection) plus `version_compat_test` and `diff_degrade_test` (`2bbbcda`)

**Pagination & multi-version compatibility**

- List pagination now decides the end by accumulating raw item counts against the `X-Total-Count` response header, fixing premature stop after client-side PR filtering and missing data when the server caps `limit`; falls back to the raw page size when the header is absent (`882211a`)
- Added `PageResult` (items / rawCount / total); `issues` / `pulls` / `commits` gained paged variants, with `PagedListView`, the Issues / PR / Commits tabs and the PR commits tab updated; `userRepos` / `branches` / `issueComments` now page until the total is reached or a page is empty (`882211a`)
- README discovery now lists the root entries and picks by `^readme(\.[a-z0-9]+)?$` (case-insensitive), supporting `README.rst` / `README.txt` / `Readme.md` instead of probing three fixed filenames; the Code tab and About tab share `api.readme()` (`882211a`)
- Added `api_compat_test`, `paged_list_test` and the `fake_gitea` test adapter: cover `X-Total-Count` paging, capped `limit`, PR filtering, README discovery and `userRepos` org merging (`882211a`)

**Repository README**

- The README preview on the repository Code tab is now fully tappable, and the static label on the section header is replaced by a real "View all" button; previously the Markdown text-selection gesture swallowed outer taps, so tapping the body did nothing (`0a5fe16`)
- Preview content is wrapped in `IgnorePointer` and taps are handled by an overlay `InkWell`; extracted into a standalone `ReadmePreviewCard` widget with button semantics (`0a5fe16`)
- Added `readme_preview_test` and `readme_flow_test`: cover preview height, taps on body/empty area, and both the button and the body navigating to the file page with the full README (`0a5fe16`)

**Server address**

- Removed the hard-coded default instance address: `Session.defaultServer` is now empty and the login hint is the example domain `https://gitea.example.com` (`ba01577`)
- Sign-in without an explicit scheme now tries `https://` first and falls back to `http://` only when the connection fails and "Allow plain HTTP" is enabled (`ba01577`)
- `tool/verify.dart` now reads the server and repository from the `GITEA_SERVER` / `GITEA_REPO` environment variables; the prototype page's demo domain is now `gitea.example.com` (`ba01577`)
- Login widget test now fills in the server before asserting the token validation message (`ba01577`)

### Docs

- Added bilingual changelogs (this file): changes accumulate under `## Unreleased` and are promoted to a version when released
- Updated the clickable prototype `giteax-prototype.html` (not tied to a release version, updated as development progresses; fictional demo data): adaptive home sections (todos / review requested / failed CI / pending notifications) and notification filters; issue / PR editing and close, own-comment actions, review records and review sheet, merge sheet (methods / delete branch); inline review comments and diff controls; repository overflow menu (Actions runs / jobs / logs, releases with `.sha256` assets / tags, read-only wiki); file blame / file history / line permalink hint; notification settings and language in Me; refreshed demo CI workflow files and side-panel copy (`7b178c2`)
- Prototype redesigned the Me page information architecture and About popup: top-level sections are fixed to user info → server info → app settings → about; account actions (switch account, sign out) moved into the user info card, and the "trust self-signed certificate" / "allow plain HTTP" toggles were removed; user info shows avatar, display name, role, @login and email, server info shows address, Gitea version, connection status and token scopes, and app settings are grouped into appearance & language / notifications / data; About is now a centered floating popup with app icon, "面向自托管 Gitea 的移动客户端", a dev version row (no fixed version number), check-update and Git repository / issues / Star support links (no eye icons, issues above Star) (`dd18b52`)
- Prototype repositories tab aligned with the Flutter implementation: header switched to a refresh button, search field with clear button plus collapsible filter button (scope repos / Issue / PR, filter all / recent visited, removed the star filter), added the horizontal organizations strip, search history, repo / issue / PR search and result cards, and restyled repo cards as rounded bordered cards; home brand changed to `Gitea x` with display name `Giteax` unified; app icon switched to the official Gitea logo on a white rounded tile instead of custom drawings (`664cbb1`)
