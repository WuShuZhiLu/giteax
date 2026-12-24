import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/l10n.dart';
import '../core/models.dart';
import '../core/nav.dart';
import '../core/providers.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class OrgPage extends ConsumerStatefulWidget {
  const OrgPage({super.key, required this.org});

  final String org;

  @override
  ConsumerState<OrgPage> createState() => _OrgPageState();
}

class _OrgPageState extends ConsumerState<OrgPage> {
  Organization? _org;
  List<Repo>? _repos;
  List<GiteaUser> _members = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    final s = ref.read(sessionProvider);
    if (refresh) s.api.invalidate();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<dynamic>([
        s.api.org(widget.org).catchError((_) {
          final cached = (s.orgs ?? const <Organization>[])
              .where((o) => o.login == widget.org)
              .toList();
          return cached.isNotEmpty
              ? cached.first
              : Organization(
                  login: widget.org,
                  fullName: '',
                  avatarUrl: '',
                  description: '',
                  website: '',
                  location: '',
                );
        }),
        s.api.orgRepos(widget.org),
        s.api.orgMembers(widget.org).catchError((_) => <GiteaUser>[]),
      ]);
      if (!mounted) return;
      setState(() {
        _org = results[0] as Organization;
        _repos = results[1] as List<Repo>;
        _members = results[2] as List<GiteaUser>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.gc;
    final org = _org;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.org,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.text,
              ),
            ),
            Text(
              t('tabs.org.orgLabel'),
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ],
        ),
      ),
      body: _loading && _repos == null && org == null
          ? const SkeletonView(rows: 5)
          : _error != null && _repos == null
              ? ErrorView(message: _error!, onRetry: () => _load())
              : RefreshIndicator(
                  onRefresh: () => _load(refresh: true),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      if (org != null) ...[
                        CardBox(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              NetAvatar(
                                login: org.login,
                                url: org.avatarUrl,
                                size: 46,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      org.displayName,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (org.login != org.displayName)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Text(
                                          '@${org.login}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: c.muted,
                                          ),
                                        ),
                                      ),
                                    if (org.description.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          org.description,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: c.muted,
                                            height: 1.45,
                                          ),
                                        ),
                                      ),
                                    if (org.location.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.location_on_outlined,
                                              size: 14,
                                              color: c.faint,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                org.location,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: c.muted,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (org.website.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.link,
                                              size: 14,
                                              color: c.faint,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                org.website,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: c.accent,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      if (_members.isNotEmpty) ...[
                        SectionHeader(
                          t('tabs.org.members'),
                          trailing: Text(
                            t('tabs.org.memberCount', {
                              'count': _members.length,
                            }),
                            style: TextStyle(fontSize: 11, color: c.faint),
                          ),
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final m in _members)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: c.panel,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: c.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    NetAvatar(
                                      login: m.login,
                                      url: m.avatarUrl,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      m.displayName,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                      ],
                      SectionHeader(
                        t('nav.repos'),
                        trailing: _repos == null
                            ? null
                            : Text(
                                t('tabs.org.repoCount', {
                                  'count': _repos!.length,
                                }),
                                style: TextStyle(fontSize: 11, color: c.faint),
                              ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            t('tabs.refreshFailed', {'error': _error}),
                            style: TextStyle(fontSize: 12, color: c.red),
                          ),
                        ),
                      if (_repos == null)
                        const SkeletonView(rows: 3)
                      else if (_repos!.isEmpty)
                        EmptyView(
                          icon: Icons.folder_open,
                          text: t('tabs.org.emptyRepos'),
                        )
                      else
                        ..._repos!.map((r) => RepoRow(
                              repo: r,
                              onTap: () => context.push(
                                repoRoute(r.owner, r.name),
                              ),
                            )),
                    ],
                  ),
                ),
    );
  }
}
