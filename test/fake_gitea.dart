import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// 假响应：body 可以是 JSON 可序列化对象，也可以是原始字符串（如 diff 文本）。
class FakeResponse {
  const FakeResponse(this.body, {this.status = 200, this.headers = const {}});
  final dynamic body;
  final int status;
  final Map<String, String> headers;
}

/// 按请求路径返回预设数据的 Dio 适配器，用于不依赖真实服务器的接口测试。
class FakeGiteaAdapter implements HttpClientAdapter {
  FakeGiteaAdapter(this.handler);

  final FakeResponse Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final r = handler(options);
    final body = r.body is String ? r.body as String : jsonEncode(r.body);
    final headers = <String, List<String>>{
      Headers.contentTypeHeader: [Headers.jsonContentType],
    };
    r.headers.forEach((k, v) => headers[k] = [v]);
    return ResponseBody.fromString(body, r.status, headers: headers);
  }

  @override
  void close({bool force = false}) {}
}

Dio fakeDio(
  FakeGiteaAdapter adapter, {
  String baseUrl = 'https://gitea.example.com/api/v1',
}) {
  final d = Dio(BaseOptions(baseUrl: baseUrl));
  d.httpClientAdapter = adapter;
  return d;
}
