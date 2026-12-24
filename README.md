<p align="center">
  <a href="./README.zh-CN.md">简体中文</a> · <b>English</b>
</p>

<p align="center">
  <img src="docs/icon.png" width="96" alt="Giteax icon">
</p>

<h1 align="center">Giteax</h1>

<p align="center">
  <b>A clean, native-feeling Android client for self-hosted Gitea.</b><br>
  Built with Flutter for single-user and small-team deployments.
</p>

<p align="center">
  <a href="https://github.com/WuShuZhiLu/giteax/actions/workflows/test.yml"><img src="https://img.shields.io/github/actions/workflow/status/WuShuZhiLu/giteax/test.yml?branch=develop&amp;label=tests&amp;style=flat-square" alt="Test workflow"></a>
  <img src="https://img.shields.io/badge/Flutter-02569B?style=flat-square&amp;logo=flutter&amp;logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Android-3DDC84?style=flat-square&amp;logo=android&amp;logoColor=white" alt="Android">
  <a href="./LICENSE"><img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="MIT License"></a>
  <a href="https://github.com/WuShuZhiLu/giteax/stargazers"><img src="https://img.shields.io/github/stars/WuShuZhiLu/giteax?style=flat-square" alt="GitHub stars"></a>
</p>

<p align="center">
  <a href="#screenshots">Screenshots</a> ·
  <a href="#features">Features</a> ·
  <a href="#install">Install</a> ·
  <a href="giteax-prototype.html">Interactive prototype</a> ·
  <a href="./CHANGELOG.en.md">Changelog</a>
</p>

<p align="center">
  <img src="docs/screenshots/hero.png" width="100%" alt="Giteax preview: home todo center, issue conversation and About popup">
</p>

<p align="center">
  <sub>Previews rendered from the <a href="giteax-prototype.html">interactive HTML prototype</a> with fictional demo data. The prototype tracks the Flutter implementation.</sub>
</p>

<table>
  <tr>
    <td align="center" width="25%"><b>4</b><br><sub>top-level tabs</sub></td>
    <td align="center" width="25%"><b>5</b><br><sub>repository tabs</sub></td>
    <td align="center" width="25%"><b>2</b><br><sub>languages: 简体中文 / English</sub></td>
    <td align="center" width="25%"><b>0</b><br><sub>telemetry / tracking</sub></td>
  </tr>
</table>

Giteax puts the parts of Gitea you actually check every day in one place: assigned issues and review requests, failing CI, unread notifications, repositories, code, issues and pull requests — plus the write actions needed to keep things moving. It is a third-party, open-source Flutter app: point it at your own server, sign in with a Personal Access Token, and go.

## Why Giteax?

- **Built around the real Gitea workflow** — the home feed surfaces what needs attention, and repository pages cover code, commits, issues, pull requests, Actions, releases and Wiki without bouncing to a mobile browser.
- **Write, not just read** — comment and edit, open and close issues, review pull requests with inline comments, merge (merge / squash / rebase), create or delete branches, and rerun or cancel Actions runs.
- **Kind to older servers** — capability detection and graceful fallbacks hide unsupported entries or open them in the browser instead of failing silently.
- **Private by design** — no analytics, no telemetry, no Giteax account. Your token stays on the device in encrypted storage, and the app only talks to the server you configure.
- **Comfortable reading** — Markdown links to the same instance open directly in the app; images and SVG previews load with authentication; code and diffs are syntax-highlighted, collapsible and lazily rendered; Blame, file history and line permalinks are built in.
- **Yours to configure** — Simplified Chinese / English, system / dark / light theme, multiple saved accounts and quiet hours for background notifications.

## Screenshots

<p align="center"><sub>Prototype previews with fictional demo data. The demo UI shown is Chinese; the app itself switches between Chinese and English.</sub></p>

<table>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/home.png" width="320" alt="Home todo center"><br>
      <b>Home todo center</b><br>
      <sub>Review requests, failing CI, unread notifications, assigned issues and recent repositories at a glance.</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/home-light.png" width="320" alt="Home in light theme"><br>
      <b>Light &amp; dark themes</b><br>
      <sub>Follow the system, or pick dark / light in Settings — together with 简体中文 or English.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/repos.png" width="320" alt="Repositories tab"><br>
      <b>Repositories</b><br>
      <sub>Search repositories or jump to issues / pull requests, browse organizations and recent searches.</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/repo-code.png" width="320" alt="Repository code tab"><br>
      <b>Code &amp; README</b><br>
      <sub>Switch branches and tags, browse directories, preview README, search files, blame, history and line links.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/issue.png" width="320" alt="Issue conversation"><br>
      <b>Issues &amp; conversation</b><br>
      <sub>Timeline, Markdown comments, labels, assignees, milestones, close with comment, edit and local drafts.</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/pull-request.png" width="320" alt="Pull request"><br>
      <b>Pull requests &amp; reviews</b><br>
      <sub>Inline review comments, approve / request changes, merge options, branch tools, side-by-side diffs and viewed files.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/actions.png" width="320" alt="Actions runs"><br>
      <b>Actions &amp; CI status</b><br>
      <sub>Runs, jobs and logs, rerun or cancel, with commit check badges shown in commits and pull requests.</sub>
    </td>
    <td width="50%" align="center" valign="top">
      <img src="docs/screenshots/me.png" width="320" alt="Me and settings"><br>
      <b>Me &amp; settings</b><br>
      <sub>User and server info, appearance and language, notification schedule, search history, drafts and the About popup.</sub>
    </td>
  </tr>
