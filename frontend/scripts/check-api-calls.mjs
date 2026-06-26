/**
 * 检查前端 API 调用模式
 * 避免常见错误：解构已由拦截器返回的 data
 */

import fs from 'fs'
import path from 'path'

const API_CALL_PATTERN = /(?:await\s+client\.(get|post|put|patch|delete)\s*\([^)]*\))/g
const DESTRUCTURE_PATTERN = /\{\s*data\s*(?:,\s*\w+)?\s*\}\s*=\s*await\s+client/

const srcDir = path.resolve(process.cwd(), 'src')

function checkFile(filePath) {
  const content = fs.readFileSync(filePath, 'utf-8')
  const lines = content.split('\n')
  const issues = []

  lines.forEach((line, index) => {
    // Check for incorrect destructuring pattern
    if (DESTRUCTURE_PATTERN.test(line)) {
      issues.push({
        file: filePath,
        line: index + 1,
        message: 'API 拦截器已返回 response.data，不需要解构 { data }',
        suggestion: '将 const { data } = await client.get(...) 改为 const data = await client.get(...)',
      })
    }
  })

  return issues
}

function scanDirectory(dir) {
  const allIssues = []

  const files = fs.readdirSync(dir, { withFileTypes: true })
  for (const file of files) {
    const fullPath = path.join(dir, file.name)
    if (file.isDirectory()) {
      allIssues.push(...scanDirectory(fullPath))
    } else if (file.name.endsWith('.vue') || file.name.endsWith('.ts')) {
      allIssues.push(...checkFile(fullPath))
    }
  }

  return allIssues
}

export function checkApiCallPatterns() {
  console.log('[CHECK] Frontend API call patterns...')
  
  const issues = scanDirectory(srcDir)
  
  if (issues.length === 0) {
    console.log('[PASS] All API calls use correct pattern')
    return true
  }

  console.log(`[FAIL] Found ${issues.length} API call pattern issues:`)
  issues.forEach(issue => {
    console.log(`  ${issue.file}:${issue.line}`)
    console.log(`    ${issue.message}`)
    console.log(`    Suggestion: ${issue.suggestion}`)
  })
  
  return false
}

// Run if called directly
if (process.argv[1] && process.argv[1].includes('check-api-calls')) {
  const success = checkApiCallPatterns()
  process.exit(success ? 0 : 1)
}
