export default {
  common: {
    empty: { noData: '暂无数据' },
    unit: {
      items: '条',
      records: '条记录',
      pets: '只宠物',
      years: '岁',
      months: '个月',
      days: '天',
      times: '次',
      pieces: '件',
      year: '年',
      month: '月',
      yuan: '元',
      transactions: '笔',
      kgPerMonth: 'kg/月',
      perDay: '/天',
      recordsPerDay: '条/天',
    },
    month: {
      '1': '1月', '2': '2月', '3': '3月', '4': '4月',
      '5': '5月', '6': '6月', '7': '7月', '8': '8月',
      '9': '9月', '10': '10月', '11': '11月', '12': '12月',
    },
    gender: { male: '公', female: '母', unknown: '未知' },
    value: { empty: '(空)', unknown: '未知', none: '无' },
    duration: { lessThanMonth: '不到1个月' },
    priority: { urgent: '紧急', normal: '一般', low: '低' },
    view: { grid: '网格', list: '列表', timeline: '时间线' },
    dimension: { day: '日', week: '周', month: '月', year: '年' },
    action: {
      cancel: '取消', confirm: '确定', delete: '删除', save: '保存',
      update: '更新', add: '添加', viewAll: '查看全部', today: '今天',
      allow: '允许', disallow: '禁止',
    },
    modal: { confirmDelete: '确认删除' },
    success: { deleted: '已删除' },
    error: { operationFailed: '操作失败' },
    status: { loading: '加载中...' },
    placeholder: { selectDate: '请选择日期', selectDateTime: '请选择日期时间' },
    alt: { image: '图片', preview: '预览', file: '文件' },
    pet: { default: '宠物' },
  },

  nav: {
    home: '概览', profile: '档案', details: '明细', insights: '洞察',
    photos: '相册', reminders: '提醒', settings: '设置', record: '记录',
    action: { addPet: '添加宠物', addRecord: '添加记录', settings: '设置' },
    pet: { select: '选择宠物' },
  },

  home: {
    welcome: { greeting: '你好，铲屎官！', defaultPet: '你的宝贝', subtitle: '今天 {pet} 一切安好~' },
    stats: {
      weight: '体重', events: '事件', expenses: '花费', checkin: '打卡',
      thisMonth: '本月', todoItems: '条待办', pieces: '件', times: '次',
    },
    section: { recentEvents: '最近事件', pendingTasks: '待办事项' },
    profile: { companionDuration: '陪伴' },
    task: { checkin: '打卡', makeCheckin: '补卡' },
  },

  profile: {
    field: {
      name: '昵称', type: '类型', species: '品种', gender: '性别',
      birthDate: '出生日期', contractDate: '开始饲养日期', notes: '备注',
      neutered: '绝育状态', allergies: '过敏信息', medicalHistory: '病史',
    },
    section: { basicInfo: '基本信息', tags: '标签', healthInfo: '健康信息' },
    placeholder: {
      petName: '宠物名称', species: '如：英短蓝猫', selectBirthDate: '选择出生日期',
      selectContractDate: '选择饲养日期', addNotes: '添加备注', newTag: '新标签',
      allergies: '如：对鸡肉过敏', medicalHistory: '记录重要病史',
    },
    value: { notFilled: '未填写' },
    neutered: { yes: '已绝育', no: '未绝育', unknown: '未知' },
    action: { addTag: '添加标签' },
    stats: { age: '年龄', companionDuration: '已陪伴', zodiac: '星座' },
    warning: { nameRequired: '昵称不能为空', tagExists: '标签已存在' },
    success: { saved: '已保存', healthUpdated: '健康信息已更新' },
    event: { changedLabel: '修改了{label}' },
    cover: { clickToChange: '点击更换封面', blur: '模糊', opacity: '透明度' },
    empty: { addPetFirst: '请先在设置中添加一只宠物' },
  },

  details: {
    stats: { weight: '体重', expenses: '花费', events: '事件' },
    action: { thisMonth: '本月' },
    placeholder: { search: '搜索记录...' },
    status: { noMore: '没有更多了' },
    empty: {
      noMatch: '未找到匹配记录', noRecords: '暂无记录',
      tryOtherKeywords: '试试其他关键词', addFirstRecord: '点击底部「记录」按钮添加第一条记录',
    },
    modal: { deleteRecordConfirm: '确定要删除这条记录吗？删除后无法恢复。' },
    record: { weightPrefix: '体重:' },
    task: { pendingTasks: '待办任务', checkin: '打卡', makeCheckin: '补卡', hideLogs: '隐藏日志', showLogs: '显示日志', checkinSuccess: '打卡成功' },
  },

  insights: {
    tab: { weight: '体重', expense: '花费', event: '事件' },
    period: { yearMonth: '{year}年{month}月', year: '{year} 年', allTime: '全部时间' },
    scope: { month: '月', year: '年', all: '全部' },
    section: { analysis: '分析' },
    empty: { noData: '当前时间段暂无数据' },
    unit: { dataPoints: '个数据点' },
    weight: {
      trend: '体重趋势', monthlyChange: '本月变化', latest: '最新',
      highest: '最高', lowest: '最低', average: '平均', trendLabel: '趋势',
    },
    weightAnalysis: {
      trendAnalysis: '体重趋势',
      stability: '稳定性',
      stable: '稳定',
      moderate: '一般',
      volatile: '波动大',
      monthComparison: '月度对比',
      safetyRange: '安全区间',
      yearCurve: '年度曲线',
      growing: '增长中',
      declining: '下降中',
      steady: '稳定',
      normal: '正常',
      warning: '注意',
      outsideRange: '超出范围',
      mean30d: '30天均值',
      range: '波动范围',
      safeZone: '安全区间',
      currentStatus: '当前状态',
      thisMonth: '本月',
      lastMonth: '上月',
      change: '变化',
    },
    expense: {
      overview: '花费概览', dailyAvg: '日均', perTransaction: '笔均',
      transactionCount: '笔数', categoryCount: '分类', trend: '花费趋势',
      categoryChart: '花费分类', totalAmount: '共 ¥{amount}', categoryRanking: '分类排行',
      monthlyTrend: '月度趋势', heatmap: '年度热力图', topExpenses: 'Top5 花费',
      comparison: '环比变化', lastMonth: '上月', thisMonth: '本月', change: '变化',
    },
    event: {
      overview: '事件概览', distribution: '事件分布',
      totalCount: '共 {count} 次', ranking: '事件排行',
      typeDistribution: '事件类型分布', typeRanking: '事件类型排行',
      monthlyTrend: '月度趋势', heatmap: '年度热力图',
    },
    heatmap: { yearRecords: '{year} 年记录', totalRecords: '共 {count} 条记录' },
    trend: { monthlyTrend: '月度趋势' },
    chart: { weightKg: '体重(kg)', expenseYuan: '花费(¥)' },
    ranking: { expense: '花费排行', event: '事件排行' },
    category: { title: '花费分类', total: '共 ¥{amount}' },
    habit: { weightChange: '体重变化', dailyExpense: '日均花费', recordFrequency: '记录频率' },
    task: { title: '打卡任务统计', taskCount: '任务数', totalCheckins: '总打卡', avgStreak: '平均连续', completionRate: '完成率', taskDetail: '任务明细' },
  },

  photos: {
    title: '照片相册', subtitle: '的照片',
    hero: { badge: '照片', photosUnit: '张', total: '总数', thisMonth: '本月', videos: '视频', favorites: '收藏' },
    action: { upload: '上传照片', manageTags: '管理标签', favorite: '收藏', unfavorite: '取消收藏', batchDelete: '批量删除', batchTag: '批量标签' },
    filter: { all: '全部', manual: '手动上传', record: '记录附件', search: '搜索名称/标签...', searchPlaceholder: '搜索照片...', allTags: '全部标签', month: '月份', allMonths: '全部月份', dateRange: '日期范围', startDate: '开始日期', endDate: '结束日期' },
    loading: { loadMore: '加载更多...', noMore: '没有更多照片了' },
    pagination: { showing: '显示 {count} / {total} 张照片' },
    view: { grid: '网格', timeline: '时间线', waterfall: '瀑布流' },
    timeline: { monthFormat: '{year}年{month}月', photosUnit: '张' },
    tag: {
      all: '全部标签', manager: '标签管理', manage: '管理标签', add: '添加标签', remove: '移除标签',
      custom: '自定义标签', predefined: '预设标签', allTags: '所有标签',
      addPlaceholder: '输入新标签...', noCustom: '暂无自定义标签',
      daily: '日常', medical: '医疗', food: '美食', travel: '旅行', anniversary: '纪念日',
      weightRecord: '体重记录', expenseRecord: '花费记录', eventRecord: '事件记录',
      rename: '重命名', renameTag: '重命名标签', search: '搜索标签...', count: '({count})',
      done: '完成', colorPicker: '选择颜色', empty: '暂无标签',
      confirmDelete: '确定要删除标签 "{name}" 吗？', deleteSuccess: '标签已删除', renameSuccess: '标签已重命名',
      manageTitle: '标签管理', allTagsTitle: '所有标签', customTagsTitle: '自定义标签',
    },
    card: { sourceManual: '手动', sourceRecord: '记录' },
    batch: { selected: '已选 {count} 张', favorite: '收藏', tag: '标签', delete: '删除' },
    empty: { noPhotos: '暂无照片', uploadFirst: '上传第一张照片' },
  },

  reminders: {
    title: '提醒事项', subtitle: '的提醒', action: { add: '添加提醒' },
    section: { pending: '待办提醒', completed: '已完成' },
    empty: { noPending: '暂无待办提醒', noCompleted: '暂无已完成提醒' },
  },

  settings: {
    title: '设置', subtitle: '管理应用设置和宠物信息',
    event: { changedSetting: '修改了系统设置: {field}' },
    field: { weightUnit: '体重单位', dateFormat: '日期格式', mediaSettings: '媒体设置', avatar: '头像', video: '视频' },
    value: { updated: '已更新' },
    section: {
      general: '通用设置', media: '媒体设置', petManagement: '宠物管理',
      account: '账号管理', appearance: '外观设置', theme: '主题外观', language: '语言设置',
      ai: 'AI 设置', data: '数据管理',
    },
    weightUnit: { kg: '千克 (kg)', g: '克 (g)', lb: '磅 (lb)' },
    media: {
      description: '配置头像、封面、记录照片和相册的上传限制',
      maxAvatarSize: '头像最大体积 (MB)', maxCoverSize: '封面最大体积 (MB)',
      maxRecordPhotoSize: '记录照片最大体积 (MB)', maxAlbumSize: '相册最大体积 (MB)',
      maxVideoSize: '视频最大体积 (MB)', allowVideo: '允许上传视频',
      hint: {
        photo: '头像/封面/记录照片：默认最大 5MB',
        video: '视频：默认最大 50MB，支持 MP4/WebM 格式',
      },
    },
    theme: { light: '浅色', dark: '深色', system: '跟随系统' },
    language: { zhCN: '简体中文', en: 'English' },
    action: { addPet: '添加宠物', addFirstPet: '添加第一只宠物', logout: '退出登录' },
    pet: { defaultName: '新宠物' },
    empty: { noPets: '暂无宠物' },
    modal: { deletePetConfirm: '确定要删除 {name} 吗？删除后无法恢复。' },
    success: { completeProfile: '请在档案页完善宠物信息', loggedOut: '已退出登录' },

    // AI 设置
    ai: {
      description: '配置 AI 服务商，用于宠物健康分析和智能建议',
      provider: 'AI 服务商',
      apiKey: 'API Key',
      apiKeyPlaceholder: '输入 API Key',
      model: '模型选择',
      testConnection: '测试连接',
      testSuccess: '连接成功',
      testFailed: '连接失败',
    },

    // 数据管理
    data: {
      export: '导出数据', exportDesc: '导出所有宠物数据和设置为 JSON 文件',
      exportBtn: '导出', exportSuccess: '数据导出成功',
      import: '导入数据', importDesc: '从 JSON 文件导入宠物数据和设置',
      importBtn: '导入', importSuccess: '数据导入成功', importError: '导入失败，文件格式不正确',
      importConfirm: '确认导入', importWarning: '导入将覆盖当前设置，是否继续？',
      clear: '清除数据', clearDesc: '清除所有本地数据，此操作不可恢复',
      clearBtn: '清除', clearSuccess: '数据已清除',
      clearConfirm: '确认清除', clearWarning: '确定要清除所有数据吗？此操作不可恢复！',
    },
  },

  record: {
    title: {
      edit: '编辑记录', addWeight: '记录体重', addExpense: '记录花费', addEvent: '记录事件',
    },
    tab: { weight: '体重', expense: '花费', event: '事件' },
    category: {
      food: '食品', medical: '医疗', grooming: '洗护', toys: '玩具',
      supplies: '用品', other: '其他',
    },
    eventType: {
      vaccination: '疫苗', checkup: '体检', deworming: '驱虫',
      illness: '疾病', surgery: '手术', other: '其他',
    },
    section: { category: '分类', eventType: '事件类型', recordInfo: '记录信息', taskMode: '任务模式' },
    field: { dateTime: '日期时间', notes: '备注', images: '图片', name: '名称', icon: '图标', recurrence: '循环频率', interval: '间隔', reminderTime: '提醒时间', taskDescription: '任务描述' },
    placeholder: { optional: '可选', enterName: '输入名称', selectRecurrence: '选择循环频率', intervalPlaceholder: '每 N 次', reminderPlaceholder: '选择提醒时间' },
    hint: {
      recordWeight: '记录当前宠物体重', enterAmount: '输入金额',
      limits: '最多 {max} 个，图片 {photoSize} MB，视频 {videoSize} MB',
    },
    unit: { kilogram: '千克', gram: '克' },
    action: { custom: '自定义', switchToTask: '切换为循环任务', switchToEvent: '切换为普通事件' },
    task: {
      none: '不循环', daily: '每天', weekly: '每周', monthly: '每月', yearly: '每年',
      enabled: '循环任务已开启', disabled: '普通事件模式',
      intervalHint: '每 {interval} {unit}', intervalPrefix: '每',
      unitDaily: '天', unitWeekly: '周', unitMonthly: '月', unitYearly: '年',
      toggleCheckinTask: '循环任务',
      today: '今天到期', overdue: '已过期 {days} 天', upcoming: '{days} 天后到期',
    },
    warning: {
      enterCategoryName: '请输入分类名称', selectDateTime: '请选择日期时间',
      invalidWeight: '请输入有效的体重值', invalidAmount: '请输入有效的金额',
      selectCategory: '请选择花费分类', selectEventType: '请选择事件类型',
      selectRecurrence: '请选择循环频率',
    },
    success: { updated: '记录已更新', saved: '记录已保存' },
    error: { saveFailed: '保存失败' },
    modal: { addCustomCategory: '添加自定义分类', addCustomEventType: '添加自定义事件类型' },
  },

  imageUpload: {
    warning: {
      maxFiles: '最多上传 {max} 个文件', videoNotAllowed: '当前设置不允许上传视频',
      videoTooLarge: '视频大小不能超过 {max}MB', unsupportedFileType: '仅支持图片或视频文件',
      imageTooLarge: '图片大小不能超过 {max}MB',
    },
    modal: { deleteConfirm: '确定要删除这个文件吗？' },
    label: { video: '视频' },
    hint: { limits: '最多 {max} 个，图片 {photoSize} MB，视频 {videoSize} MB' },
  },

  database: {
    title: '数据存储',
    category: {
      weightRecords: '体重记录', expenseRecords: '花费记录', eventRecords: '事件记录',
      photosVideos: '照片/视频', reminders: '提醒事项', petProfile: '宠物档案',
      profileDetails: '档案详情', systemSettings: '系统设置', petConfig: '宠物配置',
      otherData: '其他数据',
    },
  },

  pet: {
    type: {
      cat: '猫', dog: '狗', bird: '鸟', fish: '鱼',
      rabbit: '兔', hamster: '仓鼠', other: '其他',
    },
    error: { fetchFailed: '获取宠物列表失败' },
  },

  petEdit: {
    title: { add: '添加宠物', edit: '编辑宠物' },
    field: {
      name: '宠物名称', type: '宠物类型', species: '宠物品种',
      gender: '性别', birthDate: '出生日期', notes: '备注',
    },
    placeholder: {
      name: '请输入宠物名称', selectType: '请选择宠物类型', enterType: '请输入宠物类型',
      selectSpecies: '请选择品种', enterSpecies: '请输入品种，如：英短蓝猫',
      selectBirthDate: '选择出生日期', notes: '可以记录一些特殊信息',
    },
    action: { preset: '选择预设', custom: '自定义' },
    warning: { nameRequired: '请输入宠物名称' },
    error: { selectType: '请选择或输入宠物类型' },
    success: { added: '宠物添加成功', updated: '宠物信息已更新' },
  },

  avatar: {
    error: { imageOnly: '只能上传图片文件', imageTooLarge: '图片大小不能超过 5MB' },
    action: { changeCover: '更换封面', changeAvatar: '更换头像', reselect: '重新选择' },
    crop: {
      title: '调整图片', hint: '拖动图片或滚动滚轮调整',
      horizontal: '水平', vertical: '垂直', zoom: '缩放',
    },
  },

  auth: {
    subtitle: '宠物成长记录与智能分析平台',
    tab: { login: '登录', register: '注册' },
    placeholder: { nickname: '昵称', email: '邮箱', password: '密码', confirmPassword: '确认密码' },
    action: { login: '登录', register: '注册' },
    error: { passwordMismatch: '两次密码不一致' },
    success: { login: '登录成功', register: '注册成功' },
  },

  zodiac: {
    capricorn: '摩羯座', aquarius: '水瓶座', pisces: '双鱼座', aries: '白羊座',
    taurus: '金牛座', gemini: '双子座', cancer: '巨蟹座', leo: '狮子座',
    virgo: '处女座', libra: '天秤座', scorpio: '天蝎座', sagittarius: '射手座',
  },

  mock: {
    species: {
      britishShorthair: '英国短毛猫', goldenRetriever: '金毛寻回犬', ragdoll: '布偶猫',
    },
  },
}
