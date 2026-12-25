# Changelog

[简体中文](./CHANGELOG.md)

High-level, user-facing changes in Giteax. Unreleased changes accumulate under `## Unreleased`; when shipping a release, rename it to `## vX.Y.Z - YYYY-MM-DD` and add a fresh empty `## Unreleased` above it.

## Unreleased

## v0.1.0 - 2026-12-25

### New Features

- Mobile client (Flutter) for self-hosted Gitea: custom server and port, Personal Access Token sign-in, saved accounts with switching / removal, Simplified Chinese / English UI, dark / light / system theme
- Home todo center: unread notification summary (mark-all-read supported), issues / PRs assigned to me, review requests, failing CI, recently visited and my repositories
- Repository browsing: code (branch / tag switching, directories, README preview, file search, in-file search and copy), commit list and diffs (collapsible files, lazy rendering by visible line), Blame, file history and line permalinks
- Issues / PRs: state / label / author / assignee filters, timeline, comments and editing, new issue creation, close with comment, local drafts, Markdown editor, PR reviews and inline comments, merge (merge / squash / rebase), create / delete branch, request reviewers, side-by-side diff and ignore whitespace
- Releases and Wiki: repository release page (notes, assets, tag list) and read-only Wiki browsing
- Commit status and Actions: commit check status, run list, jobs and logs, re-run and cancel runs
- Manual Actions dispatch and quick re-run: choose a workflow file and branch in the Actions page to trigger `workflow_dispatch` (inputs not supported yet), and re-run completed runs directly from the run list; README feature list updated accordingly (`bcea0c6`)
- Markdown reading: same-instance links open in-app pages, external links open in the system browser; repo-relative images load with auth; full-screen zoomable image and SVG previews; common inline HTML rendering
- Global search: repositories / Issues / PRs scope switch, server-side search, search history and input debounce; repository file search by path / file name
- Notification center and background alerts: grouped by repository, unread filter, swipe to mark as read; periodic background polling with configurable interval and quiet hours for system notifications
- Organizations and multiple accounts: organization profile and member list, account switching and removal, saved-account list and add-account mode on the login page
- Older Gitea compatibility: capability detection and negative caching; unsupported endpoints hide entries or degrade to browser / read-only fallbacks
- Reworked the Me page and About popup to match the prototype: user info (avatar, admin pill, switch-account sheet, sign out), server info (address / version / connection status / token scopes), grouped app settings (appearance & language, notifications, data with clear search history and local drafts entry) and an About popup (self-drawn Giteax icon, dev version row, check-update toast, Git repository / issues / Star links); display brand unified as Giteax (`2d45885`)
- Notifications page keeps the "mark all read" action always visible (disabled when nothing is unread) and marks every notification read in one tap with a toast; app icon replaced with a self-drawn Giteax mark (green rounded tile with a white tea-bag tag), synced to the prototype, About popup, launcher icons and README screenshots (`3902ad1`)

### Bug Fixes

- Fixed `object does not exist` when tapping relative Markdown hyperlinks: percent-encoded Chinese / space file names are no longer double-encoded; relative, root-relative and same-instance web links now open in-app pages directly
- Fixed unresponsive README preview on the repository code page: the whole card is tappable and a clickable "view full" button is added
- Fixed startup stuck on splash when the server is empty on first install; saved tokens auto sign in from the splash, invalid tokens are cleared automatically, and tokens are kept for retry on network / server errors
- Fixed premature paging stops and missing items when client-side filtering or server-side `limit` clamping shrinks page sizes
- Fixed old Gitea versions showing "no diff to display" or failing silently for unsupported diff / README endpoints; now shows clear messages and fallbacks
- Login without a scheme tries HTTPS first and falls back to HTTP only when "allow plain HTTP" is enabled and HTTPS fails
- Repository cards, home recent repositories and the bottom navigation tab now use the same SVG repository icon as the prototype (`e7afa8d`)
- Shifted the main app icon content upward and regenerated the prototype, README icon and Android launcher icons at all densities (`9a3724e`)
- Splash screen follows the saved or system theme and refreshes immediately after local preferences are loaded (`1a832e7`)

