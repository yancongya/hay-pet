import 'dart:convert';

import '../api/client.dart';
import '../services/media_access_service.dart';

String userFacingError(
  Object error, {
  String fallback = '操作失败，请稍后重试',
}) {
  if (error is MediaAccessException) {
    return error.message;
  }
  if (error is ApiException) {
    final detail = _apiDetail(error.message);
    final known = _knownMessage(detail);
    if (known != null) return known;
    if (_containsChinese(detail)) return detail;
    return switch (error.statusCode) {
      400 => '提交的数据不符合要求，请检查后重试',
      401 => '登录状态已失效，请重新登录',
      403 => '当前账号没有执行此操作的权限',
      404 => '请求的内容不存在或已被删除',
      409 => '数据已在其他设备更新，请刷新后重试',
      413 => '上传文件超过允许大小',
      422 => '提交的数据不完整或格式错误',
      429 => '操作过于频繁，请稍后重试',
      >= 500 => '服务器暂时不可用，请稍后重试',
      _ => fallback,
    };
  }

  final raw = switch (error) {
    StateError() => error.message.toString(),
    FormatException() => error.message,
    _ => error.toString().replaceFirst('Exception: ', ''),
  }
      .trim();
  final known = _knownMessage(raw);
  if (known != null) return known;
  return _containsChinese(raw) ? raw : fallback;
}

String _apiDetail(String body) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) {
      final detail = decoded['detail'];
      if (detail is String) return detail;
      if (detail is List) return '提交的数据不完整或格式错误';
    }
  } catch (_) {
    // Plain text responses are handled below.
  }
  return body;
}

String? _knownMessage(String value) {
  final normalized = value.toLowerCase();
  if (normalized.contains('full-server backup') &&
      normalized.contains('administrator')) {
    return '完整服务器备份与恢复仅限管理员使用';
  }
  if (normalized.contains('incorrect username or password') ||
      normalized.contains('invalid credentials')) {
    return '账号或密码错误';
  }
  if (normalized.contains('email already registered') ||
      normalized.contains('username already registered')) {
    return '该账号已注册，请直接登录';
  }
  if (normalized.contains('failed host lookup') ||
      normalized.contains('connection refused') ||
      normalized.contains('network is unreachable') ||
      normalized.contains('clientexception') ||
      normalized.contains('socketexception')) {
    return '无法连接服务器，请检查网络和服务地址';
  }
  if (normalized.contains('websocket') ||
      normalized.contains('channel exception')) {
    return '实时同步连接失败，稍后将自动重试';
  }
  return null;
}

bool _containsChinese(String value) =>
    RegExp(r'[\u4e00-\u9fff]').hasMatch(value);
