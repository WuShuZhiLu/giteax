<p align="center">
  <a href="./README.zh-CN.md">简体中文</a> · <b>English</b>
</p>

<p align="center">
  <img src="docs/icon.png" width="88" alt="Giteax icon">
</p>

<h1 align="center">Giteax</h1>

<p align="center">
  <b>A clean mobile client for self-hosted Gitea.</b><br>
  Built with Flutter for single-user and small-team deployments.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=flat-square&amp;logo=flutter&amp;logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Android-3DDC84?style=flat-square&amp;logo=android&amp;logoColor=white" alt="Android">
  <a href="./LICENSE"><img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="MIT License"></a>
</p>

<p align="center">
  <a href="giteax-prototype.html">Interactive prototype</a> ·
  <a href="./CHANGELOG.en.md">Changelog</a>
</p>

<p align="center">
  <img src="docs/screenshots/hero.png" width="100%" alt="Giteax preview">
</p>

Giteax is a third-party Flutter client for self-hosted Gitea. Point it at your server, sign in with a Personal Access Token, and browse repositories, issues, pull requests, Actions, releases and notifications — with comments, reviews, merges and new issues available in the app. No Giteax account, no telemetry.

## Screenshots

<p align="center"><sub>Rendered from the interactive prototype with fictional demo data.</sub></p>

<table>
  <tr>
    <td width="50%" align="center"><img src="docs/screenshots/repos.png" width="280" alt="Repositories"><br><b>Repositories</b></td>
    <td width="50%" align="center"><img src="docs/screenshots/repo-code.png" width="280" alt="Code &amp; README"><br><b>Code &amp; README</b></td>
  </tr>
  <tr>
    <td width="50%" align="center"><img src="docs/screenshots/pull-request.png" width="280" alt="Pull request"><br><b>Pull requests &amp; reviews</b></td>
    <td width="50%" align="center"><img src="docs/screenshots/me.png" width="280" alt="Me &amp; settings"><br><b>Me &amp; settings</b></td>
  </tr>
</table>

## Features

- **Accounts** — custom server and port, Personal Access Token, self-signed certificate trust, multiple saved accounts.
- **Home** — unread notifications, assigned issues / PRs, review requests, failing CI and recent repositories.
- **Repositories** — code, commits, issues, pull requests and repo info; branch / tag switching, README, file search, Blame, file history and diffs.
- **Issues & PRs** — filters, timeline, comments, Markdown editor, local drafts, create / edit / close, reviews with inline comments, merge, branches and reviewers.
- **Actions, releases & Wiki** — CI status, workflow runs, jobs and logs; releases with assets; read-only Wiki.
- **Notifications** — grouped by repository, unread filter, mark one or mark all read, optional background polling with quiet hours.
- **Search & reading** — global repo / issue / PR search, search history, Markdown, images, SVG and syntax highlighting.
- **UI & compatibility** — 简体中文 / English, system / dark / light theme, graceful degradation for older Gitea versions.

## Install

Download the latest APK from [Releases](https://github.com/WuShuZhiLu/giteax/releases). Every release is signed with the same key, so newer versions install as an in-place update. Verify the `.sha256` checksum before installing.

Only Android builds are provided right now. Giteax is built with Flutter, so anyone who needs it can port it to iOS.

Build from source:

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

Release builds require a signing keystore: copy `android/key.properties.example` to `android/key.properties` and point `storeFile` at your keystore, or set `GITEAX_KEYSTORE_FILE`, `GITEAX_STORE_PASSWORD`, `GITEAX_KEY_ALIAS` and `GITEAX_KEY_PASSWORD`. CI restores the same key from `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`.

## Token permissions

Create a token in Gitea → Settings → Applications and grant at least:

| Scope | Used for |
| --- | --- |
| `repository` | repositories, code, commits, branches, tags, releases, Wiki, Actions |
| `issue` | issues, pull requests, comments, reviews, labels, milestones |
| `notification` | notifications and background polling |
| `user` | profile and sign-in |

The token is stored locally in encrypted storage and only sent to your Gitea server.

## Notes

Unofficial client, not affiliated with the Gitea project. Screenshots are from the [interactive prototype](giteax-prototype.html) with fictional demo data.

## License

[MIT](./LICENSE)
