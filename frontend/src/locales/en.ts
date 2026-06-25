export default {
  common: {
    empty: { noData: 'No data yet' },
    unit: {
      items: 'items',
      records: 'records',
      pets: 'pets',
      years: 'years old',
      months: 'months',
      days: 'days',
      times: 'times',
      pieces: 'items',
      year: 'year',
      month: 'month',
      yuan: 'yuan',
      transactions: 'transactions',
      kgPerMonth: 'kg/mo',
      perDay: '/day',
      recordsPerDay: 'records/day',
    },
    month: {
      '1': 'Jan', '2': 'Feb', '3': 'Mar', '4': 'Apr',
      '5': 'May', '6': 'Jun', '7': 'Jul', '8': 'Aug',
      '9': 'Sep', '10': 'Oct', '11': 'Nov', '12': 'Dec',
    },
    gender: { male: 'Male', female: 'Female', unknown: 'Unknown' },
    value: { empty: '(Empty)', unknown: 'Unknown', none: 'None' },
    duration: { lessThanMonth: 'Less than 1 month' },
    priority: { urgent: 'Urgent', normal: 'Normal', low: 'Low' },
    view: { grid: 'Grid', list: 'List', timeline: 'Timeline' },
    dimension: { day: 'Day', week: 'Week', month: 'Month', year: 'Year' },
    action: {
      cancel: 'Cancel', confirm: 'Confirm', delete: 'Delete', save: 'Save',
      update: 'Update', add: 'Add', viewAll: 'View All', today: 'Today',
      allow: 'Allow', disallow: 'Disallow',
    },
    modal: { confirmDelete: 'Confirm Delete' },
    success: { deleted: 'Deleted' },
    error: { operationFailed: 'Operation failed' },
    status: { loading: 'Loading...' },
    placeholder: { selectDate: 'Select date', selectDateTime: 'Select date & time' },
    alt: { image: 'Image', preview: 'Preview', file: 'File' },
    pet: { default: 'Pet' },
  },

  nav: {
    home: 'Overview', profile: 'Profile', details: 'Details', insights: 'Insights',
    photos: 'Photos', reminders: 'Reminders', settings: 'Settings', record: 'Record',
    action: { addPet: 'Add Pet', addRecord: 'Add Record', settings: 'Settings' },
    pet: { select: 'Select Pet' },
  },

  home: {
    welcome: { greeting: 'Hello, Pet Parent!', defaultPet: 'Your Baby', subtitle: 'Today {pet} is doing great~' },
    stats: {
      weight: 'Weight', events: 'Events', expenses: 'Expenses', checkin: 'Check-in',
      thisMonth: 'This Month', todoItems: 'to-dos', pieces: 'items', times: 'times',
    },
    section: { recentEvents: 'Recent Events', pendingTasks: 'Pending Tasks' },
    profile: { companionDuration: 'Companion' },
    task: { checkin: 'Check-in', makeCheckin: 'Make up' },
  },

  profile: {
    field: {
      name: 'Name', type: 'Type', species: 'Breed', gender: 'Gender',
      birthDate: 'Birthday', contractDate: 'Adoption Date', notes: 'Notes',
      neutered: 'Spayed/Neutered', allergies: 'Allergies', medicalHistory: 'Medical History',
    },
    section: { basicInfo: 'Basic Info', tags: 'Tags', healthInfo: 'Health Info' },
    placeholder: {
      petName: 'Pet name', species: 'e.g. British Shorthair', selectBirthDate: 'Select birthday',
      selectContractDate: 'Select adoption date', addNotes: 'Add notes', newTag: 'New tag',
      allergies: 'e.g. Allergic to chicken', medicalHistory: 'Record important medical history',
    },
    value: { notFilled: 'Not filled' },
    neutered: { yes: 'Spayed/Neutered', no: 'Not spayed/neutered', unknown: 'Unknown' },
    action: { addTag: 'Add Tag' },
    stats: { age: 'Age', companionDuration: 'Companion for', zodiac: 'Zodiac' },
    warning: { nameRequired: 'Name cannot be empty', tagExists: 'Tag already exists' },
    success: { saved: 'Saved', healthUpdated: 'Health info updated' },
    event: { changedLabel: 'Changed {label}' },
    cover: { clickToChange: 'Click to change cover', blur: 'Blur', opacity: 'Opacity' },
    empty: { addPetFirst: 'Please add a pet in Settings first' },
  },

  details: {
    stats: { weight: 'Weight', expenses: 'Expenses', events: 'Events' },
    action: { thisMonth: 'This Month' },
    placeholder: { search: 'Search records...' },
    status: { noMore: 'No more data' },
    empty: {
      noMatch: 'No matching records found', noRecords: 'No records yet',
      tryOtherKeywords: 'Try other keywords', addFirstRecord: 'Tap the "Record" button below to add your first record',
    },
    modal: { deleteRecordConfirm: 'Delete this record? This action cannot be undone.' },
    record: { weightPrefix: 'Weight: ' },
    task: { pendingTasks: 'Pending Tasks', checkin: 'Check-in', makeCheckin: 'Make up', hideLogs: 'Hide Logs', showLogs: 'Show Logs', checkinSuccess: 'Check-in successful' },
  },

  insights: {
    tab: { weight: 'Weight', expense: 'Expense', event: 'Event' },
    period: { yearMonth: '{month}/{year}', year: '{year}', allTime: 'All Time' },
    scope: { month: 'Month', year: 'Year', all: 'All' },
    section: { analysis: 'Analysis' },
    empty: { noData: 'No data for this time period' },
    unit: { dataPoints: 'data points' },
    weight: {
      trend: 'Weight Trend', monthlyChange: 'Monthly Change', latest: 'Latest',
      highest: 'Highest', lowest: 'Lowest', average: 'Average', trendLabel: 'Trend',
    },
    weightAnalysis: {
      trendAnalysis: 'Weight Trend',
      stability: 'Stability',
      stable: 'Stable',
      moderate: 'Moderate',
      volatile: 'Volatile',
      monthComparison: 'Month Comparison',
      safetyRange: 'Safety Range',
      yearCurve: 'Year Curve',
      growing: 'Growing',
      declining: 'Declining',
      steady: 'Steady',
      normal: 'Normal',
      warning: 'Warning',
      outsideRange: 'Outside Range',
      mean30d: '30-day Mean',
      range: 'Range',
      safeZone: 'Safe Zone',
      currentStatus: 'Current Status',
      thisMonth: 'This Month',
      lastMonth: 'Last Month',
      change: 'Change',
    },
    expense: {
      overview: 'Expense Overview', dailyAvg: 'Daily Avg', perTransaction: 'Per Transaction',
      transactionCount: 'Transactions', categoryCount: 'Categories', trend: 'Expense Trend',
      categoryChart: 'Expense Categories', totalAmount: 'Total ¥{amount}', categoryRanking: 'Category Ranking',
      monthlyTrend: 'Monthly Trend', heatmap: 'Year Heatmap', topExpenses: 'Top Expenses',
      comparison: 'Month Comparison', lastMonth: 'Last Month', thisMonth: 'This Month', change: 'Change',
    },
    event: {
      overview: 'Event Overview', distribution: 'Event Distribution',
      totalCount: '{count} total', ranking: 'Event Ranking',
      typeDistribution: 'Event Type Distribution', typeRanking: 'Event Type Ranking',
      monthlyTrend: 'Monthly Trend', heatmap: 'Year Heatmap',
    },
    heatmap: { yearRecords: '{year} Records', totalRecords: '{count} records total' },
    trend: { monthlyTrend: 'Monthly Trend' },
    chart: { weightKg: 'Weight (kg)', expenseYuan: 'Expense (¥)' },
    ranking: { expense: 'Expense Ranking', event: 'Event Ranking' },
    category: { title: 'Expense Categories', total: 'Total ¥{amount}' },
    habit: { weightChange: 'Weight Change', dailyExpense: 'Daily Expense', recordFrequency: 'Record Frequency' },
    task: { title: 'Check-in Tasks', taskCount: 'Tasks', totalCheckins: 'Check-ins', avgStreak: 'Avg Streak', completionRate: 'Rate', taskDetail: 'Task Detail' },
  },

  photos: {
    title: 'Photo Album', subtitle: '',
    hero: { badge: 'Photos', photosUnit: 'photos', total: 'Total', thisMonth: 'This Month', videos: 'Videos', favorites: 'Favorites' },
    action: { upload: 'Upload Photo', manageTags: 'Manage Tags', favorite: 'Favorite', unfavorite: 'Unfavorite', batchDelete: 'Batch Delete', batchTag: 'Batch Tag' },
    filter: { all: 'All', manual: 'Manual Upload', record: 'Record Attachment', search: 'Search name/tags...', searchPlaceholder: 'Search photos...', allTags: 'All Tags', month: 'Month', allMonths: 'All Months', dateRange: 'Date Range', startDate: 'Start Date', endDate: 'End Date' },
    loading: { loadMore: 'Loading more...', noMore: 'No more photos' },
    pagination: { showing: 'Showing {count} of {total} photos' },
    view: { grid: 'Grid', timeline: 'Timeline', waterfall: 'Waterfall' },
    timeline: { monthFormat: '{month}/{year}', photosUnit: 'photos' },
    tag: {
      all: 'All Tags', manager: 'Tag Manager', manage: 'Manage Tags', add: 'Add Tag', remove: 'Remove Tag',
      custom: 'Custom Tags', predefined: 'Predefined Tags', allTags: 'All Tags',
      addPlaceholder: 'Enter new tag...', noCustom: 'No custom tags',
      daily: 'Daily', medical: 'Medical', food: 'Food', travel: 'Travel', anniversary: 'Anniversary',
      weightRecord: 'Weight Record', expenseRecord: 'Expense Record', eventRecord: 'Event Record',
      rename: 'Rename', renameTag: 'Rename Tag', search: 'Search tags...', count: '({count})',
      done: 'Done', colorPicker: 'Pick Color', empty: 'No tags yet',
      confirmDelete: 'Delete tag "{name}"? This cannot be undone.', deleteSuccess: 'Tag deleted', renameSuccess: 'Tag renamed',
      manageTitle: 'Tag Manager', allTagsTitle: 'All Tags', customTagsTitle: 'Custom Tags',
    },
    card: { sourceManual: 'Manual', sourceRecord: 'Record' },
    batch: { selected: '{count} selected', favorite: 'Favorite', tag: 'Tag', delete: 'Delete' },
    empty: { noPhotos: 'No photos yet', uploadFirst: 'Upload your first photo' },
  },

  reminders: {
    title: 'Reminders', subtitle: '', action: { add: 'Add Reminder' },
    section: { pending: 'Pending', completed: 'Completed' },
    empty: { noPending: 'No pending reminders', noCompleted: 'No completed reminders' },
  },

  settings: {
    title: 'Settings', subtitle: 'Manage app settings and pet info',
    event: { changedSetting: 'Changed setting: {field}' },
    field: { weightUnit: 'Weight Unit', dateFormat: 'Date Format', mediaSettings: 'Media Settings', avatar: 'Avatar', video: 'Video' },
    value: { updated: 'Updated' },
    section: {
      general: 'General', media: 'Media', petManagement: 'Pet Management',
      account: 'Account', appearance: 'Appearance', theme: 'Theme', language: 'Language',
      ai: 'AI Settings', data: 'Data Management',
    },
    weightUnit: { kg: 'Kilograms (kg)', g: 'Grams (g)', lb: 'Pounds (lb)' },
    media: {
      description: 'Configure upload limits for avatars, covers, record photos, and albums',
      maxAvatarSize: 'Max Avatar Size (MB)', maxCoverSize: 'Max Cover Size (MB)',
      maxRecordPhotoSize: 'Max Record Photo Size (MB)', maxAlbumSize: 'Max Album Size (MB)',
      maxVideoSize: 'Max Video Size (MB)', allowVideo: 'Allow Video Upload',
      hint: {
        photo: 'Avatar/Cover/Record photo: Default max 5MB',
        video: 'Video: Default max 50MB, supports MP4/WebM formats',
      },
    },
    theme: { light: 'Light', dark: 'Dark', system: 'System' },
    language: { zhCN: '简体中文', en: 'English' },
    action: { addPet: 'Add Pet', addFirstPet: 'Add Your First Pet', logout: 'Log Out' },
    pet: { defaultName: 'New Pet' },
    empty: { noPets: 'No pets yet' },
    modal: { deletePetConfirm: 'Delete {name}? This action cannot be undone.' },
    success: { completeProfile: 'Please complete pet info on the Profile page', loggedOut: 'Logged out' },

    // AI Settings
    ai: {
      description: 'Configure AI provider for pet health analysis and smart suggestions',
      provider: 'AI Provider',
      apiKey: 'API Key',
      apiKeyPlaceholder: 'Enter API Key',
      model: 'Model',
      testConnection: 'Test Connection',
      testSuccess: 'Connection successful',
      testFailed: 'Connection failed',
    },

    // Data Management
    data: {
      export: 'Export Data', exportDesc: 'Export all pet data and settings as JSON file',
      exportBtn: 'Export', exportSuccess: 'Data exported successfully',
      import: 'Import Data', importDesc: 'Import pet data and settings from JSON file',
      importBtn: 'Import', importSuccess: 'Data imported successfully', importError: 'Import failed, invalid file format',
      importConfirm: 'Confirm Import', importWarning: 'Import will overwrite current settings. Continue?',
      clear: 'Clear Data', clearDesc: 'Clear all local data. This cannot be undone.',
      clearBtn: 'Clear', clearSuccess: 'Data cleared',
      clearConfirm: 'Confirm Clear', clearWarning: 'Are you sure you want to clear all data? This cannot be undone!',
    },
  },

  record: {
    title: {
      edit: 'Edit Record', addWeight: 'Record Weight', addExpense: 'Record Expense', addEvent: 'Record Event',
    },
    tab: { weight: 'Weight', expense: 'Expense', event: 'Event' },
    category: {
      food: 'Food', medical: 'Medical', grooming: 'Grooming', toys: 'Toys',
      supplies: 'Supplies', other: 'Other',
    },
    eventType: {
      vaccination: 'Vaccination', checkup: 'Checkup', deworming: 'Deworming',
      illness: 'Illness', surgery: 'Surgery', other: 'Other',
    },
    section: { category: 'Category', eventType: 'Event Type', recordInfo: 'Record Info', taskMode: 'Task Mode' },
    field: { dateTime: 'Date & Time', notes: 'Notes', images: 'Images', name: 'Name', icon: 'Icon', recurrence: 'Recurrence', interval: 'Interval', reminderTime: 'Reminder', taskDescription: 'Task Description' },
    placeholder: { optional: 'Optional', enterName: 'Enter name', selectRecurrence: 'Select recurrence', intervalPlaceholder: 'Every N', reminderPlaceholder: 'Select reminder time' },
    hint: {
      recordWeight: 'Record current pet weight', enterAmount: 'Enter amount',
      limits: 'Max {max} files, images {photoSize} MB, videos {videoSize} MB',
    },
    unit: { kilogram: 'Kilogram', gram: 'Gram' },
    action: { custom: 'Custom', switchToTask: 'Switch to Recurring Task', switchToEvent: 'Switch to One-time Event' },
    task: {
      none: 'No repeat', daily: 'Daily', weekly: 'Weekly', monthly: 'Monthly', yearly: 'Yearly',
      enabled: 'Recurring task enabled', disabled: 'One-time event mode',
      intervalHint: 'Every {interval} {unit}', intervalPrefix: 'Every',
      unitDaily: 'day', unitWeekly: 'week', unitMonthly: 'month', unitYearly: 'year',
      toggleCheckinTask: 'Recurring',
      today: 'Due today', overdue: '{days} days overdue', upcoming: 'Due in {days} days',
    },
    warning: {
      enterCategoryName: 'Enter category name', selectDateTime: 'Select date & time',
      invalidWeight: 'Enter a valid weight', invalidAmount: 'Enter a valid amount',
      selectCategory: 'Select expense category', selectEventType: 'Select event type',
      selectRecurrence: 'Please select recurrence',
    },
    success: { updated: 'Record updated', saved: 'Record saved' },
    error: { saveFailed: 'Save failed' },
    modal: { addCustomCategory: 'Add Custom Category', addCustomEventType: 'Add Custom Event Type' },
  },

  imageUpload: {
    warning: {
      maxFiles: 'Max {max} files', videoNotAllowed: 'Video upload not allowed with current settings',
      videoTooLarge: 'Video cannot exceed {max}MB', unsupportedFileType: 'Only image or video files supported',
      imageTooLarge: 'Image cannot exceed {max}MB',
    },
    modal: { deleteConfirm: 'Delete this file?' },
    label: { video: 'Video' },
    hint: { limits: 'Max {max} files, images {photoSize} MB, videos {videoSize} MB' },
  },

  database: {
    title: 'Data Storage',
    category: {
      weightRecords: 'Weight Records', expenseRecords: 'Expense Records', eventRecords: 'Event Records',
      photosVideos: 'Photos/Videos', reminders: 'Reminders', petProfile: 'Pet Profile',
      profileDetails: 'Profile Details', systemSettings: 'System Settings', petConfig: 'Pet Config',
      otherData: 'Other Data',
    },
  },

  pet: {
    type: {
      cat: 'Cat', dog: 'Dog', bird: 'Bird', fish: 'Fish',
      rabbit: 'Rabbit', hamster: 'Hamster', other: 'Other',
    },
    error: { fetchFailed: 'Failed to fetch pet list' },
  },

  petEdit: {
    title: { add: 'Add Pet', edit: 'Edit Pet' },
    field: {
      name: 'Pet Name', type: 'Pet Type', species: 'Breed',
      gender: 'Gender', birthDate: 'Birthday', notes: 'Notes',
    },
    placeholder: {
      name: 'Enter pet name', selectType: 'Select pet type', enterType: 'Enter pet type',
      selectSpecies: 'Select breed', enterSpecies: 'Enter breed, e.g. British Shorthair',
      selectBirthDate: 'Select birthday', notes: 'Record any special info',
    },
    action: { preset: 'Choose Preset', custom: 'Custom' },
    warning: { nameRequired: 'Please enter a pet name' },
    error: { selectType: 'Please select or enter a pet type' },
    success: { added: 'Pet added successfully', updated: 'Pet info updated' },
  },

  avatar: {
    error: { imageOnly: 'Only image files allowed', imageTooLarge: 'Image cannot exceed 5MB' },
    action: { changeCover: 'Change Cover', changeAvatar: 'Change Avatar', reselect: 'Reselect' },
    crop: {
      title: 'Adjust Image', hint: 'Drag to reposition or scroll to zoom',
      horizontal: 'Horizontal', vertical: 'Vertical', zoom: 'Zoom',
    },
  },

  auth: {
    subtitle: 'Pet Growth Tracking & Smart Analysis Platform',
    tab: { login: 'Log In', register: 'Sign Up' },
    placeholder: { nickname: 'Nickname', email: 'Email', password: 'Password', confirmPassword: 'Confirm Password' },
    action: { login: 'Log In', register: 'Sign Up' },
    error: { passwordMismatch: 'Passwords do not match' },
    success: { login: 'Logged in', register: 'Account created' },
  },

  zodiac: {
    capricorn: 'Capricorn', aquarius: 'Aquarius', pisces: 'Pisces', aries: 'Aries',
    taurus: 'Taurus', gemini: 'Gemini', cancer: 'Cancer', leo: 'Leo',
    virgo: 'Virgo', libra: 'Libra', scorpio: 'Scorpio', sagittarius: 'Sagittarius',
  },

  mock: {
    species: {
      britishShorthair: 'British Shorthair', goldenRetriever: 'Golden Retriever', ragdoll: 'Ragdoll',
    },
  },
}
