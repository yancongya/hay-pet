/**
 * 集中 Mock 数据 - 用于演示模式和开发测试
 * 
 * 所有 Mock 数据按宠物 ID 组织，切换宠物时自动显示对应数据
 * 聚焦鹦鹉宠物管理
 */

// ==================== 常量 ====================

// 花费分类（鹦鹉专用 + 通用）
export const EXPENSE_CATEGORIES = [
  // 鹦鹉专用
  { value: 'cage', label: '笼子/鸟舍', color: '#8b5cf6', icon: 'Home' },
  { value: 'perch', label: '栖杠', color: '#6366f1', icon: 'TreePine' },
  { value: 'bird_food', label: '鸟粮', color: '#f59e0b', icon: 'Wheat' },
  { value: 'supplement', label: '营养品', color: '#10b981', icon: 'Pill' },
  { value: 'wing_clipping', label: '剪羽服务', color: '#ec4899', icon: 'Scissors' },
  // 通用
  { value: 'medical', label: '医疗', color: '#ef4444', icon: 'Stethoscope' },
  { value: 'toy', label: '玩具', color: '#f59e0b', icon: 'ToyBrick' },
  { value: 'supplies', label: '日用品', color: '#06b6d4', icon: 'Package' },
  { value: 'other', label: '其他', color: '#6b7280', icon: 'MoreHorizontal' },
]

// 事件类型（鹦鹉专用 + 通用）
export const EVENT_TYPES = [
  // 鹦鹉专用
  { value: 'wing_clipping', label: '剪羽', color: '#ec4899', icon: 'Scissors' },
  { value: 'bathing', label: '洗澡', color: '#06b6d4', icon: 'Droplets' },
  { value: 'nail_trimming', label: '修甲', color: '#8b5cf6', icon: 'Hand' },
  { value: 'beak_care', label: '喙部护理', color: '#f59e0b', icon: 'Smile' },
  { value: 'feather_care', label: '羽毛护理', color: '#10b981', icon: 'Feather' },
  // 通用
  { value: 'checkup', label: '体检', color: '#409EFF', icon: 'Stethoscope' },
  { value: 'deworming', label: '驱虫', color: '#E6A23C', icon: 'Bug' },
  { value: 'illness', label: '疾病就诊', color: '#F56C6C', icon: 'Hospital' },
  { value: 'medication', label: '用药记录', color: '#909399', icon: 'Pill' },
  { value: 'training', label: '训练', color: '#2196F3', icon: 'GraduationCap' },
  { value: 'profile_change', label: '档案修改', color: '#607D8B', icon: 'FileEdit' },
  { value: 'settings_change', label: '设置变更', color: '#78909C', icon: 'Settings' },
  { value: 'other', label: '其他', color: '#607D8B', icon: 'MoreHorizontal' },
]

// ==================== 宠物数据 ====================

export const MOCK_PETS = [
  {
    id: 'pet-001',
    name: '小绿',
    type: 'parrot',
    species: 'budgerigar',
    color: 'green',
    birth_date: '2024-03-15',
    contract_date: '2024-04-01',
    gender: 'male' as const,
    band_number: 'CN-2024-001',
    birthplace: '北京',
    breeder: '张氏鸟舍',
    avatar_url: '/defaults/bird-avatar-green.svg',
    cover_url: 'https://picsum.photos/seed/budgerigar-cover/800/400',
    notes: '活泼好动，会说几句话',
    created_at: '2024-04-01T00:00:00Z',
    updated_at: '2024-04-15T10:30:00Z',
  },
  {
    id: 'pet-002',
    name: '彩虹',
    type: 'parrot',
    species: 'sun_conure',
    color: 'pineapple',
    birth_date: '2023-06-20',
    contract_date: '2023-08-15',
    gender: 'female' as const,
    band_number: 'CN-2023-058',
    birthplace: '上海',
    breeder: '阳光鹦鹉坊',
    avatar_url: '/defaults/bird-avatar-sun.svg',
    cover_url: 'https://picsum.photos/seed/sunconure-cover/800/400',
    notes: '颜色很漂亮，喜欢叫',
    created_at: '2023-08-15T00:00:00Z',
    updated_at: '2023-09-01T08:15:00Z',
  },
  {
    id: 'pet-003',
    name: '灰灰',
    type: 'parrot',
    species: 'african_grey',
    color: 'normalGrey',
    birth_date: '2022-01-10',
    contract_date: '2022-03-01',
    gender: 'male' as const,
    band_number: 'CN-2022-123',
    birthplace: '广州',
    breeder: '百鸟园',
    avatar_url: '/defaults/bird-avatar-grey.svg',
    cover_url: 'https://picsum.photos/seed/africangrey-cover/800/400',
    notes: '智商很高，会说很多话',
    created_at: '2022-03-01T00:00:00Z',
    updated_at: '2022-04-10T14:20:00Z',
  },
]

