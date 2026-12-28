import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('zh')
  ];

  /// No description provided for @lessonToolTitle.
  ///
  /// In zh, this message translates to:
  /// **'语音训练 / 网课'**
  String get lessonToolTitle;

  /// No description provided for @lessonToolDescription.
  ///
  /// In zh, this message translates to:
  /// **'音频课程、定时播放与训练记录'**
  String get lessonToolDescription;

  /// No description provided for @lessonNextPlayback.
  ///
  /// In zh, this message translates to:
  /// **'下次播放'**
  String get lessonNextPlayback;

  /// No description provided for @lessonShowOnHome.
  ///
  /// In zh, this message translates to:
  /// **'首页网课快捷入口'**
  String get lessonShowOnHome;

  /// No description provided for @lessonShowOnHomeHint.
  ///
  /// In zh, this message translates to:
  /// **'仅显示或隐藏入口，不影响训练记录和定时播放。'**
  String get lessonShowOnHomeHint;

  /// No description provided for @lessonShortcutSaveFailed.
  ///
  /// In zh, this message translates to:
  /// **'入口保存失败'**
  String get lessonShortcutSaveFailed;

  /// No description provided for @appTitle.
  ///
  /// In zh, this message translates to:
  /// **'HeyPet'**
  String get appTitle;

  /// No description provided for @tabHome.
  ///
  /// In zh, this message translates to:
  /// **'首页'**
  String get tabHome;

  /// No description provided for @tabProfile.
  ///
  /// In zh, this message translates to:
  /// **'档案'**
  String get tabProfile;

  /// No description provided for @tabInsights.
  ///
  /// In zh, this message translates to:
  /// **'洞察'**
  String get tabInsights;

  /// No description provided for @tabOnlineLessons.
  ///
  /// In zh, this message translates to:
  /// **'网课'**
  String get tabOnlineLessons;

  /// No description provided for @tabPhotos.
  ///
  /// In zh, this message translates to:
  /// **'相册'**
  String get tabPhotos;

  /// No description provided for @tabDetails.
  ///
  /// In zh, this message translates to:
  /// **'明细'**
  String get tabDetails;

  /// No description provided for @settings.
  ///
  /// In zh, this message translates to:
  /// **'设置'**
  String get settings;

  /// No description provided for @save.
  ///
  /// In zh, this message translates to:
  /// **'保存'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In zh, this message translates to:
  /// **'取消'**
  String get cancel;

  /// No description provided for @add.
  ///
  /// In zh, this message translates to:
  /// **'添加'**
  String get add;

  /// No description provided for @edit.
  ///
  /// In zh, this message translates to:
  /// **'编辑'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In zh, this message translates to:
  /// **'删除'**
  String get delete;

  /// No description provided for @confirm.
  ///
  /// In zh, this message translates to:
  /// **'确认'**
  String get confirm;

  /// No description provided for @close.
  ///
  /// In zh, this message translates to:
  /// **'关闭'**
  String get close;

  /// No description provided for @loading.
  ///
  /// In zh, this message translates to:
  /// **'加载中...'**
  String get loading;

  /// No description provided for @error.
  ///
  /// In zh, this message translates to:
  /// **'出错了'**
  String get error;

  /// No description provided for @retry.
  ///
  /// In zh, this message translates to:
  /// **'重试'**
  String get retry;

  /// No description provided for @videoPlay.
  ///
  /// In zh, this message translates to:
  /// **'播放视频'**
  String get videoPlay;

  /// No description provided for @videoPause.
  ///
  /// In zh, this message translates to:
  /// **'暂停视频'**
  String get videoPause;

  /// No description provided for @videoReplay.
  ///
  /// In zh, this message translates to:
  /// **'重新播放视频'**
  String get videoReplay;

  /// No description provided for @videoMute.
  ///
  /// In zh, this message translates to:
  /// **'静音'**
  String get videoMute;

  /// No description provided for @videoUnmute.
  ///
  /// In zh, this message translates to:
  /// **'开启声音'**
  String get videoUnmute;

  /// No description provided for @videoSeek.
  ///
  /// In zh, this message translates to:
  /// **'视频进度'**
  String get videoSeek;

  /// No description provided for @videoLoadError.
  ///
  /// In zh, this message translates to:
  /// **'视频无法播放，请检查网络或文件格式后重试'**
  String get videoLoadError;

  /// No description provided for @empty.
  ///
  /// In zh, this message translates to:
  /// **'暂无数据'**
  String get empty;

  /// No description provided for @petSelect.
  ///
  /// In zh, this message translates to:
  /// **'选择宠物'**
  String get petSelect;

  /// No description provided for @petAdd.
  ///
  /// In zh, this message translates to:
  /// **'添加宠物'**
  String get petAdd;

  /// No description provided for @petEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有宠物档案'**
  String get petEmpty;

  /// No description provided for @petCreateHint.
  ///
  /// In zh, this message translates to:
  /// **'宠物创建入口待接入'**
  String get petCreateHint;

  /// No description provided for @petSelectHint.
  ///
  /// In zh, this message translates to:
  /// **'请选择一只宠物'**
  String get petSelectHint;

  /// No description provided for @petAddFirst.
  ///
  /// In zh, this message translates to:
  /// **'先添加宠物，再开始记录'**
  String get petAddFirst;

  /// No description provided for @petProfileIncomplete.
  ///
  /// In zh, this message translates to:
  /// **'档案待补充'**
  String get petProfileIncomplete;

  /// No description provided for @profileEdit.
  ///
  /// In zh, this message translates to:
  /// **'编辑档案'**
  String get profileEdit;

  /// No description provided for @profileName.
  ///
  /// In zh, this message translates to:
  /// **'名字'**
  String get profileName;

  /// No description provided for @profileType.
  ///
  /// In zh, this message translates to:
  /// **'类型'**
  String get profileType;

  /// No description provided for @profileSpecies.
  ///
  /// In zh, this message translates to:
  /// **'品种'**
  String get profileSpecies;

  /// No description provided for @profileColor.
  ///
  /// In zh, this message translates to:
  /// **'颜色'**
  String get profileColor;

  /// No description provided for @profileGender.
  ///
  /// In zh, this message translates to:
  /// **'性别'**
  String get profileGender;

  /// No description provided for @profileBirthDate.
  ///
  /// In zh, this message translates to:
  /// **'生日'**
  String get profileBirthDate;

  /// No description provided for @profileContractDate.
  ///
  /// In zh, this message translates to:
  /// **'签订契约时间'**
  String get profileContractDate;

  /// No description provided for @profileBandNumber.
  ///
  /// In zh, this message translates to:
  /// **'脚环号'**
  String get profileBandNumber;

  /// No description provided for @profileBirthplace.
  ///
  /// In zh, this message translates to:
  /// **'出生地'**
  String get profileBirthplace;

  /// No description provided for @profileBreeder.
  ///
  /// In zh, this message translates to:
  /// **'繁育人'**
  String get profileBreeder;

  /// No description provided for @profileNotes.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get profileNotes;

  /// No description provided for @profileBasicInfo.
  ///
  /// In zh, this message translates to:
  /// **'基础档案'**
  String get profileBasicInfo;

  /// No description provided for @profilePrice.
  ///
  /// In zh, this message translates to:
  /// **'身价'**
  String get profilePrice;

  /// No description provided for @profilePriceHelp.
  ///
  /// In zh, this message translates to:
  /// **'购入或领养时实际支付金额，计入总花费。留空表示未知。'**
  String get profilePriceHelp;

  /// No description provided for @profilePriceInvalid.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效金额（最多两位小数）'**
  String get profilePriceInvalid;

  /// No description provided for @profileNameRequired.
  ///
  /// In zh, this message translates to:
  /// **'名字不能为空'**
  String get profileNameRequired;

  /// No description provided for @profileEditLayout.
  ///
  /// In zh, this message translates to:
  /// **'编辑档案布局'**
  String get profileEditLayout;

  /// No description provided for @profileResetLayout.
  ///
  /// In zh, this message translates to:
  /// **'重置'**
  String get profileResetLayout;

  /// No description provided for @profileFinishLayout.
  ///
  /// In zh, this message translates to:
  /// **'完成'**
  String get profileFinishLayout;

  /// No description provided for @profileLayoutHint.
  ///
  /// In zh, this message translates to:
  /// **'拖动调整顺序，隐藏的字段移至下方自定义区。'**
  String get profileLayoutHint;

  /// No description provided for @profileLayoutEmpty.
  ///
  /// In zh, this message translates to:
  /// **'没有显示的基础字段'**
  String get profileLayoutEmpty;

  /// No description provided for @profileCustom.
  ///
  /// In zh, this message translates to:
  /// **'自定义'**
  String get profileCustom;

  /// No description provided for @profileCustomHint.
  ///
  /// In zh, this message translates to:
  /// **'添加文本字段，或将基础字段收纳到这里。'**
  String get profileCustomHint;

  /// No description provided for @profileAddCustom.
  ///
  /// In zh, this message translates to:
  /// **'添加自定义字段'**
  String get profileAddCustom;

  /// No description provided for @profileEditCustom.
  ///
  /// In zh, this message translates to:
  /// **'编辑自定义字段'**
  String get profileEditCustom;

  /// No description provided for @profileDeleteCustom.
  ///
  /// In zh, this message translates to:
  /// **'删除自定义字段'**
  String get profileDeleteCustom;

  /// No description provided for @profileDeleteCustomQuestion.
  ///
  /// In zh, this message translates to:
  /// **'删除自定义字段？'**
  String get profileDeleteCustomQuestion;

  /// No description provided for @profileDeleteCustomHint.
  ///
  /// In zh, this message translates to:
  /// **'保存档案布局后，此字段及内容将被删除。'**
  String get profileDeleteCustomHint;

  /// No description provided for @profileMoveToBasic.
  ///
  /// In zh, this message translates to:
  /// **'移至基础档案'**
  String get profileMoveToBasic;

  /// No description provided for @profileMoveToCustom.
  ///
  /// In zh, this message translates to:
  /// **'移至自定义'**
  String get profileMoveToCustom;

  /// No description provided for @profileSaveLayout.
  ///
  /// In zh, this message translates to:
  /// **'保存布局'**
  String get profileSaveLayout;

  /// No description provided for @profileFieldTitle.
  ///
  /// In zh, this message translates to:
  /// **'标题'**
  String get profileFieldTitle;

  /// No description provided for @profileFieldContent.
  ///
  /// In zh, this message translates to:
  /// **'内容'**
  String get profileFieldContent;

  /// No description provided for @profileNeutered.
  ///
  /// In zh, this message translates to:
  /// **'绝育'**
  String get profileNeutered;

  /// No description provided for @profileAllergies.
  ///
  /// In zh, this message translates to:
  /// **'过敏信息'**
  String get profileAllergies;

  /// No description provided for @profileMedicalHistory.
  ///
  /// In zh, this message translates to:
  /// **'病史'**
  String get profileMedicalHistory;

  /// No description provided for @profileClearContractDate.
  ///
  /// In zh, this message translates to:
  /// **'清除签订契约时间'**
  String get profileClearContractDate;

  /// No description provided for @profileNotFilled.
  ///
  /// In zh, this message translates to:
  /// **'未填写'**
  String get profileNotFilled;

  /// No description provided for @typeParrot.
  ///
  /// In zh, this message translates to:
  /// **'鹦鹉'**
  String get typeParrot;

  /// No description provided for @typeCat.
  ///
  /// In zh, this message translates to:
  /// **'猫'**
  String get typeCat;

  /// No description provided for @typeDog.
  ///
  /// In zh, this message translates to:
  /// **'狗'**
  String get typeDog;

  /// No description provided for @typeOther.
  ///
  /// In zh, this message translates to:
  /// **'其他'**
  String get typeOther;

  /// No description provided for @genderUnknown.
  ///
  /// In zh, this message translates to:
  /// **'未知'**
  String get genderUnknown;

  /// No description provided for @genderMale.
  ///
  /// In zh, this message translates to:
  /// **'公'**
  String get genderMale;

  /// No description provided for @genderFemale.
  ///
  /// In zh, this message translates to:
  /// **'母'**
  String get genderFemale;

  /// No description provided for @weightRecord.
  ///
  /// In zh, this message translates to:
  /// **'记录体重'**
  String get weightRecord;

  /// No description provided for @weightInput.
  ///
  /// In zh, this message translates to:
  /// **'输入数值'**
  String get weightInput;

  /// No description provided for @weightLabel.
  ///
  /// In zh, this message translates to:
  /// **'体重'**
  String get weightLabel;

  /// No description provided for @weightSave.
  ///
  /// In zh, this message translates to:
  /// **'保存记录'**
  String get weightSave;

  /// No description provided for @weightSaved.
  ///
  /// In zh, this message translates to:
  /// **'记录已保存'**
  String get weightSaved;

  /// No description provided for @weightInvalid.
  ///
  /// In zh, this message translates to:
  /// **'请输入有效体重'**
  String get weightInvalid;

  /// No description provided for @weightLatest.
  ///
  /// In zh, this message translates to:
  /// **'最新体重'**
  String get weightLatest;

  /// No description provided for @weightCount.
  ///
  /// In zh, this message translates to:
  /// **'记录数量'**
  String get weightCount;

  /// No description provided for @weightAverage.
  ///
  /// In zh, this message translates to:
  /// **'平均体重'**
  String get weightAverage;

  /// No description provided for @weightTrend.
  ///
  /// In zh, this message translates to:
  /// **'变化趋势'**
  String get weightTrend;

  /// No description provided for @weightEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有体重记录。'**
  String get weightEmpty;

  /// No description provided for @weightFor.
  ///
  /// In zh, this message translates to:
  /// **'为 {name} 记录体重'**
  String weightFor(String name);

  /// No description provided for @recordAdd.
  ///
  /// In zh, this message translates to:
  /// **'新建记录'**
  String get recordAdd;

  /// No description provided for @recordNotes.
  ///
  /// In zh, this message translates to:
  /// **'备注'**
  String get recordNotes;

  /// No description provided for @recordOptional.
  ///
  /// In zh, this message translates to:
  /// **'可选'**
  String get recordOptional;

  /// No description provided for @recentRecords.
  ///
  /// In zh, this message translates to:
  /// **'最近记录'**
  String get recentRecords;

  /// No description provided for @viewDetails.
  ///
  /// In zh, this message translates to:
  /// **'查看详情'**
  String get viewDetails;

  /// No description provided for @recentEmpty.
  ///
  /// In zh, this message translates to:
  /// **'还没有记录，点击中间的记录按钮开始添加。'**
  String get recentEmpty;

  /// No description provided for @insightsTitle.
  ///
  /// In zh, this message translates to:
  /// **'洞察'**
  String get insightsTitle;

  /// No description provided for @insightsPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'统计分析页还在补齐中。'**
  String get insightsPlaceholder;

  /// No description provided for @photosTitle.
  ///
  /// In zh, this message translates to:
  /// **'相册'**
  String get photosTitle;

  /// No description provided for @photosPlaceholder.
  ///
  /// In zh, this message translates to:
  /// **'照片与视频页还在补齐中。'**
  String get photosPlaceholder;

  /// No description provided for @annualReport.
  ///
  /// In zh, this message translates to:
  /// **'年度报告'**
  String get annualReport;

  /// No description provided for @aiAssistant.
  ///
  /// In zh, this message translates to:
  /// **'AI 助手'**
  String get aiAssistant;

  /// No description provided for @aiComingSoon.
  ///
  /// In zh, this message translates to:
  /// **'AI 助手待接入'**
  String get aiComingSoon;

  /// No description provided for @reportComingSoon.
  ///
  /// In zh, this message translates to:
  /// **'年度报告待接入'**
  String get reportComingSoon;

  /// No description provided for @settingsComingSoon.
  ///
  /// In zh, this message translates to:
  /// **'设置页待接入'**
  String get settingsComingSoon;

  /// No description provided for @ageLessThanMonth.
  ///
  /// In zh, this message translates to:
  /// **'不足1个月'**
  String get ageLessThanMonth;

  /// No description provided for @ageToday.
  ///
  /// In zh, this message translates to:
  /// **'今天'**
  String get ageToday;

  /// No description provided for @companionDuration.
  ///
  /// In zh, this message translates to:
  /// **'陪伴'**
  String get companionDuration;

  /// No description provided for @age.
  ///
  /// In zh, this message translates to:
  /// **'年龄'**
  String get age;

  /// No description provided for @expenseTotal.
  ///
  /// In zh, this message translates to:
  /// **'总花费'**
  String get expenseTotal;

  /// No description provided for @expenseCount.
  ///
  /// In zh, this message translates to:
  /// **'花费笔数'**
  String get expenseCount;

  /// No description provided for @eventCount.
  ///
  /// In zh, this message translates to:
  /// **'事件数'**
  String get eventCount;

  /// No description provided for @checkinCount.
  ///
  /// In zh, this message translates to:
  /// **'打卡次数'**
  String get checkinCount;

  /// No description provided for @recentEvents.
  ///
  /// In zh, this message translates to:
  /// **'最近事件'**
  String get recentEvents;

  /// No description provided for @pendingTasks.
  ///
  /// In zh, this message translates to:
  /// **'待办事项'**
  String get pendingTasks;

  /// No description provided for @taskOverdue.
  ///
  /// In zh, this message translates to:
  /// **'逾期 {days} 天'**
  String taskOverdue(int days);

  /// No description provided for @taskToday.
  ///
  /// In zh, this message translates to:
  /// **'今天'**
  String get taskToday;

  /// No description provided for @taskUpcoming.
  ///
  /// In zh, this message translates to:
  /// **'{days} 天后'**
  String taskUpcoming(int days);

  /// No description provided for @taskCheckin.
  ///
  /// In zh, this message translates to:
  /// **'打卡'**
  String get taskCheckin;

  /// No description provided for @taskMakeCheckin.
  ///
  /// In zh, this message translates to:
  /// **'补卡'**
  String get taskMakeCheckin;

  /// No description provided for @detailsWeight.
  ///
  /// In zh, this message translates to:
  /// **'体重'**
  String get detailsWeight;

  /// No description provided for @detailsExpense.
  ///
  /// In zh, this message translates to:
  /// **'花费'**
  String get detailsExpense;

  /// No description provided for @detailsEvent.
  ///
  /// In zh, this message translates to:
  /// **'事件'**
  String get detailsEvent;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
