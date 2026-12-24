import 'package:flutter/material.dart';

import 'theme.dart';

class _Lang {
  const _Lang({
    this.keywords = const {},
    this.types = const {},
    this.lineComments = const ['//'],
    this.blockComment = true,
    this.hashWord = false,
    this.upperAsType = false,
  });

  final Set<String> keywords;
  final Set<String> types;
  final List<String> lineComments;
  final bool blockComment;
  final bool hashWord;
  final bool upperAsType;
}

const _cKeywords = {
  'static', 'const', 'void', 'int', 'char', 'short', 'long', 'float', 'double',
  'unsigned', 'signed', 'bool', 'return', 'if', 'else', 'for', 'while', 'do',
  'struct', 'typedef', 'enum', 'union', 'break', 'continue', 'sizeof', 'switch',
  'case', 'default', 'goto', 'extern', 'volatile', 'inline', 'register', 'true',
  'false', 'nullptr', 'NULL', 'auto', 'class', 'public', 'private', 'protected',
  'template', 'namespace', 'using', 'new', 'delete', 'try', 'catch', 'throw',
  'explicit', 'virtual', 'override', 'final', 'operator', 'this', 'friend',
};

const _cTypes = {
  'uint8_t', 'uint16_t', 'uint32_t', 'uint64_t', 'int8_t', 'int16_t', 'int32_t',
  'int64_t', 'size_t', 'ssize_t', 'uintptr_t', 'intptr_t',
};

const _dartKeywords = {
  'abstract', 'as', 'async', 'await', 'base', 'break', 'case', 'catch', 'class',
  'const', 'continue', 'covariant', 'default', 'deferred', 'do', 'else', 'enum',
  'export', 'extends', 'extension', 'external', 'factory', 'false', 'final',
  'finally', 'for', 'get', 'hide', 'if', 'implements', 'import', 'in', 'interface',
  'is', 'late', 'library', 'mixin', 'new', 'null', 'on', 'operator', 'part',
  'required', 'rethrow', 'return', 'sealed', 'set', 'show', 'static', 'super',
  'switch', 'sync', 'this', 'throw', 'true', 'try', 'typedef', 'var', 'when',
  'while', 'with', 'yield',
};

const _dartTypes = {
  'int', 'double', 'num', 'String', 'bool', 'List', 'Map', 'Set', 'Future',
  'Stream', 'void', 'dynamic', 'Object', 'Iterable', 'Widget', 'BuildContext',
  'TextStyle', 'Color', 'WidgetRef', 'WidgetState',
};

const _jsKeywords = {
  'async', 'await', 'break', 'case', 'catch', 'class', 'const', 'continue',
  'debugger', 'default', 'delete', 'do', 'else', 'export', 'extends', 'finally',
  'for', 'function', 'if', 'import', 'in', 'instanceof', 'let', 'new', 'of',
  'return', 'static', 'super', 'switch', 'this', 'throw', 'try', 'typeof', 'var',
  'void', 'while', 'with', 'yield', 'true', 'false', 'null', 'undefined',
};

const _jsTypes = {
  'console', 'JSON', 'Math', 'Array', 'Object', 'String', 'Number', 'Boolean',
  'Promise', 'Map', 'Set', 'RegExp', 'Date', 'Error', 'any', 'number', 'string',
  'boolean', 'never', 'unknown', 'interface', 'type', 'enum', 'implements',
  'public', 'private', 'protected', 'readonly', 'declare', 'namespace',
};

const _pyKeywords = {
  'False', 'None', 'True', 'and', 'as', 'assert', 'async', 'await', 'break',
  'class', 'continue', 'def', 'del', 'elif', 'else', 'except', 'finally', 'for',
  'from', 'global', 'if', 'import', 'in', 'is', 'lambda', 'nonlocal', 'not',
  'or', 'pass', 'raise', 'return', 'try', 'while', 'with', 'yield', 'self',
};