// ==================== 用户数据 ====================

export const MOCK_USER = {
  id: 'dev-user-001',
  email: 'demo@haypet.com',
  display_name: '演示用户',
}

// ==================== 体重记录（单位：克）====================

export const MOCK_WEIGHTS: Record<string, Array<{
  id: string
  weight: number
  date: string
  notes?: string
  images?: string[]
}>> = {
  'pet-001': [
    { id: 'w1', weight: 35, date: '2026-06-20T09:30:00', notes: '正常体重' },
    { id: 'w2', weight: 33, date: '2026-06-15T09:30:00', notes: '比上次轻了' },
    { id: 'w3', weight: 36, date: '2026-06-10T09:30:00' },
    { id: 'w4', weight: 34, date: '2026-06-05T09:30:00' },
    { id: 'w5', weight: 35, date: '2026-05-30T09:30:00' },
    { id: 'w6', weight: 32, date: '2026-05-25T09:30:00', notes: '有点轻' },
    { id: 'w7', weight: 34, date: '2026-05-20T09:30:00' },
    { id: 'w8', weight: 35, date: '2026-05-15T09:30:00' },
    { id: 'w9', weight: 36, date: '2026-05-10T09:30:00' },
    { id: 'w10', weight: 34, date: '2026-05-05T09:30:00' },
  ],
  'pet-002': [
    { id: 'w11', weight: 120, date: '2026-06-20T09:30:00', notes: '正常体重' },
    { id: 'w12', weight: 118, date: '2026-06-15T09:30:00' },
    { id: 'w13', weight: 122, date: '2026-06-10T09:30:00' },
    { id: 'w14', weight: 119, date: '2026-06-05T09:30:00' },
    { id: 'w15', weight: 121, date: '2026-05-30T09:30:00' },
    { id: 'w16', weight: 117, date: '2026-05-25T09:30:00', notes: '有点轻' },
    { id: 'w17', weight: 120, date: '2026-05-20T09:30:00' },
    { id: 'w18', weight: 123, date: '2026-05-15T09:30:00' },
  ],
  'pet-003': [
    { id: 'w19', weight: 450, date: '2026-06-20T09:30:00', notes: '正常体重' },
    { id: 'w20', weight: 445, date: '2026-06-15T09:30:00' },
    { id: 'w21', weight: 455, date: '2026-06-10T09:30:00' },
    { id: 'w22', weight: 448, date: '2026-06-05T09:30:00' },
    { id: 'w23', weight: 452, date: '2026-05-30T09:30:00' },
    { id: 'w24', weight: 440, date: '2026-05-25T09:30:00', notes: '有点轻' },
    { id: 'w25', weight: 450, date: '2026-05-20T09:30:00' },
    { id: 'w26', weight: 458, date: '2026-05-15T09:30:00' },
    { id: 'w27', weight: 445, date: '2026-05-10T09:30:00' },
    { id: 'w28', weight: 450, date: '2026-05-05T09:30:00' },
  ],
}

// ==================== 花费记录 ====================

