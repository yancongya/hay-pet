// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get lessonToolTitle => '语音训练 / 网课';

  @override
  String get lessonToolDescription => '音频课程、定时播放与训练记录';

  @override
  String get lessonNextPlayback => '下次播放';

  @override
  String get lessonShowOnHome => '首页网课快捷入口';

  @override
  String get lessonShowOnHomeHint => '仅显示或隐藏入口，不影响训练记录和定时播放。';

  @override
  String get lessonShortcutSaveFailed => '入口保存失败';

  @override
  String get appTitle => 'HeyPet';

  @override
  String get tabHome => '首页';

  @override
  String get tabProfile => '档案';

  @override
  String get tabInsights => '洞察';

  @override
  String get tabOnlineLessons => '网课';

  @override
  String get tabPhotos => '相册';

  @override
  String get tabDetails => '明细';

  @override
  String get settings => '设置';

  @override
  String get save => '保存';

  @override
  String get cancel => '取消';

  @override
  String get add => '添加';

  @override
  String get edit => '编辑';

  @override
  String get delete => '删除';

  @override
  String get confirm => '确认';

  @override
  String get close => '关闭';

  @override
  String get loading => '加载中...';

  @override
  String get error => '出错了';

  @override
  String get retry => '重试';

  @override
  String get videoPlay => '播放视频';

  @override
  String get videoPause => '暂停视频';

  @override
  String get videoReplay => '重新播放视频';

  @override
  String get videoMute => '静音';

  @override
  String get videoUnmute => '开启声音';

  @override
  String get videoSeek => '视频进度';

  @override
  String get videoLoadError => '视频无法播放，请检查网络或文件格式后重试';

  @override
  String get empty => '暂无数据';

  @override
  String get petSelect => '选择宠物';

  @override
  String get petAdd => '添加宠物';

  @override
  String get petEmpty => '还没有宠物档案';

  @override
  String get petCreateHint => '宠物创建入口待接入';

  @override
  String get petSelectHint => '请选择一只宠物';

  @override
  String get petAddFirst => '先添加宠物，再开始记录';

  @override
  String get petProfileIncomplete => '档案待补充';

  @override
  String get profileEdit => '编辑档案';

  @override
  String get profileName => '名字';

  @override
  String get profileType => '类型';

  @override
  String get profileSpecies => '品种';

  @override
  String get profileColor => '颜色';

  @override
  String get profileGender => '性别';

  @override
  String get profileBirthDate => '生日';

  @override
  String get profileContractDate => '签订契约时间';

  @override
  String get profileBandNumber => '脚环号';

  @override
  String get profileBirthplace => '出生地';

  @override
  String get profileBreeder => '繁育人';

  @override
  String get profileNotes => '备注';

  @override
  String get profileBasicInfo => '基础档案';

  @override
  String get profilePrice => '身价';

  @override
  String get profilePriceHelp => '购入或领养时实际支付金额，计入总花费。留空表示未知。';

  @override
  String get profilePriceInvalid => '请输入有效金额（最多两位小数）';

  @override
  String get profileNameRequired => '名字不能为空';

  @override
  String get profileEditLayout => '编辑档案布局';

  @override
  String get profileResetLayout => '重置';

  @override
  String get profileFinishLayout => '完成';

  @override
  String get profileLayoutHint => '拖动调整顺序，隐藏的字段移至下方自定义区。';

  @override
  String get profileLayoutEmpty => '没有显示的基础字段';

  @override
  String get profileCustom => '自定义';

  @override
  String get profileCustomHint => '添加文本字段，或将基础字段收纳到这里。';

  @override
  String get profileAddCustom => '添加自定义字段';

  @override
  String get profileEditCustom => '编辑自定义字段';

  @override
  String get profileDeleteCustom => '删除自定义字段';

  @override
  String get profileDeleteCustomQuestion => '删除自定义字段？';

  @override
  String get profileDeleteCustomHint => '保存档案布局后，此字段及内容将被删除。';

  @override
  String get profileMoveToBasic => '移至基础档案';

  @override
  String get profileMoveToCustom => '移至自定义';

  @override
  String get profileSaveLayout => '保存布局';

  @override
  String get profileFieldTitle => '标题';

  @override
  String get profileFieldContent => '内容';

  @override
  String get profileNeutered => '绝育';

  @override
  String get profileAllergies => '过敏信息';

  @override
  String get profileMedicalHistory => '病史';

  @override
  String get profileClearContractDate => '清除签订契约时间';

  @override
  String get profileNotFilled => '未填写';

  @override
  String get typeParrot => '鹦鹉';

  @override
  String get typeCat => '猫';

  @override
  String get typeDog => '狗';

  @override
  String get typeOther => '其他';

  @override
  String get genderUnknown => '未知';

  @override
  String get genderMale => '公';

  @override
  String get genderFemale => '母';

  @override
  String get weightRecord => '记录体重';

  @override
  String get weightInput => '输入数值';

  @override
  String get weightLabel => '体重';

  @override
  String get weightSave => '保存记录';

  @override
  String get weightSaved => '记录已保存';

  @override
  String get weightInvalid => '请输入有效体重';

  @override
  String get weightLatest => '最新体重';

  @override
  String get weightCount => '记录数量';

  @override
  String get weightAverage => '平均体重';

  @override
  String get weightTrend => '变化趋势';

  @override
  String get weightEmpty => '还没有体重记录。';

  @override
  String weightFor(String name) {
    return '为 $name 记录体重';
  }

  @override
  String get recordAdd => '新建记录';

  @override
  String get recordNotes => '备注';

  @override
  String get recordOptional => '可选';

  @override
  String get recentRecords => '最近记录';

  @override
  String get viewDetails => '查看详情';

  @override
  String get recentEmpty => '还没有记录，点击中间的记录按钮开始添加。';

  @override
  String get insightsTitle => '洞察';

  @override
  String get insightsPlaceholder => '统计分析页还在补齐中。';

  @override
  String get photosTitle => '相册';

  @override
  String get photosPlaceholder => '照片与视频页还在补齐中。';

  @override
  String get annualReport => '年度报告';

  @override
  String get aiAssistant => 'AI 助手';

  @override
  String get aiComingSoon => 'AI 助手待接入';

  @override
  String get reportComingSoon => '年度报告待接入';

  @override
  String get settingsComingSoon => '设置页待接入';

  @override
  String get ageLessThanMonth => '不足1个月';

  @override
  String get ageToday => '今天';

  @override
  String get companionDuration => '陪伴';

  @override
  String get age => '年龄';

  @override
  String get expenseTotal => '总花费';

  @override
  String get expenseCount => '花费笔数';

  @override
  String get eventCount => '事件数';

  @override
  String get checkinCount => '打卡次数';

  @override
  String get recentEvents => '最近事件';

  @override
  String get pendingTasks => '待办事项';

  @override
  String taskOverdue(int days) {
    return '逾期 $days 天';
  }

  @override
  String get taskToday => '今天';

  @override
  String taskUpcoming(int days) {
    return '$days 天后';
  }

  @override
  String get taskCheckin => '打卡';

  @override
  String get taskMakeCheckin => '补卡';

  @override
  String get detailsWeight => '体重';

  @override
  String get detailsExpense => '花费';

  @override
  String get detailsEvent => '事件';
}
