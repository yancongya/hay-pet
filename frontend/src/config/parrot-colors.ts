/**
 * 鹦鹉颜色配置
 * 按品种分组，每个品种有常见的颜色变种
 * 用户也可以输入自定义颜色
 */

export interface ParrotColorOption {
  value: string
  labelKey: string
}

// 鹦鹉颜色（按品种分组）
export const PARROT_COLORS: Record<string, ParrotColorOption[]> = {
  // 虎皮鹦鹉
  budgerigar: [
    { value: 'green', labelKey: 'parrot.color.green' },
    { value: 'blue', labelKey: 'parrot.color.blue' },
    { value: 'yellow', labelKey: 'parrot.color.yellow' },
    { value: 'white', labelKey: 'parrot.color.white' },
    { value: 'lutino', labelKey: 'parrot.color.lutino' },
    { value: 'albino', labelKey: 'parrot.color.albino' },
    { value: 'pied', labelKey: 'parrot.color.pied' },
    { value: 'spangle', labelKey: 'parrot.color.spangle' },
  ],

  // 牡丹鹦鹉
  cockatiel: [
    { value: 'normalGrey', labelKey: 'parrot.color.normalGrey' },
    { value: 'lutino', labelKey: 'parrot.color.lutino' },
    { value: 'pied', labelKey: 'parrot.color.pied' },
    { value: 'pearl', labelKey: 'parrot.color.pearl' },
    { value: 'whiteface', labelKey: 'parrot.color.whiteface' },
    { value: 'cinnamon', labelKey: 'parrot.color.cinnamon' },
  ],

  // 玄凤鹦鹉
  lovebird: [
    { value: 'normalGrey', labelKey: 'parrot.color.normalGrey' },
    { value: 'cinnamon', labelKey: 'parrot.color.cinnamon' },
    { value: 'lutino', labelKey: 'parrot.color.lutino' },
    { value: 'albino', labelKey: 'parrot.color.albino' },
    { value: 'pied', labelKey: 'parrot.color.pied' },
    { value: 'pearl', labelKey: 'parrot.color.pearl' },
    { value: 'whiteface', labelKey: 'parrot.color.whiteface' },
  ],

  // 小太阳鹦鹉
  sun_conure: [
    { value: 'normal', labelKey: 'parrot.color.normal' },
    { value: 'pineapple', labelKey: 'parrot.color.pineapple' },
    { value: 'cinnamon', labelKey: 'parrot.color.cinnamon' },
    { value: 'turquoise', labelKey: 'parrot.color.turquoise' },
  ],

  // 和尚鹦鹉
  monk_parakeet: [
    { value: 'green', labelKey: 'parrot.color.green' },
    { value: 'blue', labelKey: 'parrot.color.blue' },
    { value: 'lutino', labelKey: 'parrot.color.lutino' },
    { value: 'albino', labelKey: 'parrot.color.albino' },
  ],

  // 非洲灰鹦鹉
  african_grey: [
    { value: 'normalGrey', labelKey: 'parrot.color.normalGrey' },
    { value: 'red', labelKey: 'parrot.color.red' },
    { value: 'pied', labelKey: 'parrot.color.pied' },
  ],

  // 亚马逊鹦鹉
  amazon: [
    { value: 'green', labelKey: 'parrot.color.green' },
    { value: 'yellowHead', labelKey: 'parrot.color.yellowHead' },
    { value: 'blueFront', labelKey: 'parrot.color.blueFront' },
    { value: 'doubleYellow', labelKey: 'parrot.color.doubleYellow' },
  ],

  // 凤头鹦鹉
  cockatoo: [
    { value: 'white', labelKey: 'parrot.color.white' },
    { value: 'pink', labelKey: 'parrot.color.pink' },
    { value: 'sulfurCrested', labelKey: 'parrot.color.sulfurCrested' },
    { value: 'roseBreasted', labelKey: 'parrot.color.roseBreasted' },
  ],

  // 金刚鹦鹉
  macaw: [
    { value: 'blueGold', labelKey: 'parrot.color.blueGold' },
    { value: 'scarlet', labelKey: 'parrot.color.scarlet' },
    { value: 'greenWing', labelKey: 'parrot.color.greenWing' },
    { value: 'hyacinth', labelKey: 'parrot.color.hyacinth' },
    { value: 'military', labelKey: 'parrot.color.military' },
  ],

  // 折衷鹦鹉
  eclectus: [
    { value: 'greenMale', labelKey: 'parrot.color.greenMale' },
    { value: 'redFemale', labelKey: 'parrot.color.redFemale' },
  ],

  // 环颈鹦鹉
  ringneck: [
    { value: 'green', labelKey: 'parrot.color.green' },
    { value: 'blue', labelKey: 'parrot.color.blue' },
    { value: 'lutino', labelKey: 'parrot.color.lutino' },
    { value: 'albino', labelKey: 'parrot.color.albino' },
  ],

  // 锥尾鹦鹉
  conure: [
    { value: 'green', labelKey: 'parrot.color.green' },
    { value: 'yellowSided', labelKey: 'parrot.color.yellowSided' },
    { value: 'pineapple', labelKey: 'parrot.color.pineapple' },
    { value: 'turquoise', labelKey: 'parrot.color.turquoise' },
    { value: 'cinnamon', labelKey: 'parrot.color.cinnamon' },
  ],
}

/**
 * 获取品种的颜色选项
 */
export function getColorsForBreed(breed: string): ParrotColorOption[] {
  return PARROT_COLORS[breed] || []
}
