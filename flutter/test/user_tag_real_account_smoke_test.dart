import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/api/client.dart';
import 'package:haypet_mobile/models/user_tag.dart';
import 'package:haypet_mobile/repositories/api_user_tag_repository.dart';

void main() {
  final apiBase = Platform.environment['HAYPET_USER_TAG_API_BASE'];
  final token = Platform.environment['HAYPET_USER_TAG_TOKEN'];
  final webTagId = Platform.environment['HAYPET_USER_TAG_WEB_TAG_ID'];

  test('Flutter reads and writes Web-created tags with a real account',
      () async {
    final repository = ApiUserTagRepository(ApiClient(
      baseUrl: apiBase!,
      tokenProvider: () async => token!,
    ));
    final webTags = await repository.listTags(scope: UserTagScope.photo);
    final webTag = webTags.singleWhere((tag) => tag.id == webTagId!);
    expect(webTag.name, 'Web 创建');

    final updated = await repository.updateTag(
      webTag.id,
      UserTagDraft(
        scope: webTag.scope,
        name: 'Flutter 已修改',
        icon: webTag.icon,
        color: '#22C55E',
        sort: webTag.sort,
        enabled: true,
      ),
    );
    expect(updated.name, 'Flutter 已修改');
    expect(updated.version, greaterThan(webTag.version));

    final created = await repository.createTag(const UserTagDraft(
      scope: UserTagScope.event,
      name: 'Flutter 创建',
      icon: 'Tag',
      color: '#3B82F6',
      sort: 20,
    ));
    expect(created.userId, isNotEmpty);
    expect(created.scope, UserTagScope.event);
  }, skip: apiBase == null || token == null || webTagId == null);
}
