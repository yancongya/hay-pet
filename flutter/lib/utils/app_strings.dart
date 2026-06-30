import 'package:flutter/widgets.dart';

class AppStrings {
  const AppStrings._(this.locale);

  final Locale locale;

  static const supportedLocales = <Locale>[
    Locale('zh'),
    Locale('en'),
  ];

  static AppStrings of(BuildContext context) {
    return AppStrings._(Localizations.localeOf(context));
  }

  bool get _isEnglish => locale.languageCode == 'en';

  String get appName => 'Hay!Pet';
  String get home => _isEnglish ? 'Home' : '首页';
  String get profile => _isEnglish ? 'Profile' : '档案';
  String get insights => _isEnglish ? 'Insights' : '洞察';
  String get photos => _isEnglish ? 'Photos' : '相册';
  String get record => _isEnglish ? 'Record' : '记录';
  String get addPet => _isEnglish ? 'Add Pet' : '添加宠物';
  String get addRecord => _isEnglish ? 'Add Record' : '新增记录';
  String get editProfile => _isEnglish ? 'Edit Profile' : '编辑档案';
  String get save => _isEnglish ? 'Save' : '保存';
  String get settings => _isEnglish ? 'Settings' : '设置';
  String get annualReport => _isEnglish ? 'Annual Report' : '年报';
  String get ai => _isEnglish ? 'AI' : 'AI';
  String get petEmpty => _isEnglish ? 'No pet yet' : '还没有宠物档案';
  String get selectPet => _isEnglish ? 'Select a pet' : '选择宠物';
  String get choosePetThenDetails =>
      _isEnglish ? 'Choose a pet to view details.' : '先选择一个宠物，再查看详情。';
  String get goRecord => _isEnglish ? 'Go record' : '去记录';
}
