// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:giteax/core/diff.dart';
import 'package:giteax/core/models.dart';

// 用法：
//   GITEA_SERVER=https://gitea.example.com GITEA_REPO=/repos/owner/repo dart run tool/verify.dart
final String server = (Platform.environment['GITEA_SERVER'] ?? 'http://localhost:3000')
    .replaceAll(RegExp(r'/+$'), '');
final String base = '$server/api/v1';
final String repo = Platform.environment['GITEA_REPO'] ?? '/repos/wushuzhilu/BaseForge';

Future<dynamic> getJson(String path) async {
  final client = HttpClient();
  final req = await client.getUrl(Uri.parse('$base$path'));
  final res = await req.close();
  final body = await res.transform(utf8.decoder).join();
  client.close();
  if (res.statusCode != 200) throw 'HTTP ${res.statusCode} for $path: ${body.substring(0, body.length > 120 ? 120 : body.length)}';
  return jsonDecode(body);
}

Future<String> getText(String path) async {
  final client = HttpClient();
  final req = await client.getUrl(Uri.parse('$base$path'));
  final res = await req.close();
  final body = await res.transform(utf8.decoder).join();
  client.close();
  if (res.statusCode != 200) throw 'HTTP ${res.statusCode} for $path';
  return body;
}

Future<void> main() async {
  final r = Repo.fromJson(asMap(await getJson(repo)));
  print('repo: ${r.fullName} owner=${r.owner} branch=${r.defaultBranch} lang=${r.language} stars=${r.stars} private=${r.isPrivate} updated=${r.updatedAt}');

  final root = await getJson('$repo/contents/');
  final entries = (root as List).map((e) => TreeEntry.fromJson(asMap(e))).toList();
  print('entries: ${entries.length}, dirs=${entries.where((e) => e.isDir).length}, first=${entries.first.name}/${entries.first.type}/${entries.first.path}');

  final commits = (await getJson('$repo/commits?limit=3&page=1') as List).map((e) => Commit.fromJson(asMap(e))).toList();
  for (final c in commits) {
    print('commit: ${c.shortSha} | ${c.title} | ${c.authorDisplay} | ${c.date} | +${c.additions} -${c.deletions}');
  }

  final issues = (await getJson('$repo/issues?state=all&type=issues&limit=5') as List).map((e) => Issue.fromJson(asMap(e))).toList();
  print('issues: ${issues.length}, first=#${issues.first.number} ${issues.first.title} state=${issues.first.state} labels=${issues.first.labels.map((l) => l.name).toList()} pull=${issues.first.isPull}');

  final comments = (await getJson('$repo/issues/${issues.first.number}/comments') as List).map((e) => Comment.fromJson(asMap(e))).toList();
  print('comments: ${comments.length}, first=${comments.first.userLogin}: ${comments.first.body.replaceAll('\n', ' ').substring(0, 20)}…');

  final pulls = (await getJson('$repo/pulls?state=all&limit=3') as List).map((e) => Pull.fromJson(asMap(e))).toList();
  for (final p in pulls.take(2)) {
    print('pull: #${p.number} ${p.title} state=${p.state} merged=${p.merged} head=${p.headLabel} base=${p.baseRef} +${p.additions} -${p.deletions} files=${p.changedFiles}');
  }

  final diffText = await getText('$repo/git/commits/${commits.first.sha}.diff');
  final doc = parseUnifiedDiff(diffText);
  final sum = summarizeDiff(doc.files);
  print('commit diff: files=${sum.files} +${sum.additions} -${sum.deletions} truncated=${doc.truncated} apiFiles=${commits.first.fileCount} apiStats=+${commits.first.additions}-${commits.first.deletions}');
  // parse coverage check: every body line in the raw text that starts with +, -, space should be inside a hunk
  var rawBody = 0;
  var inHunk = false;
  for (final line in diffText.split('\n')) {
    if (line.startsWith('diff --git ')) inHunk = false;
    if (line.startsWith('@@')) { inHunk = true; continue; }
    if (inHunk && line.isNotEmpty && (line[0] == '+' || line[0] == '-' || line[0] == ' ')) rawBody++;
  }
  final parsedBody = doc.files.fold<int>(0, (n, f) => n + f.hunks.fold<int>(0, (m, h) => m + h.lines.where((l) => l.type == ' ' || l.type == '+' || l.type == '-').length));
  print('diff coverage: raw=$rawBody parsed=$parsedBody');

  final prDiff = await getText('$repo/pulls/${pulls.first.number}.diff');
  final pdoc = parseUnifiedDiff(prDiff);
  final psum = summarizeDiff(pdoc.files);
  print('pr diff #${pulls.first.number}: files=${psum.files} +${psum.additions} -${psum.deletions} api=+${pulls.first.additions}-${pulls.first.deletions} files=${pulls.first.changedFiles}');

  final prCommits = (await getJson('$repo/pulls/${pulls.first.number}/commits') as List).map((e) => Commit.fromJson(asMap(e))).toList();
  print('pr commits: ${prCommits.length}, first=${prCommits.first.shortSha}');

  final notifSample = {
    'id': 7,
    'unread': true,
    'updated_at': '2026-12-23T10:00:00+08:00',
    'subject': {'title': 'Bug: x', 'type': 'Issue', 'state': 'open', 'url': 'http://host/api/v1/repos/o/r/issues/18'},
    'repository': {'full_name': 'o/r', 'name': 'r', 'owner': {'login': 'o'}},
  };
  final n = AppNotification.fromJson(notifSample);
  print('notif: kind=${n.kind} num=${n.number} repo=${n.repoOwner}/${n.repoName} unread=${n.unread}');
  print('ALL OK');
}
