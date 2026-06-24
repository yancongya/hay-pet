/**
 * 集中 Mock 数据 - 用于演示模式和开发测试
 * 
 * 所有 Mock 数据按宠物 ID 组织，切换宠物时自动显示对应数据
 */

// ==================== 常量 ====================

// 花费分类
export const EXPENSE_CATEGORIES = [
  { value: 'food', label: '食物', color: '#f59e0b', icon: '🍖' },
  { value: 'medical', label: '医疗', color: '#ef4444', icon: '💊' },
  { value: 'grooming', label: '美容', color: '#ec4899', icon: '✂️' },
  { value: 'toys', label: '玩具', color: '#8b5cf6', icon: '🧸' },
  { value: 'supplies', label: '日用品', color: '#06b6d4', icon: '🧴' },
  { value: 'other', label: '其他', color: '#6b7280', icon: '📦' },
]

// 事件类型
export const EVENT_TYPES = [
  { value: 'vaccination', label: '疫苗接种', color: '#67C23A', icon: '💉' },
  { value: 'deworming', label: '驱虫', color: '#E6A23C', icon: '🐛' },
  { value: 'checkup', label: '体检', color: '#409EFF', icon: '🩺' },
  { value: 'illness', label: '疾病就诊', color: '#F56C6C', icon: '🏥' },
  { value: 'medication', label: '用药记录', color: '#909399', icon: '💊' },
  { value: 'allergy', label: '过敏记录', color: '#FF5722', icon: '🤧' },
  { value: 'surgery', label: '手术记录', color: '#9C27B0', icon: '🏥' },
  { value: 'grooming', label: '美容护理', color: '#E91E63', icon: '✂️' },
  { value: 'training', label: '训练', color: '#2196F3', icon: '🎯' },
  { value: 'other', label: '其他', color: '#607D8B', icon: '📋' },
]

// ==================== 宠物数据 ====================

export const MOCK_PETS = [
  {
    id: 'pet-001',
    name: '小白',
    type: 'cat',
    species: '英国短毛猫',
    birth_date: '2022-03-15',
    contract_date: '2022-05-01',
    gender: 'male' as const,
    avatar_url: '/defaults/cat-avatar.jpg',
    cover_url: '/defaults/cat-cover.jpg',
    notes: '很乖的蓝猫，喜欢睡觉',
    created_at: '2024-01-01T00:00:00Z',
    updated_at: '2024-01-15T10:30:00Z',
  },
  {
    id: 'pet-002',
    name: '旺财',
    type: 'dog',
    species: '金毛寻回犬',
    birth_date: '2021-08-20',
    contract_date: '2021-10-15',
    gender: 'male' as const,
    avatar_url: '/defaults/dog-avatar.jpg',
    cover_url: '/defaults/dog-cover.jpg',
    notes: '活泼好动，喜欢散步',
    created_at: '2024-01-01T00:00:00Z',
    updated_at: '2024-01-12T08:15:00Z',
  },
  {
    id: 'pet-003',
    name: '小花',
    type: 'cat',
    species: '布偶猫',
    birth_date: '2023-01-10',
    contract_date: '2023-03-01',
    gender: 'female' as const,
    avatar_url: '/defaults/cat-avatar.jpg',
    cover_url: '/defaults/cat-cover.jpg',
    notes: '粘人的小公主',
    created_at: '2024-01-01T00:00:00Z',
    updated_at: '2024-01-10T14:20:00Z',
  },
]

// ==================== 用户数据 ====================

export const MOCK_USER = {
  id: 'dev-user-001',
  email: 'demo@haypet.com',
  display_name: '演示用户',
}

// ==================== 体重记录 ====================