export const MOCK_EXPENSES: Record<string, Array<{
  id: string
  amount: number
  category: string
  date: string
  description?: string
  images?: string[]
}>> = {
  'pet-001': [
    { id: 'e1', amount: 50, category: 'bird_food', date: '2026-06-18T10:00:00', description: '进口鸟粮' },
    { id: 'e2', amount: 120, category: 'cage', date: '2026-06-15T14:30:00', description: '新笼子' },
    { id: 'e3', amount: 30, category: 'toy', date: '2026-06-10T09:00:00', description: '秋千玩具' },
    { id: 'e4', amount: 80, category: 'medical', date: '2026-06-05T11:00:00', description: '体检费用' },
    { id: 'e5', amount: 25, category: 'supplement', date: '2026-05-28T10:00:00', description: '钙粉' },
    { id: 'e6', amount: 45, category: 'bird_food', date: '2026-05-20T10:00:00', description: '混合鸟粮' },
    { id: 'e7', amount: 150, category: 'cage', date: '2026-05-15T14:30:00', description: '栖杠' },
  ],
  'pet-002': [
    { id: 'e8', amount: 80, category: 'bird_food', date: '2026-06-18T10:00:00', description: '中型鹦鹉粮' },
    { id: 'e9', amount: 200, category: 'cage', date: '2026-06-15T14:30:00', description: '大笼子' },
    { id: 'e10', amount: 50, category: 'toy', date: '2026-06-10T09:00:00', description: '铃铛玩具' },
    { id: 'e11', amount: 150, category: 'medical', date: '2026-06-05T11:00:00', description: '体检费用' },
    { id: 'e12', amount: 40, category: 'supplement', date: '2026-05-28T10:00:00', description: '维生素' },
  ],
  'pet-003': [
    { id: 'e13', amount: 150, category: 'bird_food', date: '2026-06-18T10:00:00', description: '大型鹦鹉粮' },
    { id: 'e14', amount: 500, category: 'cage', date: '2026-06-15T14:30:00', description: '大型鸟舍' },
    { id: 'e15', amount: 100, category: 'toy', date: '2026-06-10T09:00:00', description: '木制玩具' },
    { id: 'e16', amount: 300, category: 'medical', date: '2026-06-05T11:00:00', description: '年度体检' },
    { id: 'e17', amount: 80, category: 'supplement', date: '2026-05-28T10:00:00', description: '钙块' },
    { id: 'e18', amount: 120, category: 'bird_food', date: '2026-05-20T10:00:00', description: '坚果混合' },
  ],
}

// ==================== 事件记录 ====================