const _goKeywords = {
  'break', 'case', 'chan', 'const', 'continue', 'default', 'defer', 'else',
  'fallthrough', 'for', 'func', 'go', 'goto', 'if', 'import', 'interface', 'map',
  'package', 'range', 'return', 'select', 'struct', 'switch', 'type', 'var',
  'true', 'false', 'nil',
};

const _rsKeywords = {
  'as', 'async', 'await', 'break', 'const', 'continue', 'crate', 'dyn', 'else',
  'enum', 'extern', 'false', 'fn', 'for', 'if', 'impl', 'in', 'let', 'loop',
  'match', 'mod', 'move', 'mut', 'pub', 'ref', 'return', 'self', 'Self', 'static',
  'struct', 'super', 'trait', 'true', 'type', 'unsafe', 'use', 'where', 'while',
};

const _rsTypes = {
  'i8', 'i16', 'i32', 'i64', 'i128', 'u8', 'u16', 'u32', 'u64', 'u128', 'usize',
  'isize', 'f32', 'f64', 'bool', 'char', 'str', 'String', 'Vec', 'Option',
  'Result', 'Box',
};

const _javaKeywords = {
  'abstract', 'assert', 'boolean', 'break', 'byte', 'case', 'catch', 'char',
  'class', 'const', 'continue', 'default', 'do', 'double', 'else', 'enum',
  'extends', 'final', 'finally', 'float', 'for', 'goto', 'if', 'implements',
  'import', 'instanceof', 'int', 'interface', 'long', 'native', 'new', 'package',
  'private', 'protected', 'public', 'return', 'short', 'static', 'strictfp',
  'super', 'switch', 'synchronized', 'this', 'throw', 'throws', 'transient',
  'try', 'void', 'volatile', 'while', 'true', 'false', 'null', 'var',
};

const _javaTypes = {
  'String', 'Integer', 'Long', 'Double', 'Float', 'Boolean', 'Character',
  'Object', 'List', 'Map', 'Set', 'ArrayList', 'HashMap', 'Optional', 'Stream',
};

const _ktKeywords = {
  'package', 'import', 'class', 'interface', 'object', 'fun', 'val', 'var', 'if',
  'else', 'when', 'for', 'while', 'do', 'return', 'break', 'continue', 'try',
  'catch', 'finally', 'throw', 'is', 'in', 'as', 'by', 'constructor', 'init',
  'this', 'super', 'override', 'open', 'abstract', 'private', 'public',
  'protected', 'internal', 'data', 'sealed', 'enum', 'companion', 'suspend',
  'lateinit', 'vararg', 'true', 'false', 'null', 'typealias', 'where',
};

const _shKeywords = {
  'if', 'then', 'else', 'elif', 'fi', 'for', 'while', 'do', 'done', 'case',
  'esac', 'function', 'in', 'export', 'local', 'readonly', 'return', 'exit',
  'echo', 'cd', 'source', 'alias', 'true', 'false', 'set', 'unset',
};

const _yamlKeywords = {'true', 'false', 'null', 'yes', 'no', 'on', 'off', '~'};

const _scadKeywords = {
  'module', 'function', 'for', 'if', 'else', 'let', 'include', 'use', 'true',
  'false', 'undef', 'each', 'intersection_for', 'assign',
};

const _cmakeKeywords = {
  'cmake_minimum_required', 'project', 'add_library', 'add_executable',
  'target_link_libraries', 'target_include_directories', 'target_compile_options',
  'set', 'if', 'else', 'elseif', 'endif', 'foreach', 'endforeach', 'include',
  'option', 'message', 'find_package', 'install', 'file', 'string', 'list',
  'enable_testing', 'add_test', 'configure_file',
};

