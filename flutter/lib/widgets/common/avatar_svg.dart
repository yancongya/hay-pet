import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:vector_graphics/vector_graphics.dart' as vg;
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart'
    as compiler;

// Compile untrusted SVGs before handing them to the renderer. flutter_svg 2.3's
// cache can leak rejected loader futures even when errorBuilder is supplied.
class AvatarSvg extends StatefulWidget {
  const AvatarSvg(
      {super.key,
      required this.url,
      required this.fallback,
      this.bytes,
      this.fit = BoxFit.cover});

  final String url;
  final Widget fallback;
  final Uint8List? bytes;
  final BoxFit fit;

  @override
  State<AvatarSvg> createState() => _AvatarSvgState();
}

class _AvatarSvgState extends State<AvatarSvg> {
  http.Client? _client;
  late Future<_CompiledSvg> _loaded;

  @override
  void initState() {
    super.initState();
    _loaded = _load(widget.url);
  }

  @override
  void didUpdateWidget(AvatarSvg oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url ||
        !identical(oldWidget.bytes, widget.bytes)) {
      _client?.close();
      _loaded = _load(widget.url);
    }
  }

  Future<_CompiledSvg> _load(String url) async {
    String source;
    if (widget.bytes != null) {
      source = utf8.decode(widget.bytes!);
    } else if (url.startsWith('data:')) {
      source = utf8.decode(UriData.parse(url).contentAsBytes());
    } else {
      final client = _client = http.Client();
      try {
        final request = http.Request('GET', Uri.parse(url))
          ..followRedirects = false;
        final response =
            await http.Response.fromStream(await client.send(request))
                .timeout(const Duration(seconds: 30));
        if (response.statusCode != 200) {
          throw http.ClientException('Avatar SVG could not be loaded');
        }
        source = utf8.decode(response.bodyBytes);
      } finally {
        client.close();
      }
    }
    return _CompiledSvg(await compute(_compileSvg, source));
  }

  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_CompiledSvg>(
        future: _loaded,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done ||
              snapshot.hasError ||
              snapshot.data == null) {
            return widget.fallback;
          }
          return SvgPicture(snapshot.data!,
              fit: widget.fit, errorBuilder: (_, __, ___) => widget.fallback);
        },
      );
}

Uint8List _compileSvg(String source) => compiler.encodeSvg(
      xml: source,
      debugName: 'Avatar SVG',
      enableClippingOptimizer: false,
      enableMaskingOptimizer: false,
      enableOverdrawOptimizer: false,
    );

class _CompiledSvg extends vg.BytesLoader {
  const _CompiledSvg(this.bytes);
  final Uint8List bytes;

  @override
  Future<ByteData> loadBytes(BuildContext? context) =>
      SynchronousFuture(bytes.buffer.asByteData());

  @override
  String toString() => 'CompiledAvatarSvg';
}