</table>

## Features

- **Login &amp; accounts** — custom server address and port, Personal Access Token, self-signed certificate trust, HTTPS-first with optional plain HTTP fallback; save multiple accounts and switch or remove them anytime.
- **Home todo center** — unread notifications, issues / PRs assigned to you, review requests, failing CI, recently visited and my repositories. Empty sections stay out of the way.
- **Repository browsing** — 5 tabs per repository: Code, Commits, Issues, Pull requests, About. Branch and tag picker, directory tree, README preview, file search, bare / raw view.
- **Code &amp; diffs** — syntax highlighting for common languages, in-file search, copy code, line number and commit permalinks, Blame segments, file history, lazy-rendered diffs with collapsible file blocks, side-by-side view, ignore whitespace and viewed-file progress.
- **Issues &amp; pull requests** — filter by state, labels, author and assignee; timeline events; comments; Markdown editor; new issue; edit issue / PR fields; close with comment; local drafts; PR reviews with inline comments; merge (merge / squash / rebase, delete source branch); create / delete branches; request reviewers.
- **Actions, releases &amp; Wiki** — commit check status, workflow run list, jobs, logs, rerun / cancel; release notes with assets and tag list; read-only Wiki pages.
- **Notifications** — group by repository, unread filter, swipe to mark as read, mark all read; optional periodic background polling with configurable interval and quiet hours for system notifications.
- **Search** — global search scoped to repositories, issues or pull requests, with server-side search and local search history; repository file search by path or file name.
- **Reading &amp; media** — Markdown with common inline HTML and tables, authenticated repo-relative images, SVG previews, full-screen zoomable image viewer, external links open in the system browser.
- **UI &amp; language** — system / dark / light themes, Simplified Chinese and English, instant switching, responsive layouts for narrow screens.
- **Older Gitea servers** — graceful degradation for unsupported endpoints (read-only fallbacks, hidden entries, "open in browser" hints), plus pagination that copes with servers that clamp page sizes.

## Install

Grab the latest APK from [GitHub Releases](https://github.com/WuShuZhiLu/giteax/releases). CI builds attach a `.sha256` checksum and bilingual release notes; verify the checksum before installing.

> **Release signing** — every release is signed with the same release keystore, so newer builds install as in-place updates without uninstalling. Back up the keystore and passwords: losing them means future builds cannot upgrade existing installs. Never commit the keystore, `key.properties` or passwords.

### Build from source

Requirements: Flutter (Dart 3.14+), JDK 17, Android SDK.

```bash
git clone https://github.com/WuShuZhiLu/giteax.git
cd giteax
flutter pub get
flutter analyze
flutter test
flutter build apk --release
# output: build/app/outputs/flutter-apk/app-release.apk
```

To build a signed release locally, copy `android/key.properties.example` to `android/key.properties` and point `storeFile` at your release keystore, or set `GITEAX_KEYSTORE_FILE`, `GITEAX_STORE_PASSWORD`, `GITEAX_KEY_ALIAS` and `GITEAX_KEY_PASSWORD`. Release builds refuse to run without a signing key instead of falling back to the debug key. For GitHub / Gitea Actions, add the secrets `ANDROID_KEYSTORE_BASE64` (base64 of the `.jks`), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`; the build workflows restore the same keystore on every run.

If official Flutter / Gradle sources are slow on your network, run `sh tool/flutter-mirror.sh` (Linux, macOS, Git Bash) or `powershell -ExecutionPolicy Bypass -File tool\flutter-mirror.ps1` (Windows) once to switch the local project and user environment to domestic mirrors; restore with `off` / `-Off`. These scripts only touch local files and environment variables — do not commit mirror edits.

## Token permissions

Create a token in Gitea → Settings → Applications → Generate New Token and grant at least:

| Scope | Used for |
| --- | --- |
| `repository` | repositories, commits, files, branches, tags, releases, Wiki and Actions |
| `issue` | issues, pull requests, comments, reviews, labels and milestones |
| `notification` | notification center and background notification polling |
| `user` | profile, account verification and startup auto sign-in |

If a scope is missing, the app may sign in but show empty lists or degraded views. Tokens are stored locally in encrypted storage and are never sent anywhere except your Gitea server.

## Notes

- **Unofficial client** — Giteax is not affiliated with or endorsed by the Gitea project. Gitea is a trademark of its respective owners; the app icon uses the official Gitea logo.
- **Background notifications** — periodic polling is best-effort. Android may limit background work; disable battery optimization for Giteax if alerts stop arriving. The device still needs network access to your server (LAN / VPN).
- **Prototype previews** — all screenshots above come from the bundled [interactive prototype](giteax-prototype.html), which is version-agnostic and uses fictional demo data. It is a design/preview artifact, not the Android app itself.
- **Changelog** — see [CHANGELOG.en.md](./CHANGELOG.en.md) for user-facing changes.

## Contributing

Issues and pull requests are welcome. Before sending a change, run `flutter analyze` and `flutter test`; for UI changes, consider updating the interactive prototype as well so the previews stay in sync.

## License

[MIT](./LICENSE) © wushuzhilu