export const MOCK_WEIGHTS: Record<string, Array<{
  id: string
  weight: number
  date: string
  notes?: string
  images?: string[]
}>> = {
  'pet-001': [
    { id: 'w1', weight: 4.5, date: '2024-01-15T09:30:00', notes: '比上次重了', images: ['https://picsum.photos/seed/w1-1/400/300'] },
    { id: 'w2', weight: 4.3, date: '2024-01-10T10:00:00' },
    { id: 'w3', weight: 4.2, date: '2024-01-05T08:15:00' },
    { id: 'w4', weight: 4.1, date: '2023-12-28T09:00:00' },
    { id: 'w5', weight: 4.0, date: '2023-12-20T10:30:00' },
    { id: 'w6', weight: 3.9, date: '2023-12-15T08:45:00' },
    { id: 'w7', weight: 3.8, date: '2023-12-10T09:15:00' },
    { id: 'w8', weight: 3.7, date: '2023-12-01T10:00:00' },
  ],
  'pet-002': [
    { id: 'w1', weight: 28.5, date: '2024-01-15T08:00:00', notes: '需要减肥', images: ['https://picsum.photos/seed/w2-1/400/300'] },
    { id: 'w2', weight: 28.2, date: '2024-01-10T08:30:00' },
    { id: 'w3', weight: 27.8, date: '2024-01-05T09:00:00' },
    { id: 'w4', weight: 27.5, date: '2023-12-28T08:15:00' },
    { id: 'w5', weight: 27.2, date: '2023-12-20T09:00:00' },
  ],
  'pet-003': [
    { id: 'w1', weight: 3.8, date: '2024-01-15T10:00:00' },
    { id: 'w2', weight: 3.9, date: '2024-01-10T09:30:00', notes: '绝育后体重下降' },
    { id: 'w3', weight: 4.1, date: '2024-01-05T08:00:00' },
    { id: 'w4', weight: 4.0, date: '2023-12-28T09:00:00' },
  ],
}

// ==================== 健康事件 ====================

export const MOCK_EVENTS: Record<string, Array<{
  id: string
  date: string
  record_type: string
  description: string
  next_due_date?: string
  notes?: string
  images?: string[]
}>> = {
  'pet-001': [
    { id: 'e1', date: '2024-01-10T14:00:00', record_type: 'vaccination', description: '狂犬疫苗接种', next_due_date: '2025-01-10', notes: '在爱宠医院打的', images: ['https://picsum.photos/seed/e1-1/400/300'] },
    { id: 'e2', date: '2024-01-05T10:00:00', record_type: 'checkup', description: '年度体检，一切正常' },
    { id: 'e3', date: '2023-12-20T15:30:00', record_type: 'deworming', description: '体内驱虫', next_due_date: '2024-03-20' },
    { id: 'e4', date: '2023-11-15T11:00:00', record_type: 'deworming', description: '体外驱虫', next_due_date: '2024-02-15' },
  ],
  'pet-002': [
    { id: 'e1', date: '2024-01-12T09:00:00', record_type: 'vaccination', description: '细小病毒疫苗', images: ['https://picsum.photos/seed/e2-1/400/300'] },
    { id: 'e2', date: '2024-01-08T14:30:00', record_type: 'checkup', description: '洗牙，发现轻微牙结石' },
    { id: 'e3', date: '2023-12-25T10:00:00', record_type: 'illness', description: '轻微拉肚子，开了益生菌' },
    { id: 'e4', date: '2023-12-10T11:00:00', record_type: 'deworming', description: '体内外驱虫' },
    { id: 'e5', date: '2023-11-20T09:00:00', record_type: 'checkup', description: '常规体检' },
  ],
  'pet-003': [
    { id: 'e1', date: '2024-01-15T10:00:00', record_type: 'surgery', description: '绝育手术', next_due_date: '2024-01-30', notes: '手术很成功', images: ['https://picsum.photos/seed/e3-1/400/300', 'https://picsum.photos/seed/e3-2/400/300'] },
    { id: 'e2', date: '2024-01-05T09:00:00', record_type: 'checkup', description: '术前检查' },
  ],
}

// ==================== 花费记录 ====================