_Lang _langFor(String? ext) {
  final e = (ext ?? '').toLowerCase();
  switch (e) {
    case 'c':
    case 'h':
      return const _Lang(keywords: _cKeywords, types: _cTypes, hashWord: true, upperAsType: true);
    case 'cpp':
    case 'cc':
    case 'cxx':
    case 'hpp':
    case 'hh':
    case 'ino':
      return const _Lang(keywords: _cKeywords, types: _cTypes, hashWord: true, upperAsType: true);
    case 'dart':
      return const _Lang(keywords: _dartKeywords, types: _dartTypes, upperAsType: true);
    case 'js':
    case 'mjs':
    case 'jsx':
    case 'ts':
    case 'tsx':
      return const _Lang(keywords: _jsKeywords, types: _jsTypes, upperAsType: true);
    case 'py':
      return const _Lang(keywords: _pyKeywords, lineComments: ['#'], blockComment: false, upperAsType: true);
    case 'go':
      return const _Lang(keywords: _goKeywords, types: {}, upperAsType: true);
    case 'rs':
      return const _Lang(keywords: _rsKeywords, types: _rsTypes, upperAsType: true);
    case 'java':
      return const _Lang(keywords: _javaKeywords, types: _javaTypes, upperAsType: true);
    case 'kt':
    case 'kts':
      return const _Lang(keywords: _ktKeywords, types: {}, upperAsType: true);
    case 'swift':
      return const _Lang(keywords: {'class', 'struct', 'enum', 'protocol', 'extension', 'func', 'let', 'var', 'if', 'else', 'guard', 'switch', 'case', 'default', 'for', 'in', 'while', 'repeat', 'return', 'break', 'continue', 'throw', 'throws', 'try', 'catch', 'import', 'public', 'private', 'internal', 'fileprivate', 'open', 'final', 'static', 'override', 'init', 'deinit', 'self', 'Self', 'nil', 'true', 'false', 'async', 'await'}, upperAsType: true);
    case 'sh':
    case 'bash':
    case 'zsh':
      return const _Lang(keywords: _shKeywords, lineComments: ['#'], blockComment: false);
    case 'yaml':
    case 'yml':
    case 'toml':
    case 'ini':
    case 'conf':
      return const _Lang(keywords: _yamlKeywords, lineComments: ['#'], blockComment: false);
    case 'json':
      return const _Lang(keywords: {}, lineComments: [], blockComment: false);
    case 'scad':
      return const _Lang(keywords: _scadKeywords);
    case 'cmake':
      return const _Lang(keywords: _cmakeKeywords, lineComments: ['#'], blockComment: false);
    case 'html':
    case 'htm':
    case 'xml':
    case 'svg':
      return const _Lang(keywords: {'DOCTYPE', 'doctype'}, lineComments: [], blockComment: false);
    case 'css':
    case 'scss':
      return const _Lang(keywords: {'important', 'media', 'import', 'keyframes', 'font-face'});
    case 'proto':
      return const _Lang(keywords: {'syntax', 'package', 'import', 'option', 'message', 'service', 'rpc', 'returns', 'repeated', 'optional', 'required', 'enum', 'oneof', 'reserved', 'map', 'stream'});
    default:
      return const _Lang(keywords: {}, hashWord: true);
  }
}

class _State {
  bool inBlock = false;
}

bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;
bool _isHex(String c) {
  final u = c.codeUnitAt(0);
  return (u >= 48 && u <= 57) || (u >= 65 && u <= 70) || (u >= 97 && u <= 102);
}
bool _isLetter(String c) {
  final u = c.codeUnitAt(0);
  return (u >= 65 && u <= 90) || (u >= 97 && u <= 122);
}
bool _isIdentStart(String c) => _isLetter(c) || c == '_' || c == r'$';
bool _isIdentChar(String c) => _isLetter(c) || _isDigit(c) || c == '_' || c == r'$';
bool _isUpper(String c) {
  final u = c.codeUnitAt(0);
  return u >= 65 && u <= 90;
}

