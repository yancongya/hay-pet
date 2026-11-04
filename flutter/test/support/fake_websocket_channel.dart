import 'dart:async';

import 'package:web_socket_channel/web_socket_channel.dart';

class FakeWebSocketChannel implements WebSocketChannel {
  FakeWebSocketChannel({Future<void>? ready})
      : ready = ready ?? Future<void>.value();

  final _incoming = StreamController<dynamic>();
  final sent = <dynamic>[];

  @override
  final Future<void> ready;
  @override
  int? closeCode;
  @override
  String? closeReason;
  @override
  String? get protocol => null;
  @override
  Stream<dynamic> get stream => _incoming.stream;
  @override
  late final WebSocketSink sink = _FakeWebSocketSink(this);

  void receive(dynamic message) => _incoming.add(message);

  Future<void> closeFromServer(int code) {
    closeCode = code;
    return _incoming.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeWebSocketSink implements WebSocketSink {
  _FakeWebSocketSink(this.channel);

  final FakeWebSocketChannel channel;
  final _done = Completer<void>();

  @override
  void add(dynamic event) => channel.sent.add(event);
  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      throw UnsupportedError('No outgoing errors expected');
  @override
  Future<void> addStream(Stream<dynamic> stream) async {
    await for (final event in stream) {
      add(event);
    }
  }

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    if (_done.isCompleted) return;
    _done.complete();
    await channel.closeFromServer(closeCode ?? 1000);
  }

  @override
  Future<void> get done => _done.future;
}
