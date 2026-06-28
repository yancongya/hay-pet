/**
 * 宠物类型常量 - 聚焦鹦鹉管理
 * 保留其他类型，但默认选择 parrot
 */

export interface PetTypeOption {
  value: string
  labelKey: string
  icon: string
}

export interface ParrotBreedOption {
  value: string
  labelKey: string
  size: 'small' | 'medium' | 'large'
}

// 宠物大类（保留所有类型）
export const PET_TYPES: PetTypeOption[] = [
  { value: 'parrot', labelKey: 'pet.type.parrot', icon: 'Bird' },
  { value: 'cat', labelKey: 'pet.type.cat', icon: 'Cat' },
  { value: 'dog', labelKey: 'pet.type.dog', icon: 'Dog' },
  { value: 'fish', labelKey: 'pet.type.fish', icon: 'Fish' },
  { value: 'rabbit', labelKey: 'pet.type.rabbit', icon: 'Rabbit' },
  { value: 'hamster', labelKey: 'pet.type.hamster', icon: 'Mouse' },
  { value: 'other', labelKey: 'pet.type.other', icon: 'PawPrint' },
]

// 默认宠物类型
export const DEFAULT_PET_TYPE = 'parrot'

// 鹦鹉品种列表（按体型分组）
export const PARROT_BREEDS: ParrotBreedOption[] = [
  // 小型鹦鹉
  { value: 'budgerigar', labelKey: 'parrot.breed.budgerigar', size: 'small' },
  { value: 'cockatiel', labelKey: 'parrot.breed.cockatiel', size: 'small' },
  { value: 'lovebird', labelKey: 'parrot.breed.lovebird', size: 'small' },

  // 中型鹦鹉
  { value: 'sun_conure', labelKey: 'parrot.breed.sunConure', size: 'medium' },
  { value: 'monk_parakeet', labelKey: 'parrot.breed.monkParakeet', size: 'medium' },
  { value: 'eclectus', labelKey: 'parrot.breed.eclectus', size: 'medium' },
  { value: 'ringneck', labelKey: 'parrot.breed.ringneck', size: 'medium' },
  { value: 'conure', labelKey: 'parrot.breed.conure', size: 'medium' },

  // 大型鹦鹉
  { value: 'african_grey', labelKey: 'parrot.breed.africanGrey', size: 'large' },
  { value: 'amazon', labelKey: 'parrot.breed.amazon', size: 'large' },
  { value: 'cockatoo', labelKey: 'parrot.breed.cockatoo', size: 'large' },
  { value: 'macaw', labelKey: 'parrot.breed.macaw', size: 'large' },
]

// 按体型分组的鹦鹉品种
export const PARROT_BREEDS_BY_SIZE = {
  small: PARROT_BREEDS.filter(b => b.size === 'small'),
  medium: PARROT_BREEDS.filter(b => b.size === 'medium'),
  large: PARROT_BREEDS.filter(b => b.size === 'large'),
}

// 其他宠物类型的品种列表（保留但简化）
export const OTHER_PET_BREEDS: Record<string, string[]> = {
  cat: ['英国短毛猫', '美国短毛猫', '布偶猫', '暹罗猫', '波斯猫', '缅因猫', '苏格兰折耳猫', '中华田园猫'],
  dog: ['金毛寻回犬', '拉布拉多', '德国牧羊犬', '法国斗牛犬', '柯基', '哈士奇', '泰迪', '中华田园犬'],
  fish: ['金鱼', '锦鲤', '热带鱼', '斗鱼', '龙鱼'],
  rabbit: ['荷兰垂耳兔', '荷兰侏儒兔', '安哥拉兔', '狮子兔'],
  hamster: ['仓鼠', '金丝熊', '通心粉鼠'],
  other: ['乌龟', '蛇', '蜥蜴', '刺猬', '龙猫'],
}

/**
 * 根据宠物类型获取品种列表
 */
export function getBreedsForType(type: string): Array<{ value: string; label: string }> {
  if (type === 'parrot') {
    return PARROT_BREEDS.map(b => ({ value: b.value, label: b.labelKey }))
  }
  return (OTHER_PET_BREEDS[type] || []).map(b => ({ value: b, label: b }))
}

/**
 * 判断是否为鹦鹉类型
 */
export function isParrotType(type: string): boolean {
  return type === 'parrot'
}
