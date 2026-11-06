import '../models/sync_change.dart';

/// Only business media slots, never notes, names or lesson metadata.
Set<String> pendingMediaReferences(PendingSyncChange change) => {
      for (final source in _mediaReferences(change))
        // Match isManagedLocalMedia, including malformed managed references.
        if (source.trimLeft().toLowerCase().startsWith('local-media:')) source,
    };

bool hasDeviceOnlyMediaReferences(PendingSyncChange change) =>
    _mediaReferences(change)
        .any((source) => _devicePrefix.hasMatch(source.trimLeft()));

final _devicePrefix =
    RegExp(r'^(?:local-media|local|file):', caseSensitive: false);

Iterable<String> _mediaReferences(PendingSyncChange change) sync* {
  if (change.action == 'delete' || change.data == null) return;
  final data = change.data!;
  final fields = switch (change.entityType) {
    'weight' || 'expense' || 'event' => const ['images'],
    'photo' => const ['url'],
    'pet' => const ['avatar_url', 'cover_url'],
    _ => const <String>[],
  };
  for (final field in fields) {
    final value = data[field];
    if (value is String) {
      yield value;
    } else if (field == 'images' && value is List) {
      yield* value.whereType<String>();
    }
  }
}
