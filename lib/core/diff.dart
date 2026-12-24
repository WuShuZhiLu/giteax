class DiffDoc {
  DiffDoc({required this.files, required this.truncated});
  final List<DiffFile> files;
  final bool truncated;
}

class DiffFile {
  DiffFile({
    required this.path,
    required this.isNew,
    required this.isDeleted,
    required this.isBinary,
    required this.hunks,
  });
  final String path;
  final bool isNew;
  final bool isDeleted;
  final bool isBinary;
  final List<DiffHunk> hunks;

  int get additions => hunks.fold(0, (n, h) => n + h.additions);
  int get deletions => hunks.fold(0, (n, h) => n + h.deletions);
}

class DiffHunk {
  DiffHunk({required this.header, required this.lines});
  final String header;
  final List<DiffLine> lines;

  int get additions => lines.where((l) => l.type == '+').length;
  int get deletions => lines.where((l) => l.type == '-').length;
}

class DiffLine {
  DiffLine({required this.type, required this.text, this.oldNo, this.newNo});
  /// ' ' context, '+' added, '-' removed, '\\' no-newline marker
  final String type;
  final String text;
  final int? oldNo;
  final int? newNo;
}

final _hunkRe = RegExp(r'^@@ -(\d+)(?:,\d+)? \+(\d+)(?:,\d+)? @@');

DiffDoc parseUnifiedDiff(String text, {int maxLines = 6000}) {
  final files = <DiffFile>[];
  String? path;
  var isNew = false;
  var isDeleted = false;
  var isBinary = false;
  List<DiffHunk> hunks = [];
  DiffHunk? hunk;
  var oldNo = 0;
  var newNo = 0;
  var count = 0;
  var truncated = false;

  void flush() {
    if (path != null && (hunks.isNotEmpty || isBinary || isNew || isDeleted)) {
      files.add(DiffFile(
        path: path!,
        isNew: isNew,
        isDeleted: isDeleted,
        isBinary: isBinary,
        hunks: hunks,
      ));
    }
    path = null;
    hunks = [];
    hunk = null;
    isNew = false;
    isDeleted = false;
    isBinary = false;
  }

  String cleanPath(String p) {
    var s = p.trim();
    if (s.startsWith('"') && s.endsWith('"') && s.length >= 2) {
      s = s.substring(1, s.length - 1);
    }
    if (s.startsWith('a/') || s.startsWith('b/')) s = s.substring(2);
    return s;
  }

  final lines = text.split('\n');
  if (lines.isNotEmpty && lines.last.isEmpty) lines.removeLast();
  for (final line in lines) {
    if (line.startsWith('diff --git ')) {
      flush();
      final rest = line.substring('diff --git '.length);
      final idx = rest.lastIndexOf(' b/');
      if (idx >= 0) {
        path = cleanPath(rest.substring(idx + 1));
      }
      continue;
    }
    if (line.startsWith('new file mode')) {
      isNew = true;
      continue;
    }
    if (line.startsWith('deleted file mode')) {
      isDeleted = true;
      continue;
    }
    if (line.startsWith('Binary files ') || line.startsWith('GIT binary patch')) {
      isBinary = true;
      continue;
    }
    if (line.startsWith('--- ')) {
      final p = cleanPath(line.substring(4));
      if (p == '/dev/null') isNew = true;
      continue;
    }
    if (line.startsWith('+++ ')) {
      final p = cleanPath(line.substring(4));
      if (p == '/dev/null') {
        isDeleted = true;
      } else {
        path = p;
      }
      continue;
    }
    if (line.startsWith('@@')) {
      if (count >= maxLines) {
        truncated = true;
        break;
      }
      final m = _hunkRe.firstMatch(line);
      oldNo = int.tryParse(m?.group(1) ?? '1') ?? 1;
      newNo = int.tryParse(m?.group(2) ?? '1') ?? 1;
      final created = DiffHunk(header: line.trimRight(), lines: []);
      hunks.add(created);
      hunk = created;
      continue;
    }
    final cur = hunk;
    if (cur == null) continue;
    if (line.isEmpty) {
      // A blank line inside a hunk is a context line whose trailing space may have been stripped.
      if (count >= maxLines) {
        truncated = true;
        break;
      }
      cur.lines.add(DiffLine(type: ' ', text: '', oldNo: oldNo++, newNo: newNo++));
      count++;
      continue;
    }
    final ch = line[0];
    if (ch == '+' || ch == '-' || ch == ' ') {
      if (count >= maxLines) {
        truncated = true;
        break;
      }
      final body = line.substring(1);
      if (ch == '+') {
        cur.lines.add(DiffLine(type: '+', text: body, newNo: newNo++));
      } else if (ch == '-') {
        cur.lines.add(DiffLine(type: '-', text: body, oldNo: oldNo++));
      } else {
        cur.lines.add(DiffLine(type: ' ', text: body, oldNo: oldNo++, newNo: newNo++));
      }
      count++;
    } else if (ch == '\\') {
      cur.lines.add(DiffLine(type: '\\', text: line.substring(1).trim()));
    }
    // Other git metadata lines inside a diff are ignored.
  }
  flush();
  return DiffDoc(files: files, truncated: truncated);
}

class DiffSummary {
  DiffSummary(this.files, this.additions, this.deletions);
  final int files;
  final int additions;
  final int deletions;
}

DiffSummary summarizeDiff(List<DiffFile> files) {
  var a = 0, d = 0;
  for (final f in files) {
    a += f.additions;
    d += f.deletions;
  }
  return DiffSummary(files.length, a, d);
}
