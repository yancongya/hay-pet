import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/utils/user_facing_error.dart';

void main() {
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
