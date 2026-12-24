import 'package:flutter/material.dart';

import 'l10n.dart';

String timeAgo(DateTime? dt) {
  if (dt == null) return '';
  final d = DateTime.now().difference(dt.toLocal());
  if (d.isNegative || d.inSeconds < 60) return t('core.utilJustNow');
  if (d.inMinutes < 60) {
    return t('core.utilMinutesAgo', {'n': d.inMinutes});
  }
  if (d.inHours < 24) {
    return t('core.utilHoursAgo', {'n': d.inHours});
  }
  if (d.inDays < 30) {
    return t('core.utilDaysAgo', {'n': d.inDays});
  }
  if (d.inDays < 365) {
    return t('core.utilMonthsAgo', {'n': (d.inDays / 30).floor()});
  }
  return formatDate(dt);
}

String formatDate(DateTime? dt) {
  if (dt == null) return '';
  final l = dt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)}';
}

String formatDateTime(DateTime? dt) {
  if (dt == null) return '';
  final l = dt.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}-${two(l.month)}-${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
}

String formatBytes(int size) {
  if (size < 1024) return '$size B';
  if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
  return '${(size / 1024 / 1024).toStringAsFixed(1)} MB';
}

String stripMd(String text, {int max = 120}) {
  var t = text
      .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), '')
      .replaceAllMapped(RegExp(r'\[([^\]]*)\]\([^)]*\)'), (m) => m[1] ?? '')
      .replaceAll(RegExp(r'[#>*`_~]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (t.length > max) t = '${t.substring(0, max)}…';
  return t;
}

Color langColor(String? lang) {
  switch ((lang ?? '').toLowerCase()) {
    case 'c':
      return const Color(0xFF555555);
    case 'c++':
    case 'cpp':
      return const Color(0xFFF34B7D);
    case 'c#':
      return const Color(0xFF178600);
    case 'dart':
      return const Color(0xFF00B4AB);
    case 'typescript':
      return const Color(0xFF3178C6);
    case 'javascript':
      return const Color(0xFFF1E05A);
    case 'python':
      return const Color(0xFF3572A5);
    case 'rust':
      return const Color(0xFFDEA584);
    case 'go':
      return const Color(0xFF00ADD8);
    case 'openscad':
      return const Color(0xFFD4A72C);
    case 'markdown':
      return const Color(0xFF083FA1);
    case 'java':
      return const Color(0xFFB07219);
    case 'kotlin':
      return const Color(0xFFA97BFF);
    case 'swift':
      return const Color(0xFFF05138);
    case 'html':
      return const Color(0xFFE34C26);
    case 'css':
      return const Color(0xFF563D7C);
    case 'shell':
    case 'bash':
      return const Color(0xFF89E051);
    case 'vue':
      return const Color(0xFF41B883);
    case 'ruby':
      return const Color(0xFF701516);
    case 'php':
      return const Color(0xFF4F5D95);
    default:
      return const Color(0xFF8B949E);
  }
}

String langLabel(String ext) {
  switch (ext) {
    case 'c':
    case 'h':
      return 'C';
    case 'cpp':
    case 'cc':
    case 'cxx':
    case 'hpp':
      return 'C++';
    case 'dart':
      return 'Dart';
    case 'py':
      return 'Python';
    case 'js':
    case 'mjs':
      return 'JavaScript';
    case 'ts':
    case 'tsx':
    case 'jsx':
      return 'TypeScript';
    case 'json':
      return 'JSON';
    case 'yaml':
    case 'yml':
      return 'YAML';
    case 'md':
      return 'Markdown';
    case 'sh':
    case 'bash':
      return 'Shell';
    case 'scad':
      return 'OpenSCAD';
    case 'rs':
      return 'Rust';
    case 'go':
      return 'Go';
    case 'java':
      return 'Java';
    case 'kt':
      return 'Kotlin';
    case 'swift':
      return 'Swift';
    case 'html':
    case 'htm':
      return 'HTML';
    case 'css':
    case 'scss':
      return 'CSS';
    case 'xml':
      return 'XML';
    case 'cmake':
      return 'CMake';
    case 'txt':
      return 'Text';
    default:
      return ext.isEmpty ? 'Text' : ext.toUpperCase();
  }
}

String stateLabel(String kind, String state, bool merged) {
  if (kind == 'pull') {
    if (merged) return 'Merged';
    return state == 'open' ? 'Open' : 'Closed';
  }
  return state == 'open' ? 'Open' : 'Closed';
}
