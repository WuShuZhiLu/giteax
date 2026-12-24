import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/browser.dart';
import '../core/capabilities.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../core/util.dart';
import '../widgets/ci_status.dart';
import '../widgets/common.dart';

String _actionsUrl(String server, String owner, String name) =>
    '$server/$owner/$name/actions';

class ActionsPage extends ConsumerStatefulWidget {
  const ActionsPage({super.key, required this.owner, required this.name});

  final String owner;
  final String name;

  @override
  ConsumerState<ActionsPage> createState() => _ActionsPageState();
}

class _ActionsPageState extends ConsumerState<ActionsPage> {
  List<ActionRun>? _runs;
  bool _loading = true;
  bool _unsupported = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _unsupported = false;
    });
    final s = ref.read(sessionProvider);
    if (!s.capabilities.supports(Cap.actions)) {
      setState(() {
        _loading = false;
        _unsupported = true;
      });
      return;
    }
    try {
      final list = await s.api.actionRuns(widget.owner, widget.name);
      if (!mounted) return;
      setState(() {
        _runs = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.unsupported) s.capabilities.markUnsupported(Cap.actions);
      setState(() {
        _loading = false;
        _unsupported = e.unsupported;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _openBrowser() async {
    final s = ref.read(sessionProvider);
    final url = _actionsUrl(s.server, widget.owner, widget.name);
    final ok = await openInBrowser(url);
    if (!ok && mounted) showToast(context, t('widgets.markdown.linkCopied', {'url': url}));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final runs = _runs;
    Widget body;
    if (_loading && runs == null) {
      body = const LoadingView();
    } else if (_unsupported) {
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InfoNote(t('actions.unsupported')),
          const SizedBox(height: 16),
          Center(
            child: OutlinedButton.icon(
              onPressed: _openBrowser,
              icon: const Icon(Icons.open_in_browser, size: 16),
              label: Text(t('actions.openInBrowser')),
            ),
          ),
        ],
      );
    } else if (_error != null && runs == null) {
      body = ErrorView(message: _error!, onRetry: _load);
    } else if (runs == null || runs.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 60),
            EmptyView(icon: Icons.play_circle_outline, text: t('actions.empty')),
          ],
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: runs.length,
          itemBuilder: (context, i) {
            final r = runs[i];
            return CardBox(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ActionRunPage(
                    owner: widget.owner,
                    name: widget.name,
                    run: r,
                  ),
                ),
              ),
              child: Row(
                children: [
                  CiStatusPill(state: r.displayState),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          [
                            if (r.event.isNotEmpty) r.event,
                            if (r.headBranch.isNotEmpty) r.headBranch,
                            timeAgo(r.startedAt),
                          ].where((e) => e.isNotEmpty).join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 17, color: c.faint),
                ],
              ),
            );
          },
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(t('actions.title')),
        actions: [
          IconButton(
            tooltip: t('actions.openInBrowser'),
            onPressed: _openBrowser,
            icon: Icon(Icons.open_in_browser, size: 19, color: c.muted),
          ),
          IconButton(
            tooltip: t('common.refresh'),
            onPressed: _loading ? null : _load,
            icon: Icon(Icons.refresh, size: 20, color: c.muted),
          ),
        ],
      ),
      body: body,
    );
  }
}

class ActionRunPage extends ConsumerStatefulWidget {
  const ActionRunPage({
    super.key,
    required this.owner,
    required this.name,
    required this.run,
  });

  final String owner;
  final String name;
  final ActionRun run;

  @override
  ConsumerState<ActionRunPage> createState() => _ActionRunPageState();
}

