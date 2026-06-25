export interface BreedStandard {
  breed: string
  species: 'cat' | 'dog'
  idealWeightRange: { min: number; max: number; unit: string }
  lifeStages: {
    kitten: { months: number; label: string }
    adult: { months: number; label: string }
    senior: { months: number; label: string }
  }
  commonHealthIssues: string[]
  dietTips: string[]
  exerciseNeeds: 'low' | 'medium' | 'high'
}

export const BREED_STANDARDS: Record<string, BreedStandard> = {
  golden_retriever: {
    breed: '金毛寻回犬',
    species: 'dog',
    idealWeightRange: { min: 25, max: 34, unit: 'kg' },
    lifeStages: {
      kitten: { months: 12, label: '幼犬' },
      adult: { months: 84, label: '成犬' },
      senior: { months: 84, label: '老年犬' },
    },
    commonHealthIssues: ['髋关节发育不良', '心脏病', '皮肤病', '甲状腺功能减退'],
    dietTips: ['高蛋白饮食', '补充关节保健品', '控制热量预防肥胖'],
    exerciseNeeds: 'high',
  },
  labrador: {
    breed: '拉布拉多',
    species: 'dog',
    idealWeightRange: { min: 25, max: 36, unit: 'kg' },
    lifeStages: {
      kitten: { months: 12, label: '幼犬' },
      adult: { months: 96, label: '成犬' },
      senior: { months: 96, label: '老年犬' },
    },
    commonHealthIssues: ['髋关节发育不良', '肘关节发育不良', '肥胖', '进行性视网膜萎缩'],
    dietTips: ['控制食量', '高蛋白低脂', '定时定量喂食'],
    exerciseNeeds: 'high',
  },
  corgi: {
    breed: '柯基',
    species: 'dog',
    idealWeightRange: { min: 10, max: 14, unit: 'kg' },
    lifeStages: {
      kitten: { months: 12, label: '幼犬' },
      adult: { months: 84, label: '成犬' },
      senior: { months: 84, label: '老年犬' },
    },
    commonHealthIssues: ['椎间盘疾病', '髋关节发育不良', '进行性视网膜萎缩'],
    dietTips: ['控制体重', '避免跳跃', '补充关节营养'],
    exerciseNeeds: 'medium',
  },
  border_collie: {
    breed: '边牧',
    species: 'dog',
    idealWeightRange: { min: 14, max: 20, unit: 'kg' },
    lifeStages: {
      kitten: { months: 12, label: '幼犬' },
      adult: { months: 96, label: '成犬' },
      senior: { months: 96, label: '老年犬' },
    },
    commonHealthIssues: ['髋关节发育不良', '癫痫', '进行性视网膜萎缩'],
    dietTips: ['高能量饮食', '补充脑力营养', '定时运动后喂食'],
    exerciseNeeds: 'high',
  },
  poodle: {
    breed: '贵宾犬',
    species: 'dog',
    idealWeightRange: { min: 4, max: 8, unit: 'kg' },
    lifeStages: {
      kitten: { months: 12, label: '幼犬' },
      adult: { months: 96, label: '成犬' },
      senior: { months: 96, label: '老年犬' },
    },
    commonHealthIssues: ['膝关节脱位', '进行性视网膜萎缩', '癫痫'],
    dietTips: ['小型犬专用粮', '注意牙齿护理', '控制零食'],
    exerciseNeeds: 'medium',
  },
  bichon: {
    breed: '比熊',
    species: 'dog',
    idealWeightRange: { min: 3, max: 6, unit: 'kg' },
    lifeStages: {
      kitten: { months: 12, label: '幼犬' },
      adult: { months: 96, label: '成犬' },
      senior: { months: 96, label: '老年犬' },
    },
    commonHealthIssues: ['膝关节脱位', '泪痕', '皮肤过敏'],
    dietTips: ['低盐饮食', '补充美毛营养', '定期美容'],
    exerciseNeeds: 'low',
  },
  british_shorthair: {
    breed: '英国短毛猫',
    species: 'cat',
    idealWeightRange: { min: 3.5, max: 6, unit: 'kg' },
    lifeStages: {
      kitten: { months: 12, label: '幼猫' },
      adult: { months: 84, label: '成猫' },
      senior: { months: 84, label: '老年猫' },
    },
    commonHealthIssues: ['心肌病', '多囊肾', '肥胖'],
    dietTips: ['控制食量', '高蛋白低碳水', '多喝水'],
    exerciseNeeds: 'low',
  },
  american_shorthair: {
    breed: '美国短毛猫',
    species: 'cat',
    idealWeightRange: { min: 3.5, max: 6, unit: 'kg' },
    lifeStages: {
      kitten: { months: 12, label: '幼猫' },
      adult: { months: 96, label: '成猫' },
      senior: { months: 96, label: '老年猫' },
    },
    commonHealthIssues: ['心肌病', '尿路疾病', '肥胖'],
    dietTips: ['定时定量', '湿粮为主', '控制零食'],
    exerciseNeeds: 'medium',
  },
  ragdoll: {
    breed: '布偶猫',
    species: 'cat',
    idealWeightRange: { min: 4.5, max: 9, unit: 'kg' },
    lifeStages: {
      kitten: { months: 12, label: '幼猫' },
      adult: { months: 84, label: '成猫' },
      senior: { months: 84, label: '老年猫' },
    },
    commonHealthIssues: ['心肌病', '多囊肾', '尿路疾病'],
    dietTips: ['高蛋白饮食', '补充牛磺酸', '多喝水'],
    exerciseNeeds: 'low',
  },
}

export function getBreedStandard(breed: string): BreedStandard | null {
  const key = breed.toLowerCase().replace(/\s+/g, '_')
  return BREED_STANDARDS[key] || null
}

export function getLifeStage(pet: { birth_date?: string; type: string }): string {
  if (!pet.birth_date) return 'unknown'
  const birth = new Date(pet.birth_date)
  const now = new Date()
  const months = (now.getFullYear() - birth.getFullYear()) * 12 + (now.getMonth() - birth.getMonth())
  
  if (months < 12) return 'kitten'
  if (months < 84) return 'adult'
  return 'senior'
}

export function getIdealWeightRange(breed: string): { min: number; max: number } | null {
  const standard = getBreedStandard(breed)
  if (!standard) return null
  return { min: standard.idealWeightRange.min, max: standard.idealWeightRange.max }
}
