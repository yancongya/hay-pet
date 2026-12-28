import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/event_record.dart';
import '../services/account_settings_store.dart';
import '../services/account_storage_scope.dart';
import '../services/sync_change_store.dart';
import '../services/settings_sync_client.dart';
import '../utils/weight_units.dart';
import 'account_storage_providers.dart';
import 'session_providers.dart';
import 'event_providers.dart';
import 'weight_providers.dart';

enum HayPetThemeMode { light, dark, system }

enum HayPetLanguage { zhCN, en }

class MediaSettings {
  const MediaSettings({
    this.maxAvatarSize = 5,
    this.maxCoverSize = 5,
    this.maxRecordPhotoSize = 5,
    this.maxAlbumSize = 10,
    this.maxVideoSize = 50,
    this.allowVideo = true,
  });

  final int maxAvatarSize;
  final int maxCoverSize;
  final int maxRecordPhotoSize;
  final int maxAlbumSize;
  final int maxVideoSize;
  final bool allowVideo;

  MediaSettings copyWith({
    int? maxAvatarSize,
    int? maxCoverSize,
    int? maxRecordPhotoSize,
    int? maxAlbumSize,
    int? maxVideoSize,
    bool? allowVideo,
  }) {
    return MediaSettings(
      maxAvatarSize: maxAvatarSize ?? this.maxAvatarSize,
      maxCoverSize: maxCoverSize ?? this.maxCoverSize,
      maxRecordPhotoSize: maxRecordPhotoSize ?? this.maxRecordPhotoSize,
      maxAlbumSize: maxAlbumSize ?? this.maxAlbumSize,
      maxVideoSize: maxVideoSize ?? this.maxVideoSize,
      allowVideo: allowVideo ?? this.allowVideo,
    );
  }

  static MediaSettings fromPrefs(SharedPreferences prefs,
      {AccountStorageScope? scope}) {
    if (scope == null || !scope.isUsable) return const MediaSettings();
    final settings = AccountSettingsStore.decodeStored(
        prefs.getString(AccountSettingsStore(scope).preferenceKey));
    return MediaSettings.fromMap(
        settings['media'] as Map<String, dynamic>? ?? const {});
  }