class _ActionRunPageState extends ConsumerState<ActionRunPage> {
  late ActionRun _run = widget.run;
  List<ActionJob>? _jobs;
  bool _loading = true;
  bool _unsupported = false;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _unsupported = false;
    });
    final s = ref.read(sessionProvider);
    if (!s.capabilities.supports(Cap.actions)) {
      setState(() {
        _loading = false;
        _unsupported = true;
      });
      return;
    }
    try {
      final list = await s.api.actionJobs(widget.owner, widget.name, _run.id);
      if (!mounted) return;
      setState(() {
        _jobs = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.unsupported) s.capabilities.markUnsupported(Cap.actions);
      setState(() {
        _loading = false;
        _unsupported = e.unsupported;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  String get _browserUrl {
    if (_run.htmlUrl.isNotEmpty) return _run.htmlUrl;
    final s = ref.read(sessionProvider);
    return _actionsUrl(s.server, widget.owner, widget.name);
  }

  Future<void> _openBrowser() async {
    final url = _browserUrl;
    final ok = await openInBrowser(url);
    if (!ok && mounted) showToast(context, t('widgets.markdown.linkCopied', {'url': url}));
  }

  Future<void> _rerun() async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('actions.rerun')),
        content: Text(t('actions.rerunConfirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('common.cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('actions.rerun'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final s = ref.read(sessionProvider);
    try {
      await s.api.rerunActionRun(widget.owner, widget.name, _run.id);
      s.cache.clear();
      if (mounted) {
        setState(() {
          _busy = false;
          _run = ActionRun(
            id: _run.id,
            title: _run.title,
            event: _run.event,
            status: 'queued',
            conclusion: '',
            headBranch: _run.headBranch,
            headSha: _run.headSha,
            htmlUrl: _run.htmlUrl,
            startedAt: _run.startedAt,
            completedAt: null,
            runNumber: _run.runNumber,
          );
        });
        showToast(context, t('actions.rerunStarted'));
        await _load();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showToast(context, t('detail.operationFailed', {'error': e.message}));
      }
    } finally {
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('actions.cancel')),
        content: Text(t('actions.cancelConfirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('common.cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('actions.cancel'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final s = ref.read(sessionProvider);
    try {
      await s.api.cancelActionRun(widget.owner, widget.name, _run.id);
      s.cache.clear();
      if (mounted) {
        setState(() {
          _busy = false;
          _run = ActionRun(
            id: _run.id,
            title: _run.title,
            event: _run.event,
            status: 'completed',
            conclusion: 'cancelled',
            headBranch: _run.headBranch,
            headSha: _run.headSha,
            htmlUrl: _run.htmlUrl,
            startedAt: _run.startedAt,
            completedAt: _run.completedAt,
            runNumber: _run.runNumber,
          );
        });
        showToast(context, t('actions.cancelled'));
        await _load();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showToast(context, t('detail.operationFailed', {'error': e.message}));
      }
    } finally {
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final jobs = _jobs;
    return Scaffold(
      appBar: AppBar(
        title: Text(t('actions.title')),
        actions: [
          IconButton(
            tooltip: t('actions.openInBrowser'),
            onPressed: _openBrowser,
            icon: Icon(Icons.open_in_browser, size: 19, color: c.muted),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            CardBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _run.title,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.35),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      CiStatusPill(state: _run.displayState),
                      if (_run.event.isNotEmpty) CodeChip(_run.event),
                      if (_run.headBranch.isNotEmpty) CodeChip(_run.headBranch),
                      Text(
                        timeAgo(_run.startedAt),
                        style: TextStyle(fontSize: 11.5, color: c.muted),
                      ),
                    ],
                  ),
                  if (_run.isActive || _run.isDone) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        if (_run.isActive)
                          OutlinedButton.icon(
                            key: const ValueKey('run-cancel'),
                            onPressed: _busy ? null : _cancel,
                            icon: const Icon(Icons.stop_circle_outlined, size: 16),
                            label: Text(t('actions.cancel')),
                          ),
                        if (_run.isDone)
                          OutlinedButton.icon(
                            key: const ValueKey('run-rerun'),
                            onPressed: _busy ? null : _rerun,
                            icon: const Icon(Icons.replay, size: 16),
                            label: Text(t('actions.rerun')),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            SectionHeader(t('actions.jobs')),
            if (_loading && jobs == null)
              const LoadingView()
            else if (_unsupported)
              Column(
                children: [
                  InfoNote(t('actions.jobsUnsupported')),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _openBrowser,
                    icon: const Icon(Icons.open_in_browser, size: 16),
                    label: Text(t('actions.openInBrowser')),
                  ),
                ],
              )
            else if (_error != null && jobs == null)
              ErrorView(message: _error!, onRetry: _load)
            else if (jobs == null || jobs.isEmpty)
              InfoNote(t('actions.noJobs'))
            else
              ...jobs.map((j) => CardBox(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ActionLogPage(
                          owner: widget.owner,
                          name: widget.name,
                          runId: _run.id,
                          job: j,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                j.name.isEmpty ? '#${j.id}' : j.name,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 3,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  CiStatusPill(state: j.displayState, dense: true),
                                  if (j.runnerName.isNotEmpty)
                                    Text(
                                      j.runnerName,
                                      style: TextStyle(fontSize: 11, color: c.muted),
                                    ),
                                  Text(
                                    timeAgo(j.startedAt),
                                    style: TextStyle(fontSize: 11, color: c.muted),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ActionLogPage(
                                owner: widget.owner,
                                name: widget.name,
                                runId: _run.id,
                                job: j,
                              ),
                            ),
                          ),
                          child: Text(t('actions.viewLogs')),
                        ),
                      ],
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}

class ActionLogPage extends ConsumerStatefulWidget {
  const ActionLogPage({
    super.key,
    required this.owner,
    required this.name,
    required this.runId,
    required this.job,
  });

  final String owner;
  final String name;
  final int runId;
  final ActionJob job;

  @override
  ConsumerState<ActionLogPage> createState() => _ActionLogPageState();
}

class _ActionLogPageState extends ConsumerState<ActionLogPage> {
  static const int maxLogChars = 200000;
  String? _log;
  bool _loading = true;
  bool _unsupported = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _unsupported = false;
    });
    final s = ref.read(sessionProvider);
    if (!s.capabilities.supports(Cap.actions)) {
      setState(() {
        _loading = false;
        _unsupported = true;
      });
      return;
    }
    try {
      final text = await s.api.actionJobLogs(
        widget.owner,
        widget.name,
        widget.runId,
        widget.job.id,
      );
      if (!mounted) return;
      setState(() {
        _log = text;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.unsupported) s.capabilities.markUnsupported(Cap.actions);
      setState(() {
        _loading = false;
        _unsupported = e.unsupported;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final raw = _log ?? '';
    final truncated = raw.length > maxLogChars;
    final shown = truncated ? raw.substring(0, maxLogChars) : raw;
    return Scaffold(
      appBar: AppBar(
        title: Text(t('actions.logs')),
        actions: [
          if (raw.isNotEmpty)
            IconButton(
              tooltip: t('actions.copyLogs'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: shown));
                if (context.mounted) showToast(context, t('actions.logsCopied'));
              },
              icon: Icon(Icons.copy, size: 18, color: c.muted),
            ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : _unsupported
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    InfoNote(t('actions.logsUnsupported')),
                    const SizedBox(height: 12),
                    InfoNote(_error ?? ''),
                  ],
                )
              : _error != null
                  ? ErrorView(message: _error!, onRetry: _load)
                  : raw.trim().isEmpty
                      ? EmptyView(
                          icon: Icons.article_outlined,
                          text: t('actions.logsEmpty'),
                        )
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                          children: [
                            Text(
                              widget.job.name,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                            ),
                            if (truncated)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  t('actions.logsTruncated', {'max': maxLogChars}),
                                  style: TextStyle(fontSize: 11.5, color: c.yellow),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: c.inset,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: c.border),
                              ),
                              child: SelectableText(
                                shown,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  height: 1.45,
                                  color: c.text,
                                ),
                              ),
                            ),
                          ],
                        ),
    );
  }
}
