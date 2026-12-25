import 'package:flutter_test/flutter_test.dart';
import 'package:giteax/core/api.dart';
import 'package:giteax/core/session.dart';

import 'fake_gitea.dart';
import 'package:giteax/core/l10n.dart';

Session _session(FakeGiteaAdapter adapter) => Session()
  ..server = 'https://gitea.example.com'
  ..debugSetDio(fakeDio(adapter));

Map<String, dynamic> _issue(int num, {bool pull = false}) => {
      'number': num,
      'title': 'issue-title-$num',
      'state': 'open',
      'repository': {'full_name': 'o/r'},
      if (pull) 'pull_request': {'url': 'https://example.com'},
    };

void main() {
  setUp(() {
    L10n.lang = 'zh';
  });
  test('issueSearch 传递 type 与 assigned，解析 repository.full_name', () async {
    final adapter = FakeGiteaAdapter((o) => FakeResponse([_issue(1), _issue(2, pull: true)]));
    final api = _session(adapter).api;

    final items = await api.issueSearch(
      state: 'open',
      type: 'issues',
      assigned: true,
      q: 'bug',
      limit: 10,
    );
    expect(items.length, 1);
    expect(items.first.number, 1);
    expect(items.first.repoFullName, 'o/r');
    expect(items.first.isPull, isFalse);
    final q = adapter.requests.single.queryParameters;
    expect(q['type'], 'issues');
    expect(q['assigned'], true);
    expect(q['q'], 'bug');
    expect(q['state'], 'open');
  });

  test('旧版不接受 type 时去掉参数并客户端过滤 PR', () async {
    final adapter = FakeGiteaAdapter((o) {
      if (o.queryParameters.containsKey('type')) {
        return const FakeResponse({'message': 'unknown type'}, status: 400);
      }
      return FakeResponse([_issue(3), _issue(4, pull: true)]);
    });
    final api = _session(adapter).api;

    final pulls = await api.issueSearch(type: 'pulls', assigned: true);
    expect(pulls.length, 1);
    expect(pulls.first.number, 4);
    expect(adapter.requests.length, 2);
    expect(adapter.requests.last.queryParameters.containsKey('type'), isFalse);
    expect(adapter.requests.last.queryParameters['assigned'], true);
  });

  test('assigned 不被接受时抛错，不返回语义错误的全量列表', () async {
    final adapter = FakeGiteaAdapter(
      (_) => const FakeResponse({'message': 'bad assigned'}, status: 422),
    );
    final api = _session(adapter).api;

    await expectLater(
      api.issueSearch(assigned: true),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 422)),
    );
    expect(adapter.requests.length, 1);
  });
}
