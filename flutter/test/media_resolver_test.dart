import 'package:flutter_test/flutter_test.dart';
import 'package:haypet_mobile/utils/media_resolver.dart';

void main() {
  test('maps shared defaults URLs to bundled Flutter assets', () {
    expect(
      resolveDefaultAsset('/defaults/bird-avatar-green.svg'),
      'assets/images/bird-avatar-green.svg',
    );
    expect(resolveDefaultAsset('/report-doodles/sprout.svg'), isNull);
  });

  test('detects network-loadable media values', () {
    expect(shouldLoadAsNetworkImage('https://example.com/a.jpg'), isTrue);
    expect(shouldLoadAsNetworkImage('mock://avatar'), isFalse);
    expect(shouldLoadAsNetworkImage('/defaults/cat-avatar.jpg'), isFalse);
  });

  test('resolves backend upload paths against the configured API origin', () {
    expect(
      resolveMediaUrl('/uploads/account/pet/photo.jpg'),
      'http://localhost:8080/uploads/account/pet/photo.jpg',
    );
  });

  test(
      'preserves upload query and fragment without encoding them into the path',
      () {
    expect(resolveMediaUrl('/uploads/pet/clip.mp4?download=1#t=2'),
        'http://localhost:8080/uploads/pet/clip.mp4?download=1#t=2');
  });
}
