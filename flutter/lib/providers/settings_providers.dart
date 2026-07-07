import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/event_record.dart';
import '../services/sync_change_builder.dart';
import '../services/sync_change_store.dart';
import '../utils/weight_units.dart';
import 'data_mode_provider.dart';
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

  static MediaSettings fromPrefs(SharedPreferences prefs) {
    return MediaSettings(
      maxAvatarSize: prefs.getInt('media.maxAvatarSize') ?? 5,
      maxCoverSize: prefs.getInt('media.maxCoverSize') ?? 5,
      maxRecordPhotoSize: prefs.getInt('media.maxRecordPhotoSize') ?? 5,
      maxAlbumSize: prefs.getInt('media.maxAlbumSize') ?? 10,
      maxVideoSize: prefs.getInt('media.maxVideoSize') ?? 50,
      allowVideo: prefs.getBool('media.allowVideo') ?? true,
    );
  }

  Future<void> save(SharedPreferences prefs) async {
    await prefs.setInt('media.maxAvatarSize', maxAvatarSize);
    await prefs.setInt('media.maxCoverSize', maxCoverSize);
    await prefs.setInt('media.maxRecordPhotoSize', maxRecordPhotoSize);
    await prefs.setInt('media.maxAlbumSize', maxAlbumSize);
    await prefs.setInt('media.maxVideoSize', maxVideoSize);
    await prefs.setBool('media.allowVideo', allowVideo);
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
  });

  final WeightUnit weightUnit;
  final String dateFormat;
  final HayPetThemeMode themeMode;
  final HayPetLanguage language;
  final MediaSettings media;
  final bool showSystemLogs;
  final bool loading;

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
  }) {
    return SettingsState(
      weightUnit: weightUnit ?? this.weightUnit,
      dateFormat: dateFormat ?? this.dateFormat,
      themeMode: themeMode ?? this.themeMode,
      language: language ?? this.language,
      media: media ?? this.media,
      showSystemLogs: showSystemLogs ?? this.showSystemLogs,
      loading: loading ?? this.loading,
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier(this._ref) : super(const SettingsState()) {
    load();
  }

  final Ref _ref;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final weightUnit = _weightUnitFromLabel(prefs.getString('weightUnit'));
    state = SettingsState(
      weightUnit: weightUnit,
      dateFormat: prefs.getString('dateFormat') ?? 'YYYY-MM-DD',
      themeMode: _themeModeFromValue(prefs.getString('theme')),
      language: _languageFromValue(prefs.getString('language')),
      media: MediaSettings.fromPrefs(prefs),
      showSystemLogs: prefs.getBool('showSystemLogs') ?? true,
      loading: false,
    );
    _ref.read(weightStateProvider.notifier).setUnit(weightUnit);
  }

  Future<void> setWeightUnit(WeightUnit unit) async {
    if (state.weightUnit == unit) return;
    final oldValue = state.weightUnit.label;
    state = state.copyWith(weightUnit: unit);
    _ref.read(weightStateProvider.notifier).setUnit(unit);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('weightUnit', unit.label);
    await _enqueueSettingsChange('weightUnit');
    await _logSettingChange('体重单位', oldValue, unit.label);
  }

  Future<void> setDateFormat(String format) async {
    if (state.dateFormat == format) return;
    final oldValue = state.dateFormat;
    state = state.copyWith(dateFormat: format);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('dateFormat', format);
    await _enqueueSettingsChange('dateFormat');
    await _logSettingChange('日期格式', oldValue, format);
  }

  Future<void> setThemeMode(HayPetThemeMode mode) async {
    if (state.themeMode == mode) return;
    final oldValue = _themeModeLabel(state.themeMode);
    state = state.copyWith(themeMode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('theme', mode.name);
    await _enqueueSettingsChange('theme');
    await _logSettingChange('外观模式', oldValue, _themeModeLabel(mode));
  }

  Future<void> setLanguage(HayPetLanguage language) async {
    if (state.language == language) return;
    final oldValue = _languageLabel(state.language);
    state = state.copyWith(language: language);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', _languageValue(language));
    await _enqueueSettingsChange('language');
    await _logSettingChange('语言', oldValue, _languageLabel(language));
  }

  Future<void> setShowSystemLogs(bool value) async {
    if (state.showSystemLogs == value) return;
    final oldValue = state.showSystemLogs ? '显示' : '隐藏';
    state = state.copyWith(showSystemLogs: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('showSystemLogs', value);
    await _enqueueSettingsChange('showSystemLogs');
    await _logSettingChange('系统日志', oldValue, value ? '显示' : '隐藏');
  }

  Future<void> updateMedia(MediaSettings media) async {
    final oldMedia = state.media;
    if (_sameMedia(oldMedia, media)) return;
    state = state.copyWith(media: media);
    final prefs = await SharedPreferences.getInstance();
    await media.save(prefs);
    await _enqueueSettingsChange('media');
    await _logSettingChange(
      '媒体设置',
      _mediaSummary(oldMedia),
      _mediaSummary(media),
    );
  }

  Future<void> _logSettingChange(
    String field,
    String oldValue,
    String newValue,
  ) async {
    try {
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

  Future<void> _enqueueSettingsChange(String key) async {
    if (!_ref.read(dataModeProvider).isReal) return;
    await const SyncChangeStore().enqueue(
      settingsSyncChange(
        key: key,
        data: {
          'weight_unit': state.weightUnit.label,
          'date_format': state.dateFormat,
          'theme': state.themeMode.name,
          'language': _languageValue(state.language),
          'show_system_logs': state.showSystemLogs,
          'media': {
            'max_avatar_size': state.media.maxAvatarSize,
            'max_cover_size': state.media.maxCoverSize,
            'max_record_photo_size': state.media.maxRecordPhotoSize,
            'max_album_size': state.media.maxAlbumSize,
            'max_video_size': state.media.maxVideoSize,
            'allow_video': state.media.allowVideo,
          },
        },
      ),
    );
  }
}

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
  return SettingsNotifier(ref);
});
