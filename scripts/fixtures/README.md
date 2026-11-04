# Regression Fixtures

`playback.webm` is a twelve-second, 160x90 VP8 test-pattern video generated locally
with FFmpeg. It contains no user data or external media. The canonical browser
journey uploads its actual bytes through the Flutter picker and verifies playback
on Flutter Web and Vue. Tests do not require FFmpeg at runtime.

Regenerate from the repository root:

```bash
ffmpeg -f lavfi -i testsrc2=size=160x90:rate=12 -t 12 -c:v libvpx -b:v 50k -an scripts/fixtures/playback.webm
```

This fixture does not prove native platform codecs, camera permissions or
physical-device playback. Runtime evidence belongs in `output/playwright/`.
