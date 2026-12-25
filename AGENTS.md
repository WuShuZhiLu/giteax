# AGENTS.md

This file contains project instructions for AI agents. Read and follow it completely before making any changes.

## Project Overview

- Giteax is a mobile client for self-hosted Gitea, built with Flutter and portable to Android / iOS.
- The UI is bilingual in Chinese and English, using key-indexed `zh` / `en` resource tables (`lib/core/l10n.dart`), and follows the system language by default.
- UI terminology: "Issue" is written as "工单" and "Pull Request" as "合并请求" in Chinese; in specific English contexts, Issue / Pull request may be kept as-is.
- `giteax-prototype.html` is the UI and icon prototype; `tool/icon.html` is the icon rendering source.

## Work Environment

- First confirm the current development environment (OS, available shells, toolchain locations), then choose commands accordingly. Do not assume the system or paths of developers or CI.
- Windows: prefer Git Bash for text processing and git when available; PowerShell is acceptable for setting system environment variables or running `.ps1` scripts. Avoid heredocs or complex inline quoting in PowerShell; write script files instead.
- Linux / macOS: use the system shell (Bash, etc.) and the corresponding scripts.
- Use the actual local paths for Flutter, JDK, Android SDK and other toolchains; do not hardcode personal paths. Ask the user first if tools are missing.

## Requirements and Changes

1. After receiving a request, read the relevant code first, analyze it, and confirm with the user that your understanding matches the request before making changes.
2. Minimal changes: unless the user explicitly asks, change only what is necessary; do not refactor or expand scope along the way.
3. Features, fixes and similar changes must pass full tests before committing; never commit immediately after writing code.

## Verification

- Before committing, run `flutter analyze` (0 errors / 0 warnings) and `flutter test` (all pass); add `--no-pub` when only checking without updating dependencies.
- Add corresponding tests for new or fixed logic.

## Commits and Changelog

- Use Conventional Commits for commit messages: `type(scope): summary`.
- A hash is available only after a complete feature / fix commit; before the next commit, update `CHANGELOG.md` and `CHANGELOG.en.md` to record the previous commit's changes with its short hash, and include them in the next commit.
- Never create a standalone Changelog commit (a `docs(changelog)` commit that only changes the Changelog).
- Documentation changes (e.g. `AGENTS.md`, README, Changelog) must be reviewed and approved by the user before committing; do not commit until the user explicitly says the request or change is finished.
- Do not push or modify remotes on your own; pushing and history operations are up to the user.
- Do not commit build artifacts, dependency caches, IDE configuration, local environment files, or any other machine-local files.
- Do not bump the version in `pubspec.yaml` on your own; change it only when the user explicitly asks for a new release.

## Security and Privacy

- Never add or commit keys, signing files, signing configuration, passwords, tokens, personal information, personal paths, or anything else involving privacy or security.
- Before committing, review the changes and `git status` to confirm none of the above or temporary artifacts are included.

## Build Conventions

- The project provides mirror scripts `tool/flutter-mirror.ps1` (Windows) and `tool/flutter-mirror.sh` (Bash); use them only when the local network requires it, restore the original configuration afterward, and confirm no diff is left in dependency sources or wrapper configuration.
- Keep the dependency sources in `pubspec.lock` consistent; do not commit temporary changes caused by local mirrors.
- Release builds require release signing (`android/key.properties` or corresponding environment variables) and must fail without it; never fall back to the debug key for release, and never commit signing material.
