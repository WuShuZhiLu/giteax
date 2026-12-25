import 'package:flutter/material.dart';

import '../core/filters.dart';
import '../core/l10n.dart';
import '../core/theme.dart';

/// 打开 Issue / PR 多维筛选面板；取消返回 null。
Future<IssueFilter?> showIssueFilterSheet(
  BuildContext context, {
  required IssueFilter initial,
  required FilterFacets facets,
}) {
  return showModalBottomSheet<IssueFilter>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _FilterSheet(initial: initial, facets: facets),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial, required this.facets});

  final IssueFilter initial;
  final FilterFacets facets;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late IssueFilter _f = widget.initial;

  Widget _section(BuildContext context, String title, Widget child) {
    final c = context.gc;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.muted),
          ),
          const SizedBox(height: 7),
          child,
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String label, bool on, VoidCallback onTap) {
    final c = context.gc;
    return FilterChip(
      label: Text(label, style: TextStyle(fontSize: 12, color: on ? c.accent : c.muted)),
      selected: on,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      backgroundColor: Colors.transparent,
      selectedColor: c.accent.withValues(alpha: 0.16),
      side: BorderSide(color: on ? c.accent.withValues(alpha: 0.5) : c.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final facets = widget.facets;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 12),
                child: Row(
                  children: [
                    Text(
                      t('widgets.filter.title'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _f.hasExtra
                          ? () => setState(() => _f = _f.clearExtra())
                          : null,
                      child: Text(t('widgets.filter.clear')),
                    ),
                  ],
                ),
              ),
              if (facets.labels.isNotEmpty)
                _section(
                  context,
                  t('widgets.filter.labels'),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: facets.labels.map((name) {
                      final on = _f.labels.contains(name);
                      return _chip(context, name, on, () {
                        final next = {..._f.labels};
                        if (!next.add(name)) next.remove(name);
                        setState(() => _f = _f.copyWith(labels: next));
                      });
                    }).toList(),
                  ),
                ),
              if (facets.authors.isNotEmpty)
                _section(
                  context,
                  t('widgets.filter.author'),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      _chip(context, t('widgets.filter.all'), _f.author.isEmpty, () {
                        setState(() => _f = _f.copyWith(author: ''));
                      }),
                      ...facets.authors.map((a) {
                        final on = _f.author == a;
                        return _chip(context, a, on, () {
                          setState(() => _f = _f.copyWith(author: on ? '' : a));
                        });
                      }),
                    ],
                  ),
                ),
              if (facets.assignees.isNotEmpty)
                _section(
                  context,
                  t('widgets.filter.assignee'),
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      _chip(context, t('widgets.filter.all'), _f.assignee.isEmpty, () {
                        setState(() => _f = _f.copyWith(assignee: ''));
                      }),
                      ...facets.assignees.map((a) {
                        final on = _f.assignee == a;
                        return _chip(context, a, on, () {
                          setState(() => _f = _f.copyWith(assignee: on ? '' : a));
                        });
                      }),
                    ],
                  ),
                ),
              if (facets.labels.isEmpty &&
                  facets.authors.isEmpty &&
                  facets.assignees.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    t('widgets.filter.empty'),
                    style: TextStyle(fontSize: 12, color: c.faint),
                  ),
                ),
              const SizedBox(height: 6),
              FilledButton(
                onPressed: () => Navigator.pop(context, _f),
                style: FilledButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(t('common.done')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
