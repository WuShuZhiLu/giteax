import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/capabilities.dart';
import '../core/l10n.dart';
import '../core/links.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/common.dart';
import '../widgets/markdown_editor.dart';

/// 编辑 Issue / PR 的标题、正文、状态、标签、指派人、里程碑与截止日期。
/// 保存成功后 `pop(true)`，由详情页刷新。
class EditIssuePage extends ConsumerStatefulWidget {
  const EditIssuePage({
    super.key,
    required this.owner,
    required this.name,
    required this.number,
  });

  final String owner;
  final String name;
  final int number;

  @override
  ConsumerState<EditIssuePage> createState() => _EditIssuePageState();
}

class _EditIssuePageState extends ConsumerState<EditIssuePage> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  String? _error;

  Issue? _issue;
  List<IssueLabel>? _labels;
  List<Milestone>? _milestones;
  List<GiteaUser>? _assignees;
  Set<int> _labelIds = {};
  Set<String> _assigneeLogins = {};
  int _milestoneId = 0;
  DateTime? _dueDate;
  bool _clearDueDate = false;
  String _state = 'open';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final s = ref.read(sessionProvider);
    final api = s.api;
    try {
      final issue = await api.issue(widget.owner, widget.name, widget.number);
      Future<List<T>?> optional<T>(
        String capability,
        Future<List<T>> Function() fn,
      ) async {
        if (!s.capabilities.supports(capability)) return null;
        try {
          return await fn();
        } on ApiException catch (e) {
          if (e.unsupported) {
            s.capabilities.markUnsupported(capability);
            return null;
          }
          return null;
        } catch (_) {
          return null;
        }
      }

      final labels = await optional(
        Cap.labels,
        () => api.repoLabels(widget.owner, widget.name),
      );
      final milestones = await optional(
        Cap.milestones,
        () => api.repoMilestones(widget.owner, widget.name),
      );
      final assignees = await optional(
        Cap.assignees,
        () => api.repoAssignees(widget.owner, widget.name),
      );
      if (!mounted) return;
      _title.text = issue.title;
      _body.text = issue.body;
      setState(() {
        _issue = issue;
        _state = issue.state;
        _labels = labels;
        _milestones = milestones;
        _assignees = assignees;
        final knownLabelIds = (labels ?? const <IssueLabel>[]).map((l) => l.id).toSet();
        _labelIds = {
          for (final l in issue.labels)
            if (l.id > 0 && knownLabelIds.contains(l.id)) l.id,
        };
        _assigneeLogins = issue.assignees.toSet();
        _milestoneId = issue.milestoneId;
        _dueDate = issue.dueDate;
        _clearDueDate = false;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : '$e';
        _loading = false;
      });
    }
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
    );
    if (picked == null) return;
    setState(() {
      _dueDate = picked;
      _clearDueDate = false;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      showToast(context, t('detail.titleRequired'));
      return;
    }
    setState(() => _busy = true);
    final s = ref.read(sessionProvider);
    try {
      await s.api.editIssue(
        widget.owner,
        widget.name,
        widget.number,
        title: title,
        body: _body.text,
        state: _state,
        labelIds: _labels == null ? null : (_labelIds.toList()..sort()),
        assignees: _assignees == null ? null : (_assigneeLogins.toList()..sort()),
        milestoneId: _milestones == null ? null : _milestoneId,
        dueDate: _clearDueDate || _dueDate == null
            ? null
            : _dueDate!.toUtc().toIso8601String(),
        clearDueDate: _clearDueDate && _dueDate == null,
      );
      s.cache.clear();
      if (mounted) {
        showToast(context, t('detail.saved'));
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        showToast(
          context,
          t('detail.operationFailed', {
            'error': e is ApiException ? e.message : '$e',
          }),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    return Scaffold(
      appBar: AppBar(
        title: Text(t('detail.editItem')),
        actions: [
          TextButton(
            onPressed: _busy || _loading || _issue == null ? null : _save,
            child: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(t('common.save')),
          ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : (_error != null || _issue == null
              ? ErrorView(message: _error ?? t('detail.loadFailed'), onRetry: _load)
              : _form(context, c)),
    );
  }

  Widget _form(BuildContext context, GiteaxColors c) {
    final issue = _issue!;
    final linkCtx = LinkContext(
      server: ref.read(sessionProvider).server,
      owner: widget.owner,
      repo: widget.name,
      basePath: '',
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
      children: [
        Text(
          '${widget.owner}/${widget.name} #${widget.number}',
          style: TextStyle(fontSize: 12, color: c.muted),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('edit-title'),
          controller: _title,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            labelText: t('detail.issueTitle'),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        MarkdownEditor(
          key: const ValueKey('edit-body'),
          controller: _body,
          labelText: t('detail.issueBody'),
          hintText: t('detail.issueBody'),
          minLines: 5,
          maxLines: 14,
          linkContext: linkCtx,
        ),
        SectionHeader(t('detail.stateUpdated')),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: Text(t('repo.state.open')),
              selected: _state == 'open',
              onSelected: (_) => setState(() => _state = 'open'),
            ),
            ChoiceChip(
              label: Text(t('repo.state.closed')),
              selected: _state == 'closed',
              onSelected: (_) => setState(() => _state = 'closed'),
            ),
          ],
        ),
        if (_labels != null) ...[
          SectionHeader(t('detail.editLabels')),
          if (_labels!.isEmpty)
            Text(issue.labels.isEmpty ? '—' : issue.labels.map((e) => e.name).join(', '),
                style: TextStyle(fontSize: 12, color: c.muted))
          else
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final l in _labels!)
                  FilterChip(
                    label: Text(l.name),
                    selected: _labelIds.contains(l.id),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _labelIds.add(l.id);
                      } else {
                        _labelIds.remove(l.id);
                      }
                    }),
                  ),
              ],
            ),
        ],
        if (_assignees != null) ...[
          SectionHeader(t('detail.editAssignees')),
          if (_assignees!.isEmpty)
            Text('—', style: TextStyle(fontSize: 12, color: c.muted))
          else
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final u in _assignees!)
                  FilterChip(
                    label: Text(u.login),
                    selected: _assigneeLogins.contains(u.login),
                    onSelected: (on) => setState(() {
                      if (on) {
                        _assigneeLogins.add(u.login);
                      } else {
                        _assigneeLogins.remove(u.login);
                      }
                    }),
                  ),
              ],
            ),
        ],
        if (_milestones != null) ...[
          SectionHeader(t('detail.editMilestone')),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              ChoiceChip(
                label: Text(t('detail.noMilestone')),
                selected: _milestoneId == 0,
                onSelected: (_) => setState(() => _milestoneId = 0),
              ),
              for (final m in _milestones!)
                ChoiceChip(
                  label: Text(m.title),
                  selected: _milestoneId == m.id,
                  onSelected: (_) => setState(() => _milestoneId = m.id),
                ),
            ],
          ),
        ],
        SectionHeader(t('detail.editDueDate')),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: _pickDueDate,
              icon: const Icon(Icons.event_outlined, size: 16),
              label: Text(
                _dueDate == null
                    ? t('detail.setDueDate')
                    : t('detail.dueDateLabel', {'date': formatDate(_dueDate)}),
              ),
            ),
            if (_dueDate != null) ...[
              const SizedBox(width: 6),
              TextButton(
                onPressed: () => setState(() {
                  _dueDate = null;
                  _clearDueDate = true;
                }),
                child: Text(t('detail.clearDueDate')),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
