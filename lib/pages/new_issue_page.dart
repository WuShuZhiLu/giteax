import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/l10n.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/markdown_editor.dart';

class NewIssuePage extends ConsumerStatefulWidget {
  const NewIssuePage({super.key, required this.owner, required this.name});

  final String owner;
  final String name;

  @override
  ConsumerState<NewIssuePage> createState() => _NewIssuePageState();
}

class _NewIssuePageState extends ConsumerState<NewIssuePage> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  bool _busy = false;
  String? _error;
  late String _titleKey;
  late String _bodyKey;

  @override
  void initState() {
    super.initState();
    final s = ref.read(sessionProvider);
    final target = '${widget.owner}/${widget.name}';
    _titleKey = s.draftKey('issue:new:title', target: target);
    _bodyKey = s.draftKey('issue:new:body', target: target);
    _title.text = s.draft(_titleKey);
    _body.text = s.draft(_bodyKey);
    _title.addListener(() => ref.read(sessionProvider).saveDraft(_titleKey, _title.text));
    _body.addListener(() => ref.read(sessionProvider).saveDraft(_bodyKey, _body.text));
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = t('detail.titleRequired'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final s = ref.read(sessionProvider);
    try {
      await s.api.createIssue(
            widget.owner,
            widget.name,
            title: title,
            body: _body.text.trim(),
          );
      await s.clearDraft(_titleKey);
      await s.clearDraft(_bodyKey);
      s.cache.clear();
      if (mounted) {
        showToast(context, t('detail.issueCreated'));
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = t('detail.operationFailed', {
            'error': e is ApiException ? e.message : '$e',
          });
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Scaffold(
      appBar: AppBar(title: Text(t('detail.newIssue'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          children: [
            Text(
              '${widget.owner}/${widget.name}',
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                labelText: t('detail.issueTitle'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            MarkdownEditor(
              controller: _body,
              labelText: t('detail.issueBody'),
              hintText: t('detail.issueBody'),
              minLines: 5,
              maxLines: 12,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  style: TextStyle(fontSize: 12.5, color: c.red),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(t('detail.createIssue')),
            ),
          ],
        ),
      ),
    );
  }
}
