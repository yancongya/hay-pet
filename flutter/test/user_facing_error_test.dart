import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/services/media_access_service.dart';
import 'package:haypet_mobile/utils/user_facing_error.dart';

void main() {
  test('all media failure kinds have safe Chinese messages without fallback',
      () {
    for (final kind in MediaAccessFailure.values) {
      final error = MediaAccessException(kind);
      final message = userFacingError(error, fallback: '错误兜底');
      expect(message, error.message);
      expect(message, matches(RegExp(r'[\u4e00-\u9fff]')));
      expect(message, isNot('错误兜底'));
      expect(error.toString(), message);
      expect(message, isNot(contains(kind.name)));
    }
  });

  test('media failures retain read-specific messages and typed status', () {
    final error =
        MediaAccessException(MediaAccessFailure.tooLarge, statusCode: 413);
    expect(error.statusCode, 413);
    expect(error.kind, MediaAccessFailure.tooLarge);
    expect(userFacingError(error), '媒体文件超过允许的读取大小');
    expect(
        userFacingError(
            MediaAccessException(MediaAccessFailure.notFound, statusCode: 404)),
        '媒体不存在或已被删除');
  });

  test('translates administrator-only backend errors', () {
    final message = userFacingError(
      ApiException(
        statusCode: 403,
        message:
            '{"detail":"Full-server backup and restore requires an administrator"}',
      ),
    );

    expect(message, '完整服务器备份与恢复仅限管理员使用');
  });

  test('maps expired login to a Chinese message', () {
    final message = userFacingError(
      ApiException(
        statusCode: 401,
        message: '{"detail":"Not authenticated"}',
      ),
    );

    expect(message, '登录状态已失效，请重新登录');
  });

  test('does not expose unknown technical English', () {
    final message = userFacingError(
      Exception('Unexpected transport implementation detail'),
      fallback: '同步失败，请稍后重试',
    );

    expect(message, '同步失败，请稍后重试');
    expect(message, isNot(contains('Unexpected')));
  });

  test('preserves localized errors without Dart technical prefixes', () {
    expect(userFacingError(StateError('登录账号已变更，请重试')), '登录账号已变更，请重试');
    expect(userFacingError(const FormatException('记录格式不正确')), '记录格式不正确');
    expect(userFacingError(Exception('保存失败，请稍后重试')), '保存失败，请稍后重试');
  });
}