export const MOCK_EVENTS: Record<string, Array<{
  id: string
  record_type: string
  description: string
  date: string
  notes?: string
  images?: string[]
  event_category?: string
  recurrence_type?: string
  recurrence_interval?: number
  total_checkins?: number
  missed_count?: number
  streak?: number
  next_due_date?: string
  last_checkin_date?: string
  parent_task_id?: string
  checkin_date?: string
}>> = {
  'pet-001': [
    { id: 'ev1', record_type: 'checkup', description: '年度体检', date: '2026-06-15T10:00:00', notes: '一切正常' },
    { id: 'ev2', record_type: 'wing_clipping', description: '剪羽', date: '2026-06-10T14:00:00', notes: '修剪了飞羽' },
    { id: 'ev3', record_type: 'bathing', description: '洗澡', date: '2026-06-05T09:00:00' },
    { id: 'ev4', record_type: 'deworming', description: '驱虫', date: '2026-05-28T10:00:00' },
    { id: 'ev5', record_type: 'nail_trimming', description: '修甲', date: '2026-05-20T14:00:00' },
    { id: 'ev6', record_type: 'profile_change', description: '档案修改', date: '2026-05-15T10:00:00', notes: '修改了备注' },
    // 打卡任务
    { id: 'ct1', record_type: 'bathing', description: '每周洗澡', date: '2026-04-01T00:00:00', event_category: 'checkin_task', recurrence_type: 'weekly', recurrence_interval: 1, total_checkins: 12, missed_count: 1, streak: 5, next_due_date: '2026-06-28', last_checkin_date: '2026-06-25' },
    { id: 'ct2', record_type: 'nail_trimming', description: '每月修甲', date: '2026-03-01T00:00:00', event_category: 'checkin_task', recurrence_type: 'monthly', recurrence_interval: 1, total_checkins: 3, missed_count: 0, streak: 3, next_due_date: '2026-07-01', last_checkin_date: '2026-06-01' },
    // 打卡记录
    { id: 'cr1', record_type: 'bathing', description: '每周洗澡 - 第12次打卡', date: '2026-06-25T18:30:00', event_category: 'checkin_record', parent_task_id: 'ct1', checkin_date: '2026-06-25' },
    { id: 'cr2', record_type: 'bathing', description: '每周洗澡 - 第11次打卡', date: '2026-06-18T19:00:00', event_category: 'checkin_record', parent_task_id: 'ct1', checkin_date: '2026-06-18' },
  ],
  'pet-002': [
    { id: 'ev7', record_type: 'checkup', description: '年度体检', date: '2026-06-15T10:00:00', notes: '健康状况良好' },
    { id: 'ev8', record_type: 'bathing', description: '洗澡', date: '2026-06-10T09:00:00' },
    { id: 'ev9', record_type: 'feather_care', description: '羽毛护理', date: '2026-06-05T14:00:00' },
    { id: 'ev10', record_type: 'deworming', description: '驱虫', date: '2026-05-28T10:00:00' },
  ],
  'pet-003': [
    { id: 'ev11', record_type: 'checkup', description: '年度体检', date: '2026-06-15T10:00:00', notes: '需要关注体重' },
    { id: 'ev12', record_type: 'beak_care', description: '喙部护理', date: '2026-06-10T14:00:00' },
    { id: 'ev13', record_type: 'wing_clipping', description: '剪羽', date: '2026-06-05T10:00:00' },
    { id: 'ev14', record_type: 'bathing', description: '洗澡', date: '2026-05-28T09:00:00' },
    { id: 'ev15', record_type: 'training', description: '说话训练', date: '2026-05-20T15:00:00', notes: '学会了新词' },
  ],
}

// ==================== 照片数据 ====================

export const MOCK_PHOTOS: Record<string, Array<{
  id: string
  name: string
  url: string
  type: 'image' | 'video'
  created_at: string
  source: 'manual' | 'record'
  record_id?: string
  record_type?: string
  category: string
  tags: string[]
  is_favorite: boolean
  taken_at?: string
}>> = {
  'pet-001': [
    { id: 'p1', name: '小绿刚到家', url: 'https://picsum.photos/seed/parrot1/400/300', type: 'image', created_at: '2024-04-01T09:00:00Z', source: 'manual', category: 'daily', tags: ['日常', '纪念日'], is_favorite: true, taken_at: '2024-04-01T08:55:00Z' },
    { id: 'p2', name: '小绿晒太阳', url: 'https://picsum.photos/seed/parrot2/400/300', type: 'image', created_at: '2024-04-10T13:00:00Z', source: 'manual', category: 'daily', tags: ['日常'], is_favorite: false },
    { id: 'p3', name: '体检记录', url: 'https://picsum.photos/seed/parrot3/400/300', type: 'image', created_at: '2026-06-15T10:00:00Z', source: 'record', record_id: 'ev1', record_type: 'event', category: 'medical', tags: ['事件记录', '医疗', '体检'], is_favorite: false },
  ],
  'pet-002': [
    { id: 'p4', name: '彩虹的漂亮羽毛', url: 'https://picsum.photos/seed/conure1/400/300', type: 'image', created_at: '2023-08-20T09:00:00Z', source: 'manual', category: 'daily', tags: ['日常', '纪念日'], is_favorite: true, taken_at: '2023-08-20T08:55:00Z' },
    { id: 'p5', name: '彩虹玩耍', url: 'https://picsum.photos/seed/conure2/400/300', type: 'image', created_at: '2023-09-01T13:00:00Z', source: 'manual', category: 'daily', tags: ['日常'], is_favorite: false },
  ],
  'pet-003': [
    { id: 'p6', name: '灰灰说话', url: 'https://picsum.photos/seed/grey1/400/300', type: 'image', created_at: '2022-03-10T09:00:00Z', source: 'manual', category: 'daily', tags: ['日常', '说话'], is_favorite: true, taken_at: '2022-03-10T08:55:00Z' },
    { id: 'p7', name: '灰灰体检', url: 'https://picsum.photos/seed/grey2/400/300', type: 'image', created_at: '2026-06-15T10:00:00Z', source: 'record', record_id: 'ev11', record_type: 'event', category: 'medical', tags: ['事件记录', '医疗', '体检'], is_favorite: false },
  ],
}

