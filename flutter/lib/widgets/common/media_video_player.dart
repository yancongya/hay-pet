import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../l10n/app_localizations.dart';
import '../../utils/media_resolver.dart';

class MediaVideoPlayer extends StatefulWidget {
  const MediaVideoPlayer({
    super.key,
    required this.url,
    this.active = true,
  });

  final String url;
  final bool active;

  @override
  State<MediaVideoPlayer> createState() => _MediaVideoPlayerState();
}

class _MediaVideoPlayerState extends State<MediaVideoPlayer>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  Timer? _initializationTimeout;
  bool _failed = false;
  bool _busy = false;
  bool _foreground = true;
  bool _routeCurrent = true;
  int _playRequest = 0;
  double? _seekPosition;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground = WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (widget.active) unawaited(_load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeCurrent = ModalRoute.isCurrentOf(context) ?? true;
    if (!_routeCurrent) _pause();
  }

  @override
  void didUpdateWidget(MediaVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.active != widget.active) {
      _release();
      if (widget.active) unawaited(_load());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_foreground) _pause();
  }

  void _pause() {
    _playRequest++;
    final controller = _controller;
    if (controller != null) unawaited(_run(controller.pause));
  }

  void _release() {
    _playRequest++;
    _initializationTimeout?.cancel();
    _initializationTimeout = null;
    final controller = _controller;
    _controller = null;
    _failed = false;
    _busy = false;
    _seekPosition = null;
    if (controller != null) {
      controller.removeListener(_changed);
      unawaited(controller.dispose());
    }
  }

  Future<void> _load() async {
    _release();
    VideoPlayerController? controller;
    try {
      final source = resolveMediaUrl(widget.url) ?? widget.url;
      final uri = Uri.parse(source);
      if (source.startsWith('assets/')) {
        controller = VideoPlayerController.asset(source);
      } else if (!kIsWeb &&
          (uri.scheme == 'file' ||
              !uri.hasScheme ||
              RegExp(r'^[a-zA-Z]:[\\/]').hasMatch(source))) {
        controller = VideoPlayerController.file(
          uri.scheme == 'file' ? File.fromUri(uri) : File(source),
        );
      } else {
        controller = VideoPlayerController.networkUrl(uri);
      }
      _controller = controller;
      controller.addListener(_changed);
      _initializationTimeout = Timer(const Duration(seconds: 30), () {
        if (mounted && identical(_controller, controller)) {
          _release();
          setState(() => _failed = true);
        }
      });
      await controller.initialize();
    } catch (_) {
      if (mounted && identical(_controller, controller)) {
        setState(() => _failed = true);
      }
    }
    if (mounted && identical(_controller, controller)) {
      _initializationTimeout?.cancel();
      _initializationTimeout = null;
      setState(() {});
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _run(Future<void> Function() action) async {
    final controller = _controller;
    try {
      await action();
    } catch (_) {
      if (mounted && identical(_controller, controller)) {
        setState(() => _failed = true);
      }
    }
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;
    if (_busy ||
        controller == null ||
        !widget.active ||
        !_foreground ||
        !_routeCurrent) {
      return;
    }
    final request = ++_playRequest;
    setState(() => _busy = true);
    await _run(() async {
      if (controller.value.isPlaying) {
        await controller.pause();
      } else {
        if (controller.value.isCompleted) {
          await controller.seekTo(Duration.zero);
        }
        if (mounted &&
            widget.active &&
            _foreground &&
            _routeCurrent &&
            request == _playRequest &&
            identical(_controller, controller)) {
          await controller.play();
        }
      }
    });
    if (mounted && identical(_controller, controller)) {
      setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final controller = _controller;
    final value = controller?.value;
    if (!widget.active) return const SizedBox.expand();
    if (_failed || value?.hasError == true) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off_outlined, color: Colors.white70),
              const SizedBox(height: 12),
              Text(l10n.videoLoadError,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white)),
              TextButton.icon(
                key: const ValueKey('video-retry'),
                onPressed: () => setState(() => unawaited(_load())),
                icon: const Icon(Icons.refresh),
                label: Text(l10n.retry),
                style: TextButton.styleFrom(foregroundColor: Colors.white),
              ),
            ],
          ),
        ),
      );
    }
    if (controller == null || value == null || !value.isInitialized) {
      return Center(
        child: CircularProgressIndicator(
          color: Colors.white,
          semanticsLabel: l10n.loading,
        ),
      );
    }
    final durationMs = value.duration.inMilliseconds.toDouble();
    final position = (_seekPosition ?? value.position.inMilliseconds.toDouble())
        .clamp(0.0, durationMs);
    final playLabel = value.isPlaying
        ? l10n.videoPause
        : value.isCompleted
            ? l10n.videoReplay
            : l10n.videoPlay;
    return Column(
      key: const ValueKey('media-video-player'),
      children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: value.aspectRatio,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VideoPlayer(controller),
                  if (value.isBuffering)
                    const Center(
                        child: CircularProgressIndicator(color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
        Slider(
          key: const ValueKey('video-seek'),
          value: position,
          max: durationMs > 0 ? durationMs : 1,
          semanticFormatterCallback: (value) =>
              '${l10n.videoSeek} ${_time(Duration(milliseconds: value.round()))}',
          onChangeStart: durationMs > 0
              ? (position) => setState(() => _seekPosition = position)
              : null,
          onChanged: durationMs > 0
              ? (position) => setState(() => _seekPosition = position)
              : null,
          onChangeEnd: (position) async {
            await _run(() =>
                controller.seekTo(Duration(milliseconds: position.round())));
            if (mounted && identical(_controller, controller)) {
              setState(() => _seekPosition = null);
            }
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('video-play'),
                tooltip: playLabel,
                onPressed: _busy ? null : _togglePlayback,
                icon: Icon(
                  value.isPlaying
                      ? Icons.pause
                      : value.isCompleted
                          ? Icons.replay
                          : Icons.play_arrow,
                  color: Colors.white,
                ),
              ),
              Expanded(
                child: Text(
                  '${_time(Duration(milliseconds: position.round()))} / ${_time(value.duration)}',
                  key: const ValueKey('video-time'),
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              IconButton(
                key: const ValueKey('video-mute'),
                tooltip: value.volume == 0 ? l10n.videoUnmute : l10n.videoMute,
                onPressed: () =>
                    _run(() => controller.setVolume(value.volume == 0 ? 1 : 0)),
                icon: Icon(
                    value.volume == 0 ? Icons.volume_off : Icons.volume_up,
                    color: Colors.white),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _time(Duration duration) {
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    return duration.inHours > 0
        ? '${duration.inHours}:$minutes:$seconds'
        : '${duration.inMinutes}:$seconds';
  }
}
