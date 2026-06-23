/**
 * 集中 Mock 数据 - 用于演示模式和开发测试
 * 
 * 所有 Mock 数据按宠物 ID 组织，切换宠物时自动显示对应数据
 */

// 宠物数据
export const MOCK_PETS = [
  {
    id: 'pet-001',
    name: '小白',
    type: 'cat',
    species: '英国短毛猫',
    birth_date: '2022-03-15',
    gender: 'male' as const,
    avatar_url: '',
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
    gender: 'male' as const,
    avatar_url: '',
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
    gender: 'female' as const,
    avatar_url: '',
    notes: '粘人的小公主',
    created_at: '2024-01-01T00:00:00Z',
    updated_at: '2024-01-10T14:20:00Z',
  },
]

// 用户数据
export const MOCK_USER = {
  id: 'dev-user-001',
  email: 'demo@haypet.com',
  display_name: '演示用户',
}

// 体重记录 (按宠物 ID)
export const MOCK_WEIGHTS: Record<string, Array<{
  id: string
  weight: number
  date: string
  notes?: string
}>> = {
  'pet-001': [
    { id: 'w1', weight: 4.5, date: '2024-01-15', notes: '比上次重了' },
    { id: 'w2', weight: 4.3, date: '2024-01-10' },
    { id: 'w3', weight: 4.2, date: '2024-01-05' },
    { id: 'w4', weight: 4.1, date: '2023-12-28' },
    { id: 'w5', weight: 4.0, date: '2023-12-20' },
    { id: 'w6', weight: 3.9, date: '2023-12-15' },
    { id: 'w7', weight: 3.8, date: '2023-12-10' },
    { id: 'w8', weight: 3.7, date: '2023-12-01' },
  ],
  'pet-002': [
    { id: 'w1', weight: 28.5, date: '2024-01-15', notes: '需要减肥' },
    { id: 'w2', weight: 28.2, date: '2024-01-10' },
    { id: 'w3', weight: 27.8, date: '2024-01-05' },
    { id: 'w4', weight: 27.5, date: '2023-12-28' },
    { id: 'w5', weight: 27.2, date: '2023-12-20' },
  ],
  'pet-003': [
    { id: 'w1', weight: 3.8, date: '2024-01-15' },
    { id: 'w2', weight: 3.9, date: '2024-01-10', notes: '绝育后体重下降' },
    { id: 'w3', weight: 4.1, date: '2024-01-05' },
    { id: 'w4', weight: 4.0, date: '2023-12-28' },
  ],
}

// 健康事件 (按宠物 ID)
export const MOCK_EVENTS: Record<string, Array<{
  id: string
  date: string
  record_type: string
  description: string
  next_due_date?: string
}>> = {
  'pet-001': [
    { id: 'e1', date: '2024-01-10', record_type: 'vaccination', description: '狂犬疫苗接种', next_due_date: '2025-01-10' },
    { id: 'e2', date: '2024-01-05', record_type: 'checkup', description: '年度体检，一切正常' },
    { id: 'e3', date: '2023-12-20', record_type: 'deworming', description: '体内驱虫', next_due_date: '2024-03-20' },
    { id: 'e4', date: '2023-11-15', record_type: 'deworming', description: '体外驱虫', next_due_date: '2024-02-15' },
  ],
  'pet-002': [
    { id: 'e1', date: '2024-01-12', record_type: 'vaccination', description: '细小病毒疫苗' },
    { id: 'e2', date: '2024-01-08', record_type: 'checkup', description: '洗牙，发现轻微牙结石' },
    { id: 'e3', date: '2023-12-25', record_type: 'illness', description: '轻微拉肚子，开了益生菌' },
    { id: 'e4', date: '2023-12-10', record_type: 'deworming', description: '体内外驱虫' },
    { id: 'e5', date: '2023-11-20', record_type: 'checkup', description: '常规体检' },
  ],
  'pet-003': [
    { id: 'e1', date: '2024-01-15', record_type: 'surgery', description: '绝育手术', next_due_date: '2024-01-30' },
    { id: 'e2', date: '2024-01-05', record_type: 'checkup', description: '术前检查' },
  ],
}

// 事件类型
export const MOCK_RECORD_TYPES = [
  { id: 't1', value: 'vaccination', label: '疫苗接种', color: '#67C23A', is_system: true },
  { id: 't2', value: 'deworming', label: '驱虫', color: '#E6A23C', is_system: true },
  { id: 't3', value: 'checkup', label: '体检', color: '#409EFF', is_system: true },
  { id: 't4', value: 'illness', label: '疾病就诊', color: '#F56C6C', is_system: true },
  { id: 't5', value: 'medication', label: '用药记录', color: '#909399', is_system: true },
  { id: 't6', value: 'allergy', label: '过敏记录', color: '#FF5722', is_system: true },
  { id: 't7', value: 'surgery', label: '手术记录', color: '#9C27B0', is_system: true },
  { id: 't8', value: 'other', label: '其他', color: '#607D8B', is_system: true },
]