export const MOCK_EXPENSES: Record<string, Array<{
  id: string
  category: string
  amount: number
  date: string
  description?: string
  notes?: string
  images?: string[]
}>> = {
  'pet-001': [
    { id: 'x1', category: 'medical', amount: 280, date: '2024-01-10T14:30:00', description: '疫苗接种', notes: '狂犬疫苗+猫三联', images: ['https://picsum.photos/seed/x1-1/400/300'] },
    { id: 'x2', category: 'food', amount: 150, date: '2024-01-05T10:00:00', description: '猫粮' },
    { id: 'x3', category: 'grooming', amount: 80, date: '2023-12-28T15:00:00', description: '洗澡' },
    { id: 'x4', category: 'toys', amount: 45, date: '2023-12-20T11:00:00', description: '逗猫棒' },
    { id: 'x5', category: 'medical', amount: 120, date: '2023-12-15T09:00:00', description: '驱虫药' },
  ],
  'pet-002': [
    { id: 'x1', category: 'medical', amount: 500, date: '2024-01-12T10:00:00', description: '洗牙', notes: '全麻洗牙', images: ['https://picsum.photos/seed/x2-1/400/300'] },
    { id: 'x2', category: 'food', amount: 280, date: '2024-01-08T09:00:00', description: '狗粮' },
    { id: 'x3', category: 'grooming', amount: 120, date: '2024-01-05T14:00:00', description: '修毛' },
    { id: 'x4', category: 'toys', amount: 65, date: '2023-12-25T11:00:00', description: '飞盘' },
    { id: 'x5', category: 'medical', amount: 180, date: '2023-12-20T10:00:00', description: '益生菌' },
    { id: 'x6', category: 'supplies', amount: 95, date: '2023-12-15T09:30:00', description: '牵引绳' },
  ],
  'pet-003': [
    { id: 'x1', category: 'medical', amount: 800, date: '2024-01-15T10:30:00', description: '绝育手术', notes: '含术前检查+术后药物', images: ['https://picsum.photos/seed/x3-1/400/300'] },
    { id: 'x2', category: 'food', amount: 120, date: '2024-01-10T09:00:00', description: '猫粮' },
    { id: 'x3', category: 'medical', amount: 200, date: '2024-01-05T08:30:00', description: '术前检查' },
  ],
}

// ==================== 提醒事项 ====================

export const MOCK_REMINDERS: Record<string, Array<{
  id: string
  title: string
  notes?: string
  due_date: string
  priority: 'low' | 'medium' | 'high'
  is_completed: boolean
  category?: string
  repeat_type?: 'none' | 'daily' | 'weekly' | 'monthly' | 'yearly'
}>> = {
  'pet-001': [
    { id: 'r1', title: '驱虫', notes: '体内驱虫', due_date: '2024-01-20', priority: 'high', is_completed: false, category: 'medical', repeat_type: 'monthly' },
    { id: 'r2', title: '洗澡', due_date: '2024-01-25', priority: 'medium', is_completed: false, category: 'grooming' },
    { id: 'r3', title: '剪指甲', due_date: '2024-01-30', priority: 'low', is_completed: false, category: 'grooming' },
    { id: 'r4', title: '打疫苗', due_date: '2024-01-10', priority: 'high', is_completed: true, category: 'medical' },
  ],
  'pet-002': [
    { id: 'r1', title: '打疫苗', notes: '细小病毒疫苗加强', due_date: '2024-01-22', priority: 'high', is_completed: false, category: 'medical' },
    { id: 'r2', title: '修毛', due_date: '2024-01-28', priority: 'low', is_completed: false, category: 'grooming' },
    { id: 'r3', title: '体检', due_date: '2024-02-15', priority: 'medium', is_completed: false, category: 'medical' },
  ],
  'pet-003': [
    { id: 'r1', title: '复查', notes: '绝育手术后复查', due_date: '2024-01-30', priority: 'high', is_completed: false, category: 'medical' },
    { id: 'r2', title: '拆线', due_date: '2024-01-25', priority: 'high', is_completed: false, category: 'medical' },
  ],
}

// ==================== 照片 ====================

