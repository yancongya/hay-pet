/**
 * 分享工具函数
 * 提供图片导出和二维码生成功能
 */

import { toPng } from 'html-to-image'
import QRCode from 'qrcode'
import { watch } from 'vue'
import { prepareMediaExport } from '@/composables/useMediaSource'
import { captureMediaSession, mediaSessionVersion, ownedUploadPath, readMediaBlob } from '@/api/mediaAccess'

// 默认链接（仓库地址）
const DEFAULT_LINK = 'https://github.com/haypet/haypet-2.0'
const activeExports = new WeakMap<HTMLElement, Promise<string>>()
interface ExportOptions {
  pixelRatio?: number
  backgroundColor?: string
  fileName?: string
}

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
  options?: ExportOptions,
): Promise<string> {
  const current = captureMediaSession()
  const previous = activeExports.get(element)
  const pending = (previous || Promise.resolve()).catch(() => {}).then(() => {
    if (!current()) throw new Error('Media session changed')
    return renderPng(element, options, current)
  })
  activeExports.set(element, pending)
  try { return await pending }
  finally { if (activeExports.get(element) === pending) activeExports.delete(element) }
}

async function renderPng(element: HTMLElement, options: ExportOptions | undefined, current: () => boolean) {
  const defaultOptions = {
    pixelRatio: 2,
    backgroundColor: '#1a1510',
    fileName: 'haypet-report.png',
  }

  const config = { ...defaultOptions, ...options }

  const wasConnected = element.isConnected
  await prepareMediaExport(element)

  const images = [...element.querySelectorAll<HTMLImageElement>('img[data-media-source]')]
    .filter(image => ownedUploadPath(image.dataset.mediaSource))
  const snapshots = await Promise.all(images.map(async image => ({
    image, source: image.getAttribute('src')!, canonical: image.dataset.mediaSource!,
    blob: await readMediaBlob(image.dataset.mediaSource!),
  })))
  if (!current()) throw new Error('Media session changed')
  if (snapshots.some(({ image, canonical, source }) => !element.contains(image) ||
      image.dataset.mediaSource !== canonical || image.getAttribute('src') !== source)) {
    throw new Error('Report media changed')
  }
  // Inline verified bytes so the renderer cannot swallow a private-media HTTP
  // failure or cache a grant under a query-free, cross-session identity.
  const replacements = snapshots.map(snapshot => ({ ...snapshot, url: URL.createObjectURL(snapshot.blob) }))
  const controller = new AbortController()
  const interrupted = new Promise<never>((_resolve, reject) => {
    controller.signal.addEventListener('abort', () => reject(controller.signal.reason), { once: true })
  })
  const timer = setTimeout(() => controller.abort(new Error('Report export timed out')), 30_000)
  const stop = watch(mediaSessionVersion, () => controller.abort(new Error('Media session changed')), { flush: 'sync' })
  try {
    replacements.forEach(({ image, url }) => { image.src = url })
    const dataUrl = await Promise.race([toPng(element, {
      cacheBust: false,
      includeQueryParams: true,
      fetchRequestInit: { credentials: 'omit', redirect: 'error', referrerPolicy: 'no-referrer', signal: controller.signal },
      pixelRatio: config.pixelRatio,
      backgroundColor: config.backgroundColor,
    }), interrupted])
    if (!current()) throw new Error('Media session changed')
    if ((wasConnected && !element.isConnected) || replacements.some(({ image, canonical, url }) =>
      !element.contains(image) || image.dataset.mediaSource !== canonical || image.getAttribute('src') !== url)) {
      throw new Error('Report media changed')
    }
    return dataUrl
  } finally {
    clearTimeout(timer)
    stop()
    controller.abort(new Error('Report export closed'))
    replacements.forEach(({ image, url, source, canonical }) => {
      if (image.getAttribute('src') === url) {
        if (current() && image.dataset.mediaSource === canonical) image.src = source
        else image.removeAttribute('src')
      }
      URL.revokeObjectURL(url)
    })
  }
}

export async function exportAndDownloadPng(element: HTMLElement, options?: ExportOptions) {
  const current = captureMediaSession()
  const dataUrl = await exportToPng(element, options)
  if (!current()) throw new Error('Media session changed')
  downloadImage(dataUrl, options?.fileName)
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