  factory MediaSettings.fromMap(Map<String, dynamic> media) {
    return MediaSettings(
      maxAvatarSize: media['max_avatar_size'] as int? ?? 5,
      maxCoverSize: media['max_cover_size'] as int? ?? 5,
      maxRecordPhotoSize: media['max_record_photo_size'] as int? ?? 5,
      maxAlbumSize: media['max_album_size'] as int? ?? 10,
      maxVideoSize: media['max_video_size'] as int? ?? 50,
      allowVideo: media['allow_video'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'max_avatar_size': maxAvatarSize,
        'max_cover_size': maxCoverSize,
        'max_record_photo_size': maxRecordPhotoSize,
        'max_album_size': maxAlbumSize,
        'max_video_size': maxVideoSize,
        'allow_video': allowVideo,
      };

  Future<void> save(SharedPreferences prefs,
      {AccountStorageScope? scope, bool Function()? isCurrentSession}) async {
    if (scope == null) {
      throw StateError('Media settings require an account scope');
    }
    await AccountSettingsStore(scope)
        .update({'media': toMap()}, isCurrentSession: isCurrentSession);
  }
}

class SettingsState {
  const SettingsState({
    this.weightUnit = WeightUnit.gram,
    this.dateFormat = 'YYYY-MM-DD',
    this.themeMode = HayPetThemeMode.system,
    this.language = HayPetLanguage.zhCN,
    this.media = const MediaSettings(),
    this.showSystemLogs = true,
    this.loading = true,
    this.error,
  });

  final WeightUnit weightUnit;
  final String dateFormat;
  final HayPetThemeMode themeMode;
  final HayPetLanguage language;
  final MediaSettings media;
  final bool showSystemLogs;
  final bool loading;
  final String? error;

  ThemeMode get materialThemeMode {
    return switch (themeMode) {
      HayPetThemeMode.light => ThemeMode.light,
      HayPetThemeMode.dark => ThemeMode.dark,
      HayPetThemeMode.system => ThemeMode.system,
    };
  }

  Locale get locale {
    return switch (language) {
      HayPetLanguage.en => const Locale('en'),
      HayPetLanguage.zhCN => const Locale('zh'),
    };
  }

  SettingsState copyWith({
    WeightUnit? weightUnit,
    String? dateFormat,
    HayPetThemeMode? themeMode,
    HayPetLanguage? language,
    MediaSettings? media,
    bool? showSystemLogs,
    bool? loading,
    String? error,
  }) {
    return SettingsState(
      weightUnit: weightUnit ?? this.weightUnit,
      dateFormat: dateFormat ?? this.dateFormat,
      themeMode: themeMode ?? this.themeMode,
      language: language ?? this.language,
      media: media ?? this.media,
      showSystemLogs: showSystemLogs ?? this.showSystemLogs,
      loading: loading ?? this.loading,
      error: error,
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier(this._ref)
      : _session = _ref.read(sessionProvider),
        _scope = _ref.read(accountStorageScopeProvider),
        _store = _ref.read(accountSettingsStoreProvider),
        _changeStore = _ref.read(syncChangeStoreProvider),
        super(const SettingsState()) {
    _ref.onDispose(() => _active = false);
    load(fetchRemote: true);
  }

  final Ref _ref;
  final SessionState _session;
  final AccountStorageScope _scope;
  final AccountSettingsStore _store;
  final SyncChangeStore _changeStore;
  bool _active = true;
  int _revision = 0;
  bool get _isCurrent =>
      _active &&
      mounted &&
      identical(_ref.read(sessionProvider), _session) &&
      _ref.read(accountStorageScopeProvider).namespace == _scope.namespace;

  Future<void> load({bool fetchRemote = false}) async {
    if (!_isCurrent) return;
    final revision = ++_revision;
    try {
      final settings = await _store.read(isCurrentSession: () => _isCurrent);
      if (!_isCurrent || revision != _revision) return;
      state = _settingsFromMap(settings);
      _publishWeightUnit();
      if (fetchRemote && _session.isReal && _scope.isAccount) {
        await refreshRemote();
      }
    } catch (_) {
      // Invalid/unavailable scoped storage must not crash app initialization.
      // Keep the persisted document intact so a subsequent write can reject it.
      if (_isCurrent && revision == _revision) {
        state = state.copyWith(loading: false, error: '设置读取失败，请重试');
      }
    }
  }

  Future<void> refreshRemote({bool Function()? isCurrentRun}) async {
    bool current() => _isCurrent && (isCurrentRun?.call() ?? true);
    if (!current() || !_session.isReal || !_scope.isAccount) return;
    final client = _ref.read(accountApiClientProvider);
    try {
      await SettingsSyncClient(
              client: client,
              store: _store,
              queue: _changeStore,
              isCurrentSession: current)
          .refresh();
      if (!current()) return;
      await load();
      if (current() && state.error != null) throw StateError(state.error!);
    } catch (_) {
      if (current()) state = state.copyWith(error: '云端设置同步失败，请重试');
      rethrow;
    }
  }

  Future<void> setWeightUnit(WeightUnit unit) async {
    _checkWritable();
    if (state.weightUnit == unit) return;
    final oldValue = state.weightUnit.label;
    await _save('weight_unit', {'weight_unit': unit.label},
        state.copyWith(weightUnit: unit), '体重单位', oldValue, unit.label);
  }

  Future<void> setDateFormat(String format) async {
    _checkWritable();
    if (state.dateFormat == format) return;
    final oldValue = state.dateFormat;
    await _save('date_format', {'date_format': format},
        state.copyWith(dateFormat: format), '日期格式', oldValue, format);
  }

  Future<void> setThemeMode(HayPetThemeMode mode) async {
    if (_session.isDemo && _isCurrent) {
      state = state.copyWith(themeMode: mode, loading: false);
      return;
    }
    _checkWritable();
    if (state.themeMode == mode) return;
    final oldValue = _themeModeLabel(state.themeMode);
    await _save('theme', {'theme': mode.name}, state.copyWith(themeMode: mode),
        '外观模式', oldValue, _themeModeLabel(mode));
  }

  Future<void> setLanguage(HayPetLanguage language) async {
    _checkWritable();
    if (state.language == language) return;
    final oldValue = _languageLabel(state.language);
    await _save(
        'language',
        {'language': _languageValue(language)},
        state.copyWith(language: language),
        '语言',
        oldValue,
        _languageLabel(language));
  }

  Future<void> setShowSystemLogs(bool value) async {
    _checkWritable();
    if (state.showSystemLogs == value) return;
    final oldValue = state.showSystemLogs ? '显示' : '隐藏';
    await _save(
        'show_system_logs',
        {'show_system_logs': value},
        state.copyWith(showSystemLogs: value),
        '系统日志',
        oldValue,
        value ? '显示' : '隐藏');
  }

  Future<void> updateMedia(MediaSettings media) async {
    _checkWritable();
    final oldMedia = state.media;
    if (_sameMedia(oldMedia, media)) return;
    final before = oldMedia.toMap();
    final changed = <String, dynamic>{
      for (final entry in media.toMap().entries)
        if (entry.value != before[entry.key]) entry.key: entry.value
    };
    await _save('media', {'media': changed}, state.copyWith(media: media),
        '媒体设置', _mediaSummary(oldMedia), _mediaSummary(media));
  }

  void _checkWritable() {
    if (!_isCurrent) throw StateError('登录账号已变更，请重试');
    _scope.requireUsable();
  }

  void _publishWeightUnit() {
    if (_isCurrent && _scope.isUsable) {
      _ref.read(weightStateProvider.notifier).setUnit(state.weightUnit);
    }
  }

  Future<void> _save(String key, Map<String, dynamic> patch, SettingsState next,
      String field, String oldValue, String newValue) async {
    _checkWritable();
    AccountSettingsStore.normalizePatch(patch);
    final revision = ++_revision;
    final previous = state;
    state = next.copyWith(loading: false);
    _publishWeightUnit();
    try {
      final settings = await _store.saveFields(
        patch,
        changeStore: _changeStore,
        enqueue: _session.isReal,
        isCurrentSession: () => _isCurrent,
      );
      _checkWritable();
      if (revision == _revision) {
        state = _settingsFromMap(settings);
        _publishWeightUnit();
      }
    } catch (_) {
      if (_isCurrent && revision == _revision) {
        try {
          final persisted =
              await _store.read(isCurrentSession: () => _isCurrent);
          if (_isCurrent && revision == _revision) {
            state = _settingsFromMap(persisted);
            _publishWeightUnit();
          }
        } catch (_) {
          // Keep the save failure observable even if reloading also fails.
          if (_isCurrent && revision == _revision) {
            state = previous.copyWith(loading: false);
            _publishWeightUnit();
          }
        }
      }
      rethrow;
    }
    if (_isCurrent) await _logSettingChange(field, oldValue, newValue);
  }

  Future<void> _logSettingChange(
    String field,
    String oldValue,
    String newValue,
  ) async {
    try {
      if (!_isCurrent) return;
      await _ref.read(eventStateProvider.notifier).addRecord(
            EventDraft(
              recordType: 'settings_change',
              description: '更新$field',
              date: DateTime.now().toIso8601String(),
              notes: '$field: $oldValue → $newValue',
              eventCategory: 'system',
            ),
          );
    } catch (_) {
      // 设置保存不依赖审计日志成功。
    }
  }
}

SettingsState _settingsFromMap(Map<String, dynamic> values) => SettingsState(
      weightUnit: _weightUnitFromLabel(values['weight_unit'] as String?),
      dateFormat: values['date_format'] as String? ?? 'YYYY-MM-DD',
      themeMode: _themeModeFromValue(values['theme'] as String?),
      language: _languageFromValue(values['language'] as String?),
      media: MediaSettings.fromMap(
          values['media'] as Map<String, dynamic>? ?? const {}),
      showSystemLogs: values['show_system_logs'] as bool? ?? true,
      loading: false,
    );

WeightUnit _weightUnitFromLabel(String? label) {
  return switch (label) {
    'kg' => WeightUnit.kilogram,
    'lb' => WeightUnit.pound,
    _ => WeightUnit.gram,
  };
}

HayPetThemeMode _themeModeFromValue(String? value) {
  return switch (value) {
    'light' => HayPetThemeMode.light,
    'dark' => HayPetThemeMode.dark,
    _ => HayPetThemeMode.system,
  };
}

HayPetLanguage _languageFromValue(String? value) {
  return switch (value) {
    'en' => HayPetLanguage.en,
    _ => HayPetLanguage.zhCN,
  };
}

String _languageValue(HayPetLanguage language) {
  return switch (language) {
    HayPetLanguage.en => 'en',
    HayPetLanguage.zhCN => 'zh-CN',
  };
}

String _themeModeLabel(HayPetThemeMode mode) {
  return switch (mode) {
    HayPetThemeMode.light => '亮色模式',
    HayPetThemeMode.dark => '暗色模式',
    HayPetThemeMode.system => '跟随系统',
  };
}

String _languageLabel(HayPetLanguage language) {
  return switch (language) {
    HayPetLanguage.en => 'English',
    HayPetLanguage.zhCN => '简体中文',
  };
}

bool _sameMedia(MediaSettings a, MediaSettings b) {
  return a.maxAvatarSize == b.maxAvatarSize &&
      a.maxCoverSize == b.maxCoverSize &&
      a.maxRecordPhotoSize == b.maxRecordPhotoSize &&
      a.maxAlbumSize == b.maxAlbumSize &&
      a.maxVideoSize == b.maxVideoSize &&
      a.allowVideo == b.allowVideo;
}

String _mediaSummary(MediaSettings media) {
  final video = media.allowVideo ? '允许视频' : '禁用视频';
  return '头像${media.maxAvatarSize}MB / 封面${media.maxCoverSize}MB / 记录${media.maxRecordPhotoSize}MB / 相册${media.maxAlbumSize}MB / 视频${media.maxVideoSize}MB / $video';
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  ref.watch(sessionProvider);
  ref.watch(accountStorageScopeProvider.select((scope) => scope.namespace));
  ref.watch(accountSettingsStoreProvider);
  return SettingsNotifier(ref);
});
