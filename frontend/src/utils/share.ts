/**
 * 分享工具函数
 * 提供图片导出和二维码生成功能
 */

import { toPng } from 'html-to-image'
import QRCode from 'qrcode'

// 默认链接（仓库地址）
const DEFAULT_LINK = 'https://github.com/haypet/haypet-2.0'

/**
 * 生成二维码 Data URL
 */
export async function generateQRCode(
  text: string = DEFAULT_LINK,
  options?: {
    width?: number
    margin?: number
    color?: { dark?: string; light?: string }
  }
): Promise<string> {
  const defaultOptions = {
    width: 200,
    margin: 2,
    color: {
      dark: '#1a1510',
      light: '#ffffff',
    },
  }

  return QRCode.toDataURL(text, { ...defaultOptions, ...options })
}

/**
 * 导出 DOM 元素为 PNG 图片
 */
export async function exportToPng(
  element: HTMLElement,
  options?: {
    pixelRatio?: number
    backgroundColor?: string
    fileName?: string
  }
): Promise<string> {
  const defaultOptions = {
    pixelRatio: 2,
    backgroundColor: '#1a1510',
    fileName: 'haypet-report.png',
  }

  const config = { ...defaultOptions, ...options }

  const dataUrl = await toPng(element, {
    cacheBust: true,
    pixelRatio: config.pixelRatio,
    backgroundColor: config.backgroundColor,
  })

  return dataUrl
}

/**
 * 下载图片
 */
export function downloadImage(dataUrl: string, fileName: string = 'haypet-report.png') {
  const link = document.createElement('a')
  link.href = dataUrl
  link.download = fileName
  document.body.appendChild(link)
  link.click()
  document.body.removeChild(link)
}

/**
 * 复制文本到剪贴板
 */
export async function copyToClipboard(text: string): Promise<boolean> {
  try {
    await navigator.clipboard.writeText(text)
    return true
  } catch {
    // 降级方案
    const textarea = document.createElement('textarea')
    textarea.value = text
    textarea.style.position = 'fixed'
    textarea.style.opacity = '0'
    document.body.appendChild(textarea)
    textarea.select()
    const success = document.execCommand('copy')
    document.body.removeChild(textarea)
    return success
  }
}

/**
 * 分享到社交媒体（如果支持 Web Share API）
 */
export async function shareContent(data: {
  title: string
  text: string
  url?: string
}): Promise<boolean> {
  if (navigator.share) {
    try {
      await navigator.share(data)
      return true
    } catch {
      return false
    }
  }
  return false
}

/**
 * 生成分享链接
 */
export function getShareLink(petId?: string, year?: number): string {
  const base = window.location.origin
  if (petId && year) {
    return `${base}/annual-report?year=${year}`
  }
  return DEFAULT_LINK
}

export function getAnnualReportLink(petId: string, year: number): string {
  return `${window.location.origin}/annual-report?year=${year}&pet=${encodeURIComponent(petId)}`
}

export function getInsightReportLink(
  petId: string,
  scope: string,
  focusDate: string,
): string {
  return `${window.location.origin}/insights?pet=${encodeURIComponent(petId)}&scope=${encodeURIComponent(scope)}&date=${encodeURIComponent(focusDate)}`
}