// 花费记录 (按宠物 ID)
export const MOCK_EXPENSES: Record<string, Array<{
  id: string
  category: string
  amount: number
  date: string
  description?: string
}>> = {
  'pet-001': [
    { id: 'x1', category: '医疗', amount: 280, date: '2024-01-10', description: '疫苗接种' },
    { id: 'x2', category: '食物', amount: 150, date: '2024-01-05', description: '猫粮' },
    { id: 'x3', category: '美容', amount: 80, date: '2023-12-28', description: '洗澡' },
    { id: 'x4', category: '玩具', amount: 45, date: '2023-12-20', description: '逗猫棒' },
    { id: 'x5', category: '医疗', amount: 120, date: '2023-12-15', description: '驱虫药' },
  ],
  'pet-002': [
    { id: 'x1', category: '医疗', amount: 500, date: '2024-01-12', description: '洗牙' },
    { id: 'x2', category: '食物', amount: 280, date: '2024-01-08', description: '狗粮' },
    { id: 'x3', category: '美容', amount: 120, date: '2024-01-05', description: '修毛' },
    { id: 'x4', category: '玩具', amount: 65, date: '2023-12-25', description: '飞盘' },
    { id: 'x5', category: '医疗', amount: 180, date: '2023-12-20', description: '益生菌' },
    { id: 'x6', category: '日用品', amount: 95, date: '2023-12-15', description: '牵引绳' },
  ],
  'pet-003': [
    { id: 'x1', category: '医疗', amount: 800, date: '2024-01-15', description: '绝育手术' },
    { id: 'x2', category: '食物', amount: 120, date: '2024-01-10', description: '猫粮' },
    { id: 'x3', category: '医疗', amount: 200, date: '2024-01-05', description: '术前检查' },
  ],
}

// 提醒事项 (按宠物 ID)
export const MOCK_REMINDERS: Record<string, Array<{
  id: string
  title: string
  notes?: string
  due_date: string
  priority: 'low' | 'medium' | 'high'
  is_completed: boolean
}>> = {
  'pet-001': [
    { id: 'r1', title: '驱虫', notes: '体内驱虫', due_date: '2024-01-20', priority: 'high', is_completed: false },
    { id: 'r2', title: '洗澡', due_date: '2024-01-25', priority: 'medium', is_completed: false },
    { id: 'r3', title: '剪指甲', due_date: '2024-01-30', priority: 'low', is_completed: false },
    { id: 'r4', title: '打疫苗', due_date: '2024-01-10', priority: 'high', is_completed: true },
  ],
  'pet-002': [
    { id: 'r1', title: '打疫苗', notes: '细小病毒疫苗加强', due_date: '2024-01-22', priority: 'high', is_completed: false },
    { id: 'r2', title: '修毛', due_date: '2024-01-28', priority: 'low', is_completed: false },
    { id: 'r3', title: '体检', due_date: '2024-02-15', priority: 'medium', is_completed: false },
  ],
  'pet-003': [
    { id: 'r1', title: '复查', notes: '绝育手术后复查', due_date: '2024-01-30', priority: 'high', is_completed: false },
    { id: 'r2', title: '拆线', due_date: '2024-01-25', priority: 'high', is_completed: false },
  ],
}

// 照片 (按宠物 ID，使用占位图)
export const MOCK_PHOTOS: Record<string, Array<{
  id: string
  name: string
  url: string
  type: 'image' | 'video'
  created_at: string
}>> = {
  'pet-001': [
    { id: 'p1', name: '小白睡觉', url: 'https://picsum.photos/seed/cat1/400/300', type: 'image', created_at: '2024-01-15T10:00:00Z' },
    { id: 'p2', name: '小白玩耍', url: 'https://picsum.photos/seed/cat2/400/300', type: 'image', created_at: '2024-01-10T14:30:00Z' },
    { id: 'p3', name: '小白吃饭', url: 'https://picsum.photos/seed/cat3/400/300', type: 'image', created_at: '2024-01-05T08:15:00Z' },
  ],
  'pet-002': [
    { id: 'p1', name: '旺财散步', url: 'https://picsum.photos/seed/dog1/400/300', type: 'image', created_at: '2024-01-12T16:00:00Z' },
    { id: 'p2', name: '旺财洗澡', url: 'https://picsum.photos/seed/dog2/400/300', type: 'image', created_at: '2024-01-08T11:00:00Z' },
    { id: 'p3', name: '旺财玩飞盘', url: 'https://picsum.photos/seed/dog3/400/300', type: 'image', created_at: '2024-01-05T15:30:00Z' },
    { id: 'p4', name: '旺财睡觉', url: 'https://picsum.photos/seed/dog4/400/300', type: 'image', created_at: '2023-12-28T20:00:00Z' },
  ],
  'pet-003': [
    { id: 'p1', name: '小花刚到家', url: 'https://picsum.photos/seed/kitten1/400/300', type: 'image', created_at: '2024-01-15T09:00:00Z' },
    { id: 'p2', name: '小花晒太阳', url: 'https://picsum.photos/seed/kitten2/400/300', type: 'image', created_at: '2024-01-10T13:00:00Z' },
  ],
}

// 宠物档案详细信息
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

// 可选的性格标签
export const PERSONALITY_TAGS = [
  '粘人', '独立', '活泼', '安静', '友好', '胆小', '勇敢', '聪明',
  '调皮', '温柔', '高冷', '爱运动', '爱撒娇', '忠诚', '好奇',
]

// 可选的习惯标签
export const HABIT_TAGS = [
  '喜欢晒太阳', '喜欢散步', '爱捡球', '会握手', '怕生', '怕冷',
  '爱钻被窝', '喜欢蹭人', '会抓沙发', '爱叫', '不叫', '定点上厕所',
]