List<TextSpan> _highlightLine(String line, _Lang lang, GiteaxColors c, _State st) {
  final spans = <TextSpan>[];
  final buf = StringBuffer();

  void flush() {
    if (buf.isNotEmpty) {
      spans.add(TextSpan(text: buf.toString(), style: TextStyle(color: c.text)));
      buf.clear();
    }
  }

  var i = 0;
  final n = line.length;
  while (i < n) {
    if (st.inBlock) {
      final end = line.indexOf('*/', i);
      flush();
      if (end < 0) {
        spans.add(TextSpan(text: line.substring(i), style: TextStyle(color: c.com)));
        return spans;
      }
      spans.add(TextSpan(text: line.substring(i, end + 2), style: TextStyle(color: c.com)));
      i = end + 2;
      st.inBlock = false;
      continue;
    }

    if (lang.blockComment && line.startsWith('/*', i)) {
      final end = line.indexOf('*/', i + 2);
      flush();
      if (end < 0) {
        spans.add(TextSpan(text: line.substring(i), style: TextStyle(color: c.com)));
        st.inBlock = true;
        i = n;
        break;
      }
      spans.add(TextSpan(text: line.substring(i, end + 2), style: TextStyle(color: c.com)));
      i = end + 2;
      continue;
    }

    var isLineComment = false;
    for (final prefix in lang.lineComments) {
      if (line.startsWith(prefix, i)) {
        isLineComment = true;
        break;
      }
    }
    if (isLineComment) {
      flush();
      spans.add(TextSpan(text: line.substring(i), style: TextStyle(color: c.com)));
      break;
    }

    final ch = line[i];

    if (lang.hashWord && ch == '#') {
      var j = i + 1;
      while (j < n && _isLetter(line[j])) {
        j++;
      }
      flush();
      spans.add(TextSpan(text: line.substring(i, j), style: TextStyle(color: c.kw)));
      i = j;
      continue;
    }

    if (ch == '"' || ch == "'" || ch == '`') {
      var j = i + 1;
      while (j < n) {
        final cj = line[j];
        if (cj == '\\') {
          j += 2;
          continue;
        }
        if (cj == ch) {
          j++;
          break;
        }
        j++;
      }
      if (j > n) j = n;
      flush();
      spans.add(TextSpan(text: line.substring(i, j), style: TextStyle(color: c.str)));
      i = j;
      continue;
    }

    if (_isDigit(ch) && (i == 0 || !_isIdentChar(line[i - 1]))) {
      var j = i;
      if (ch == '0' && i + 1 < n && (line[i + 1] == 'x' || line[i + 1] == 'X')) {
        j = i + 2;
        while (j < n && _isHex(line[j])) {
          j++;
        }
      } else {
        while (j < n && (_isDigit(line[j]) || line[j] == '.' || line[j] == '_')) {
          j++;
        }
      }
      flush();
      spans.add(TextSpan(text: line.substring(i, j), style: TextStyle(color: c.num)));
      i = j;
      continue;
    }

    if (_isIdentStart(ch)) {
      var j = i + 1;
      while (j < n && _isIdentChar(line[j])) {
        j++;
      }
      final word = line.substring(i, j);
      if (lang.keywords.contains(word)) {
        flush();
        spans.add(TextSpan(
          text: word,
          style: TextStyle(color: c.kw, fontWeight: FontWeight.w500),
        ));
      } else if (lang.types.contains(word) ||
          (lang.upperAsType && word.length > 1 && _isUpper(word[0]))) {
        flush();
        spans.add(TextSpan(text: word, style: TextStyle(color: c.typ)));
      } else {
        buf.write(word);
      }
      i = j;
      continue;
    }

    buf.write(ch);
    i++;
  }
  flush();
  return spans;
}

/// Returns highlighted spans per source line.
List<List<TextSpan>> highlightLines(String code, String? ext, GiteaxColors c) {
  final lang = _langFor(ext);
  final state = _State();
  final normalized = code.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final out = <List<TextSpan>>[];
  for (final line in normalized.split('\n')) {
    out.add(_highlightLine(line, lang, c, state));
  }
  return out;
}
