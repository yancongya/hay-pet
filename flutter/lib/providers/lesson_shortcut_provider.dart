import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/pet.dart';
import '../services/lesson_schedule_store.dart';
import 'account_storage_providers.dart';
import 'session_providers.dart';

typedef LessonShortcutKey = ({String id, String type});

LessonShortcutKey lessonShortcutKey(Pet pet) => (id: pet.id, type: pet.type);

/// Session-owned demo overrides. A new auth revision (including leaving or
/// re-entering demo) discards the map; never touch persistent preferences.
final _demoLessonShortcutsProvider = StateProvider<Map<String, bool>>((ref) {
  ref.watch(sessionProvider.select(
      (session) => (session.mode, session.authRevision, session.backendUrl)));
  return const {};
});

final lessonShortcutProvider = FutureProvider.autoDispose
    .family<bool, LessonShortcutKey>((ref, pet) async {
  final session = ref.watch(sessionProvider);
  if (!session.loading && session.isDemo) {
    return ref.watch(_demoLessonShortcutsProvider)[pet.id] ??
        pet.type == 'parrot';
  }
  final scope = ref.watch(accountStorageScopeProvider);
  if (session.loading || !scope.isUsable) return pet.type == 'parrot';
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool(scope.preferenceKey('lesson_shortcut.${pet.id}')) ??
      pet.type == 'parrot';
});

Future<void> setLessonShortcut(WidgetRef ref, Pet pet, bool visible) async {
  final session = ref.read(sessionProvider);
  if (session.loading) return;
  if (session.isDemo) {
    final overrides = ref.read(_demoLessonShortcutsProvider.notifier);
    overrides.state = {...overrides.state, pet.id: visible};
    return;
  }
  final scope = ref.read(accountStorageScopeProvider);
  if (!scope.isUsable) return;
  bool isCurrent() =>
      ref.context.mounted &&
      identical(ref.read(sessionProvider), session) &&
      ref.read(accountStorageScopeProvider).namespace == scope.namespace;
  final prefs = await SharedPreferences.getInstance();
  if (!isCurrent()) return;
  final saved = await prefs.setBool(
      scope.preferenceKey('lesson_shortcut.${pet.id}'), visible);
  if (!saved) throw StateError('Could not save lesson shortcut');
  if (isCurrent()) {
    ref.invalidate(lessonShortcutProvider(lessonShortcutKey(pet)));
  }
}

final lessonShortcutScheduleProvider =
    FutureProvider.autoDispose.family<DateTime?, String>((ref, petId) async {
  final session = ref.watch(sessionProvider);
  final scope = ref.watch(accountStorageScopeProvider);
  if (!session.isReal || !scope.isAccount) return null;
  final schedule = await const LessonScheduleStore().load();
  if (schedule?.account?.matches(
          backendUrl: scope.backendUrl,
          userId: session.accountUserId,
          petId: petId,
          token: session.token) !=
      true) {
    return null;
  }
  return schedule!.at;
});
