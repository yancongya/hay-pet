/**
 * 标签颜色工具 — 对齐 BeeCount 20 色调色板
 * 参考: reference/BeeCount-Cloud/frontend/packages/web-features/src/lib/tagColorPalette.ts
 */

/** 20 色调色板，与 BeeCount app 端保持同步 */
export const TAG_COLOR_PALETTE: readonly string[] = [
  '#FF5722', // 深橙
  '#E91E63', // 粉红
  '#9C27B0', // 紫色
  '#673AB7', // 深紫
  '#3F51B5', // 靛蓝
  '#2196F3', // 蓝色
  '#03A9F4', // 浅蓝
  '#00BCD4', // 青色
  '#009688', // 蓝绿
  '#4CAF50', // 绿色
  '#8BC34A', // 浅绿
  '#CDDC39', // 酸橙
  '#FFC107', // 琥珀
  '#FF9800', // 橙色
  '#795548', // 棕色
  '#607D8B', // 蓝灰
  '#F44336', // 红色
  '#00E676', // 亮绿
  '#FF4081', // 粉红强调
  '#536DFE', // 靛蓝强调
] as const

/** 给新建标签随机选一个调色板色 */
export function pickRandomTagColor(): string {
  const index = Date.now() % TAG_COLOR_PALETTE.length
  return TAG_COLOR_PALETTE[index]
}

/**
 * 构造 tagName → color 字典
 * 从预设标签和照片标签中构建颜色映射
 */
export function buildTagColorMap(
  tags: ReadonlyArray<{ name?: string | null; color?: string | null }> | null | undefined
): Map<string, string> {
  const map = new Map<string, string>()
  if (!tags) return map
  for (const tag of tags) {
    const name = tag.name?.trim()
    const color = tag.color?.trim()
    if (name && color) {
      map.set(name.toLowerCase(), color)
    }
  }
  return map
}

/** 标签 outline 风格 chip 的内联样式 — 文字用 tag 主色，边框 40% 半透，背景 10% 半透 */
export function tagChipOutlineStyle(
  color: string | null | undefined
): { color: string; borderColor: string; background: string } | undefined {
  if (!color) return undefined
  return {
    color,
    borderColor: `${color}66`,
    background: `${color}1a`,
  }
}

/** 根据背景色亮度判断对比文字应该用黑还是白 */
export function tagTextColorOn(hex: string): '#000000' | '#FFFFFF' {
  const cleaned = hex.replace('#', '')
  if (cleaned.length !== 6) return '#FFFFFF'
  const r = parseInt(cleaned.slice(0, 2), 16) / 255
  const g = parseInt(cleaned.slice(2, 4), 16) / 255
  const b = parseInt(cleaned.slice(4, 6), 16) / 255
  const luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
  return luminance > 0.6 ? '#000000' : '#FFFFFF'
}

/** 预设标签颜色映射 */
const PRESET_TAG_COLORS: Record<string, string> = {
  '日常': '#4CAF50',
  '医疗': '#F44336',
  '美食': '#FF9800',
  '旅行': '#2196F3',
  '纪念日': '#9C27B0',
  'daily': '#4CAF50',
  'medical': '#F44336',
  'food': '#FF9800',
  'travel': '#2196F3',
  'anniversary': '#9C27B0',
}

/** 获取标签颜色 — 优先使用预设颜色，否则随机分配 */
export function getTagColor(tagName: string): string {
  const lower = tagName.toLowerCase()
  return PRESET_TAG_COLORS[lower] || PRESET_TAG_COLORS[tagName] || pickRandomTagColor()
}
