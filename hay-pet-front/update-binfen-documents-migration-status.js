// 批量更新缤纷云文档迁移状态的脚本
// 将已上传到缤纷云的文档标记为已迁移状态

import { createClient } from '@supabase/supabase-js'
import { BinfenCloudStorage } from './src/services/storage/BinfenCloudStorage.js'

// Supabase配置
const supabaseUrl = 'https://your-project.supabase.co'
const supabaseKey = 'your-anon-key'
const supabase = createClient(supabaseUrl, supabaseKey)

// 缤纷云配置
const binfenConfig = {
  accessKeyId: 'your-access-key',
  secretAccessKey: 'your-secret-key',
  bucket: 'your-bucket',
  region: 'your-region',
  endpoint: 'https://s3.bitiful.net'
}

const binfenStorage = new BinfenCloudStorage(binfenConfig)

/**
 * 批量更新缤纷云文档的迁移状态
 */
async function updateBinfenDocumentsMigrationStatus() {
  console.log('=== 开始批量更新缤纷云文档迁移状态 ===')
  
  try {
    // 1. 获取所有AI分析报告
    console.log('1. 获取所有AI分析报告...')
    const { data: reports, error: fetchError } = await supabase
      .from('ai_analysis_reports')
      .select('*')
      .order('created_at', { ascending: false })
    
    if (fetchError) {
      console.error('获取报告失败:', fetchError)
      return
    }
    
    console.log(`找到 ${reports.length} 个AI分析报告`)
    
    // 2. 筛选需要更新的文档（有内容但未标记为已迁移的）
    const documentsToUpdate = reports.filter(report => {
      // 有分析内容但没有存储路径，说明是已上传但未标记迁移的文档
      return report.analysis_content && 
             (!report.storage_path || !report.migration_status || report.migration_status === 'pending')
    })
    
    console.log(`需要更新迁移状态的文档: ${documentsToUpdate.length} 个`)
    
    if (documentsToUpdate.length === 0) {
      console.log('没有需要更新的文档')
      return
    }
    
    // 3. 批量更新文档迁移状态
    let successCount = 0
    let failCount = 0
    
    for (const report of documentsToUpdate) {
      try {
        console.log(`处理报告 ID: ${report.id}, 宠物: ${report.pet_name || 'Unknown'}`)
        
        // 生成存储路径
        const fileName = `ai-analysis-${report.id}-${Date.now()}.txt`
        const storagePath = `ai-reports/${report.pet_id || 'unknown'}/${fileName}`
        
        // 检查文档是否已经存在于缤纷云
        let documentExists = false
        try {
          // 尝试上传文档内容到缤纷云（如果不存在）
          const documentContent = formatDocumentContent(report)
          await binfenStorage.upload(storagePath, documentContent, {
            contentType: 'text/plain; charset=utf-8'
          })
          documentExists = true
          console.log(`  ✓ 文档已上传到缤纷云: ${storagePath}`)
        } catch (uploadError) {
          console.log(`  ⚠️ 文档上传失败: ${uploadError.message}`)
          // 即使上传失败，也尝试更新状态（可能文档已存在）
        }
        
        // 更新数据库记录
        const updateData = {
          storage_type: 'binfen',
          storage_path: storagePath,
          migration_status: documentExists ? 'completed' : 'failed',
          migrated_at: new Date().toISOString()
        }
        
        if (!documentExists) {
          updateData.migration_error = '文档上传到缤纷云失败'
        }
        
        const { error: updateError } = await supabase
          .from('ai_analysis_reports')
          .update(updateData)
          .eq('id', report.id)
        
        if (updateError) {
          console.error(`  ✗ 更新数据库失败:`, updateError)
          failCount++
        } else {
          console.log(`  ✓ 数据库记录已更新`)
          successCount++
        }
        
      } catch (error) {
        console.error(`处理报告 ${report.id} 时出错:`, error)
        failCount++
      }
    }
    
    // 4. 输出统计结果
    console.log('\n=== 批量更新完成 ===')
    console.log(`成功更新: ${successCount} 个文档`)
    console.log(`更新失败: ${failCount} 个文档`)
    console.log(`总计处理: ${successCount + failCount} 个文档`)
    
    // 5. 验证更新结果
    await verifyMigrationStatus()
    
  } catch (error) {
    console.error('批量更新过程中出错:', error)
  }
}

/**
 * 格式化文档内容
 */
function formatDocumentContent(report) {
  const content = []
  content.push(`AI分析报告`)
  content.push(`==================`)
  content.push(`宠物名称: ${report.pet_name || 'Unknown'}`)
  content.push(`分析日期: ${new Date(report.created_at).toLocaleString('zh-CN')}`)
  content.push(`报告ID: ${report.id}`)
  content.push(`\n分析内容:`)
  content.push(`------------------`)
  content.push(report.analysis_content || '无分析内容')
  content.push(`\n==================`)
  content.push(`生成时间: ${new Date().toLocaleString('zh-CN')}`)
  
  return content.join('\n')
}

/**
 * 验证迁移状态
 */
async function verifyMigrationStatus() {
  console.log('\n=== 验证迁移状态 ===')
  
  try {
    const { data: reports, error } = await supabase
      .from('ai_analysis_reports')
      .select('storage_type, migration_status')
    
    if (error) {
      console.error('验证查询失败:', error)
      return
    }
    
    const stats = {
      total: reports.length,
      supabase: reports.filter(r => r.storage_type === 'supabase' || !r.storage_type).length,
      binfen: reports.filter(r => r.storage_type === 'binfen').length,
      completed: reports.filter(r => r.migration_status === 'completed').length,
      pending: reports.filter(r => r.migration_status === 'pending' || !r.migration_status).length,
      failed: reports.filter(r => r.migration_status === 'failed').length
    }
    
    console.log('存储类型分布:')
    console.log(`  Supabase: ${stats.supabase} 个`)
    console.log(`  缤纷云: ${stats.binfen} 个`)
    console.log('\n迁移状态分布:')
    console.log(`  已完成: ${stats.completed} 个`)
    console.log(`  待处理: ${stats.pending} 个`)
    console.log(`  失败: ${stats.failed} 个`)
    console.log(`\n总计: ${stats.total} 个文档`)
    
  } catch (error) {
    console.error('验证过程中出错:', error)
  }
}

/**
 * 主函数
 */
async function main() {
  console.log('缤纷云文档迁移状态更新工具')
  console.log('================================')
  console.log('此工具将:')
  console.log('1. 扫描所有AI分析报告')
  console.log('2. 将有内容但未标记迁移的文档上传到缤纷云')
  console.log('3. 更新数据库中的迁移状态')
  console.log('4. 验证更新结果')
  console.log('\n⚠️ 请确保已正确配置缤纷云和Supabase连接信息')
  console.log('\n开始执行...')
  
  await updateBinfenDocumentsMigrationStatus()
  
  console.log('\n✅ 所有操作完成')
}

// 如果直接运行此脚本
if (import.meta.url === `file://${process.argv[1]}`) {
  main().catch(console.error)
}

export { updateBinfenDocumentsMigrationStatus, verifyMigrationStatus }