// ==================== 宠物档案详细信息 ====================

export interface PetProfile {
  neutered: boolean | null
  allergies: string
  medical_history: string
  personality_tags: string[]
  habit_tags: string[]
  contract_date: string
}

export const MOCK_PET_PROFILES: Record<string, PetProfile> = {
  'pet-001': {
    neutered: null,
    allergies: '无已知过敏',
    medical_history: '健康状况良好',
    personality_tags: ['活泼', '聪明', '好奇', '爱叫'],
    habit_tags: ['喜欢唱歌', '会说你好', '怕生'],
    contract_date: '2024-04-01',
  },
  'pet-002': {
    neutered: null,
    allergies: '无已知过敏',
    medical_history: '健康状况良好',
    personality_tags: ['粘人', '活泼', '友好', '爱运动'],
    habit_tags: ['喜欢站在肩上', '爱洗澡', '会模仿声音'],
    contract_date: '2023-08-15',
  },
  'pet-003': {
    neutered: null,
    allergies: '无已知过敏',
    medical_history: '2023年做过一次体检，发现轻度缺钙，已补充钙质',
    personality_tags: ['聪明', '独立', '安静', '高智商'],
    habit_tags: ['会说很多话', '喜欢听音乐', '认主人'],
    contract_date: '2022-03-01',
  },
}

// ==================== 标签选项 ====================

export const PERSONALITY_TAGS = [
  '活泼', '安静', '粘人', '独立', '聪明', '好奇', '友好', '胆小',
  '勇敢', '调皮', '温柔', '高冷', '爱叫', '爱运动', '爱撒娇',
]

export const HABIT_TAGS = [
  '喜欢唱歌', '会说话', '喜欢洗澡', '怕生', '怕冷',
  '喜欢站在肩上', '爱咬东西', '会模仿声音', '喜欢听音乐', '认主人',
]

// ==================== 提醒数据 ====================

export const MOCK_REMINDERS: Record<string, Array<{
  id: string
  title: string
  due_date: string
  priority: 'low' | 'medium' | 'high'
  is_completed: boolean
  notes?: string
}>> = {
  'pet-001': [
    { id: 'r1', title: '驱虫', due_date: '2026-07-01', priority: 'high', is_completed: false, notes: '每月一次' },
    { id: 'r2', title: '体检', due_date: '2026-08-15', priority: 'medium', is_completed: false, notes: '年度体检' },
    { id: 'r3', title: '剪羽', due_date: '2026-07-15', priority: 'medium', is_completed: false },
  ],
  'pet-002': [
    { id: 'r4', title: '驱虫', due_date: '2026-07-01', priority: 'high', is_completed: false },
    { id: 'r5', title: '洗澡', due_date: '2026-06-30', priority: 'low', is_completed: false },
  ],
  'pet-003': [
    { id: 'r6', title: '体检', due_date: '2026-07-01', priority: 'high', is_completed: false, notes: '检查钙质水平' },
    { id: 'r7', title: '驱虫', due_date: '2026-07-15', priority: 'medium', is_completed: false },
  ],
}
