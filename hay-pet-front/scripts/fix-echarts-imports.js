/**
 * 修复ECharts重复导入问题的脚本
 * 移除各个组件中重复的ECharts注册代码
 */

const fs = require('fs')
const path = require('path')

// 需要修复的文件列表
const filesToFix = [
  'src/components/dashboard/ExpenseOverviewCard.vue',
  'src/components/dashboard/HealthTimelineCard.vue', 
  'src/views/WeightTrackingView.vue',
  'src/components/dashboard/WeightTrendCard.vue'
]

// 需要移除的导入模式
const importsToRemove = [
  /import\s+{\s*use\s*}\s+from\s+['"]echarts\/core['"];?\s*\n/g,
  /import\s+{\s*CanvasRenderer\s*}\s+from\s+['"]echarts\/renderers['"];?\s*\n/g,
  /import\s+{\s*[^}]*Chart[^}]*\s*}\s+from\s+['"]echarts\/charts['"];?\s*\n/g,
  /import\s+{\s*[^}]*Component[^}]*\s*}\s+from\s+['"]echarts\/components['"];?\s*\n/g
]

// 需要移除的注册代码模式
const registrationToRemove = [
  /\/\/\s*注册ECharts组件\s*\n[\s\S]*?use\(\[\s*[\s\S]*?\]\);?\s*\n/g
]

function fixFile(filePath) {
  const fullPath = path.join(__dirname, filePath)
  
  if (!fs.existsSync(fullPath)) {
    console.log(`文件不存在: ${filePath}`)
    return
  }

  let content = fs.readFileSync(fullPath, 'utf8')
  let modified = false

  // 移除导入语句
  importsToRemove.forEach(pattern => {
    const newContent = content.replace(pattern, '')
    if (newContent !== content) {
      content = newContent
      modified = true
    }
  })

  // 移除注册代码
  registrationToRemove.forEach(pattern => {
    const newContent = content.replace(pattern, '')
    if (newContent !== content) {
      content = newContent
      modified = true
    }
  })

  if (modified) {
    fs.writeFileSync(fullPath, content, 'utf8')
    console.log(`✅ 已修复: ${filePath}`)
  } else {
    console.log(`⏭️  无需修复: ${filePath}`)
  }
}

function main() {
  console.log('开始修复ECharts重复导入问题...\n')
  
  filesToFix.forEach(filePath => {
    try {
      fixFile(filePath)
    } catch (error) {
      console.error(`❌ 修复失败 ${filePath}:`, error.message)
    }
  })
  
  console.log('\n修复完成！')
  console.log('\n请注意：')
  console.log('1. 已在 src/utils/echarts.js 中统一配置ECharts')
  console.log('2. 已在 main.js 中导入统一配置')
  console.log('3. 各组件只需导入 vue-echarts 即可使用')
}

// 如果直接运行此脚本
if (require.main === module) {
  main()
}

module.exports = { fixFile, main }
