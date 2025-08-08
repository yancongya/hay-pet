/**
 * 文件名处理调试工具
 * 用于调试123云盘API返回的文件名字段问题
 */

/**
 * 安全的文件扩展名获取函数
 */
export function safeGetFileExtension(fileName) {
  console.log('处理文件名:', fileName, '类型:', typeof fileName)
  
  // 检查fileName是否存在且为字符串
  if (!fileName || typeof fileName !== 'string') {
    console.warn('文件名无效:', fileName)
    return '其他'
  }
  
  try {
    const lastDot = fileName.lastIndexOf('.')
    const extension = lastDot > -1 ? fileName.substring(lastDot).toLowerCase() : '其他'
    console.log('提取扩展名:', extension)
    return extension
  } catch (error) {
    console.error('提取扩展名失败:', error, '文件名:', fileName)
    return '其他'
  }
}

/**
 * 安全的图片文件检查函数
 */
export function safeIsImageFile(fileName) {
  const imageExts = ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp']
  const ext = safeGetFileExtension(fileName)
  return imageExts.includes(ext)
}

/**
 * 安全的视频文件检查函数
 */
export function safeIsVideoFile(fileName) {
  const videoExts = ['.mp4', '.avi', '.mov', '.wmv', '.flv', '.webm', '.mkv', '.m4v']
  const ext = safeGetFileExtension(fileName)
  return videoExts.includes(ext)
}

/**
 * 检查文件是否可预览（图片或视频）
 */
export function isPreviewableFile(fileName) {
  return safeIsImageFile(fileName) || safeIsVideoFile(fileName)
}

/**
 * 从文件对象中安全提取文件名
 */
export function extractFileName(fileObj) {
  if (!fileObj || typeof fileObj !== 'object') {
    console.warn('无效的文件对象:', fileObj)
    return ''
  }
  
  // 尝试多种可能的文件名字段
  const possibleNames = [
    fileObj.fileName,
    fileObj.filename, 
    fileObj.name,
    fileObj.Name,
    fileObj.FileName
  ]
  
  for (const name of possibleNames) {
    if (name && typeof name === 'string') {
      console.log('找到文件名字段:', name)
      return name
    }
  }
  
  console.warn('未找到有效的文件名字段，文件对象:', fileObj)
  return '未知文件'
}

/**
 * 调试文件列表数据结构
 */
export function debugFileList(fileList) {
  console.log('=== 文件列表调试信息 ===')
  console.log('文件列表长度:', fileList?.length || 0)
  
  if (fileList && fileList.length > 0) {
    console.log('第一个文件的完整结构:')
    console.log(JSON.stringify(fileList[0], null, 2))
    
    console.log('所有可能的文件名字段:')
    const firstFile = fileList[0]
    Object.keys(firstFile).forEach(key => {
      if (typeof firstFile[key] === 'string') {
        console.log(`  ${key}: "${firstFile[key]}"`)
      }
    })
    
    console.log('前5个文件的文件名提取结果:')
    fileList.slice(0, 5).forEach((file, index) => {
      const extractedName = extractFileName(file)
      const extension = safeGetFileExtension(extractedName)
      const isImage = safeIsImageFile(extractedName)
      
      console.log(`  文件${index + 1}:`)
      console.log(`    提取的文件名: "${extractedName}"`)
      console.log(`    扩展名: "${extension}"`)
      console.log(`    是否为图片: ${isImage}`)
    })
  }
  
  console.log('=== 调试信息结束 ===')
}

/**
 * 在控制台暴露调试函数
 */
export function exposeFileNameDebug() {
  window.debugFileName = {
    safeGetFileExtension,
    safeIsImageFile,
    extractFileName,
    debugFileList
  }
  
  console.log('文件名调试工具已加载到 window.debugFileName')
  console.log('可用方法:')
  console.log('  - safeGetFileExtension(fileName)')
  console.log('  - safeIsImageFile(fileName)')
  console.log('  - extractFileName(fileObj)')
  console.log('  - debugFileList(fileList)')
}