### Improvements

- Code view and diffs render lazily by visible line, so large files no longer build thousands of widgets; diff file blocks are height-capped and collapsible
- Added in-process read cache and skeleton placeholders for faster page switches, with pull-to-refresh forcing a reload
- Repository search scope / list filters collapse behind a filter button by default; added organizations entry
- Fixed top overflow in code / commit tabs caused by long branch names; removed placeholder "read-only mode / v1 read-only" copy from UI and docs
- Completed Chinese / English localization for all UI copy, with instant language switching
- The About popup now reads the app version captured at build time (`version` in `pubspec.yaml`), e.g. `0.1.0+1`; release builds no longer show "Dev build / Not tied to a release", while debug builds keep the "Dev build" tag (`0937e68`)
- Unified in-app branding as GiteaX across window title, About popup, Me page, notification channel name, icon semantics and Android app label (`98e9c97`)

### Documentation

- Added bilingual changelogs (this file)
- Updated the clickable prototype `giteax-prototype.html`: aligned repositories tab and Me page information architecture with the Flutter implementation, redesigned the centered floating About popup, uses fictional demo data and the self-drawn Giteax icon, and is decoupled from a fixed release version
- Trimmed the bilingual README to the essentials: `README.md` is the default English version and `README.zh-CN.md` is Simplified Chinese, switchable at the top; keeps only intro, screenshots, features, install, token permissions and license, with prototype-rendered UI screenshots (`docs/screenshots`) and no fixed release version (`3902ad1`)
- Unified product wording as a "mobile client for self-hosted Gitea"; README now notes that only Android builds are provided today and the Flutter codebase can be ported to iOS if needed (`84052ff`)
- Replaced README screenshots with a three-screen banner (light home / dark splash / dark About popup) and removed the old cropped screenshots; documented local keystore generation and `key.properties`, added a CI secrets table, and noted that token scopes are recommended rather than mandatory (`59372f9`)

### Chores

- Added separate GitHub / Gitea CI workflows: tests on PRs and manual runs (`flutter analyze` / `flutter test`), release APK builds on `v*` tags and manual runs
- Releases automatically attach the APK, a `.sha256` file and bilingual changelog notes; added scripts to extract a version section and build release notes
- Releases are now signed with a stable release keystore: locally from the git-ignored `android/key.properties`, and in GitHub / Gitea workflows restored from `ANDROID_KEYSTORE_BASE64` / `ANDROID_KEYSTORE_PASSWORD` / `ANDROID_KEY_ALIAS` / `ANDROID_KEY_PASSWORD`; builds fail instead of falling back to the debug key when signing is missing, so newer versions install as in-place updates (`a9bbaa0`)
- Added unit / widget tests and old-Gitea compatibility cases; Gitea workflows support the domestic mirror and a mirror switch script
- Gitea build workflow now always downloads JDK 17 from the TUNA Adoptium mirror instead of using setup-java against GitHub (`88a2900`)
- Gitea build workflow now also installs Android SDK / NDK / CMake from the Tencent Cloud mirror (`f1ad40b`)
- Gitea build workflow now uses the Docker Hub image `gmeligio/flutter-android:3.50.4` (Flutter 3.50.4 / Android SDK 36 / JDK 21 / Gradle cache), keeping only Node (npmmirror) and platform 35 (Tencent mirror) bootstrap steps (`f665fbd`)
- GitHub Test / Build workflows now also run in the `gmeligio/flutter-android:3.50.4` container, without domestic mirrors (`8017759`)
- Gitea manual builds upload the APK and `.sha256` with `actions/upload-artifact@v4` for download from the run page (`b27d33a`)
- Release notes now append all commits between the previous `v*` tag and the current tag (or all commits up to the tag for the first release); build workflows fetch full history and tags (`5823c29`)
- GitHub container build steps now explicitly use `bash`, fixing `pipefail` / indirect variable expansion under `sh` (`3c99d34`)