export const MOCK_PHOTOS: Record<string, Array<{
  id: string
  name: string
  url: string
  type: 'image' | 'video'
  created_at: string
  source: 'manual' | 'record'
  record_id?: string
  record_type?: 'weight' | 'expense' | 'event'
  category?: string
}>> = {
  'pet-001': [
    { id: 'p1', name: '小白睡觉', url: 'https://picsum.photos/seed/cat1/400/300', type: 'image', created_at: '2024-01-15T10:00:00Z', source: 'manual', category: 'daily' },
    { id: 'p2', name: '小白玩耍', url: 'https://picsum.photos/seed/cat2/400/300', type: 'image', created_at: '2024-01-10T14:30:00Z', source: 'manual', category: 'daily' },
    { id: 'p3', name: '小白吃饭', url: 'https://picsum.photos/seed/cat3/400/300', type: 'image', created_at: '2024-01-05T08:15:00Z', source: 'manual', category: 'daily' },
    // 来自记录的照片
    { id: 'p4', name: '疫苗接种', url: 'https://picsum.photos/seed/w1-1/400/300', type: 'image', created_at: '2024-01-15T09:30:00Z', source: 'record', record_id: 'w1', record_type: 'weight', category: 'medical' },
    { id: 'p5', name: '疫苗接种记录', url: 'https://picsum.photos/seed/e1-1/400/300', type: 'image', created_at: '2024-01-10T14:00:00Z', source: 'record', record_id: 'e1', record_type: 'event', category: 'medical' },
  ],
  'pet-002': [
    { id: 'p1', name: '旺财散步', url: 'https://picsum.photos/seed/dog1/400/300', type: 'image', created_at: '2024-01-12T16:00:00Z', source: 'manual', category: 'daily' },
    { id: 'p2', name: '旺财洗澡', url: 'https://picsum.photos/seed/dog2/400/300', type: 'image', created_at: '2024-01-08T11:00:00Z', source: 'manual', category: 'daily' },
    { id: 'p3', name: '旺财玩飞盘', url: 'https://picsum.photos/seed/dog3/400/300', type: 'image', created_at: '2024-01-05T15:30:00Z', source: 'manual', category: 'daily' },
    { id: 'p4', name: '旺财睡觉', url: 'https://picsum.photos/seed/dog4/400/300', type: 'image', created_at: '2023-12-28T20:00:00Z', source: 'manual', category: 'daily' },
    { id: 'p5', name: '洗牙记录', url: 'https://picsum.photos/seed/x2-1/400/300', type: 'image', created_at: '2024-01-12T10:00:00Z', source: 'record', record_id: 'x1', record_type: 'expense', category: 'medical' },
  ],
  'pet-003': [
    { id: 'p1', name: '小花刚到家', url: 'https://picsum.photos/seed/kitten1/400/300', type: 'image', created_at: '2024-01-15T09:00:00Z', source: 'manual', category: 'daily' },
    { id: 'p2', name: '小花晒太阳', url: 'https://picsum.photos/seed/kitten2/400/300', type: 'image', created_at: '2024-01-10T13:00:00Z', source: 'manual', category: 'daily' },
    { id: 'p3', name: '绝育手术', url: 'https://picsum.photos/seed/e3-1/400/300', type: 'image', created_at: '2024-01-15T10:00:00Z', source: 'record', record_id: 'e1', record_type: 'event', category: 'medical' },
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
    neutered: true,
    allergies: '无已知过敏',
    medical_history: '2023年12月做过绝育手术，恢复良好',
    personality_tags: ['粘人', '安静', '爱睡觉', '胆小'],
    habit_tags: ['喜欢晒太阳', '怕生', '会抓沙发'],
    contract_date: '2022-03-20',
  },
  'pet-002': {
    neutered: false,
    allergies: '对鸡肉过敏',
    medical_history: '2023年12月轻微拉肚子，已治愈',
    personality_tags: ['活泼', '友好', '爱运动', '聪明'],
    habit_tags: ['喜欢散步', '爱捡球', '会握手'],
    contract_date: '2021-09-01',
  },
  'pet-003': {
    neutered: true,
    allergies: '无已知过敏',
    medical_history: '2024年1月刚做绝育手术',
    personality_tags: ['粘人', '温柔', '爱撒娇'],
    habit_tags: ['喜欢蹭人', '怕冷', '爱钻被窝'],
    contract_date: '2023-01-15',
  },
}

// ==================== 标签选项 ====================

export const PERSONALITY_TAGS = [
  '粘人', '独立', '活泼', '安静', '友好', '胆小', '勇敢', '聪明',
  '调皮', '温柔', '高冷', '爱运动', '爱撒娇', '忠诚', '好奇',
]

export const HABIT_TAGS = [
  '喜欢晒太阳', '喜欢散步', '爱捡球', '会握手', '怕生', '怕冷',
  '爱钻被窝', '喜欢蹭人', '会抓沙发', '爱叫', '不叫', '定点上厕所',
]
