// 数据导出导入工具类
import Papa from 'papaparse';
import { saveAs } from 'file-saver';
import { formatWeight, convertWeight, globalSettings } from './settings';
import { supabase } from './supabase';

/**
 * 导出体重记录数据
 * @param {Array} records - 体重记录数组
 * @param {Object} options - 导出选项
 * @param {string} options.format - 导出格式 'csv' | 'json'
 * @param {string} options.filename - 文件名（不含扩展名）
 * @param {Object} options.petInfo - 宠物信息
 * @param {Object} options.dateRange - 日期范围 {start, end}
 */
export async function exportWeightRecords(records, options = {}) {
  const {
    format = 'csv',
    filename = `weight-records-${new Date().toISOString().split('T')[0]}`,
    petInfo = {},
    dateRange = null
  } = options;

  try {
    // 过滤日期范围
    let filteredRecords = records;
    if (dateRange && dateRange.start && dateRange.end) {
      filteredRecords = records.filter(record => {
        const recordDate = new Date(record.date);
        const startDate = new Date(dateRange.start);
        const endDate = new Date(dateRange.end);
        return recordDate >= startDate && recordDate <= endDate;
      });
    }

    // 准备导出数据
    const exportData = prepareExportData(filteredRecords, petInfo, dateRange);

    if (format === 'csv') {
      await exportToCSV(exportData, filename);
    } else if (format === 'json') {
      await exportToJSON(exportData, filename);
    } else {
      throw new Error(`不支持的导出格式: ${format}`);
    }

    return {
      success: true,
      recordCount: filteredRecords.length,
      filename: `${filename}.${format}`
    };
  } catch (error) {
    console.error('导出数据失败:', error);
    throw error;
  }
}

/**
 * 准备导出数据，标准化格式
 */
function prepareExportData(records, petInfo, dateRange) {
  const metadata = {
    exportDate: new Date().toISOString(),
    petId: petInfo.id || '',
    petName: petInfo.name || '',
    petBreed: petInfo.breed || '',
    recordCount: records.length,
    dateRange: dateRange || {
      start: records.length > 0 ? records[records.length - 1].date : null,
      end: records.length > 0 ? records[0].date : null
    },
    weightUnit: globalSettings.weightUnit,
    exportVersion: '1.0'
  };

  const processedRecords = records.map(record => ({
    date: record.date,
    weight: {
      grams: record.weight, // 数据库存储的原始值（克）
      display: formatWeight(record.weight), // 格式化显示
      kg: convertWeight(record.weight, 'g', 'kg'),
      lb: convertWeight(record.weight, 'g', 'lb'),
      unit: globalSettings.weightUnit
    },
    notes: record.notes || '',
    createdAt: record.created_at,
    id: record.id
  }));

  return {
    metadata,
    records: processedRecords
  };
}

/**
 * 导出为CSV格式
 */
async function exportToCSV(exportData, filename) {
  // 准备CSV数据
  const csvData = exportData.records.map(record => ({
    '日期': record.date,
    '体重(kg)': record.weight.kg,
    '体重(g)': record.weight.grams,
    '体重(lb)': record.weight.lb,
    '备注': record.notes,
    '记录时间': record.createdAt ? new Date(record.createdAt).toLocaleString('zh-CN') : '',
    '记录ID': record.id
  }));

  // 添加元数据作为注释行
  const metadataComments = [
    `# 导出时间: ${new Date(exportData.metadata.exportDate).toLocaleString('zh-CN')}`,
    `# 宠物名称: ${exportData.metadata.petName}`,
    `# 宠物品种: ${exportData.metadata.petBreed}`,
    `# 记录数量: ${exportData.metadata.recordCount}`,
    `# 日期范围: ${exportData.metadata.dateRange.start} 至 ${exportData.metadata.dateRange.end}`,
    `# 导出版本: ${exportData.metadata.exportVersion}`,
    ''
  ];

  // 转换为CSV
  const csv = Papa.unparse(csvData, {
    header: true,
    encoding: 'utf-8'
  });

  // 合并注释和CSV数据
  const finalCsv = metadataComments.join('\n') + csv;

  // 创建Blob并下载
  const blob = new Blob(['\ufeff' + finalCsv], { type: 'text/csv;charset=utf-8;' });
  saveAs(blob, `${filename}.csv`);
}

/**
 * 导出为JSON格式
 */
async function exportToJSON(exportData, filename) {
  const jsonString = JSON.stringify(exportData, null, 2);
  const blob = new Blob([jsonString], { type: 'application/json;charset=utf-8;' });
  saveAs(blob, `${filename}.json`);
}

/**
 * 导入体重记录数据
 * @param {File} file - 上传的文件
 * @param {string} petId - 宠物ID
 * @param {Object} options - 导入选项
 */
export async function importWeightRecords(file, petId, options = {}) {
  const {
    skipDuplicates = true,
    validateData = true,
    batchSize = 50
  } = options;

  try {
    const fileExtension = file.name.split('.').pop().toLowerCase();
    let parsedData;

    if (fileExtension === 'csv') {
      parsedData = await parseCSVFile(file);
    } else if (fileExtension === 'json') {
      parsedData = await parseJSONFile(file);
    } else {
      throw new Error(`不支持的文件格式: ${fileExtension}`);
    }

    // 数据验证
    if (validateData) {
      const validationResult = validateImportData(parsedData);
      if (!validationResult.isValid) {
        throw new Error(`数据验证失败: ${validationResult.errors.join(', ')}`);
      }
    }

    // 检查重复记录
    let recordsToImport = parsedData;
    if (skipDuplicates) {
      recordsToImport = await filterDuplicateRecords(parsedData, petId);
    }

    // 批量导入
    const importResult = await batchImportRecords(recordsToImport, petId, batchSize);

    return {
      success: true,
      totalRecords: parsedData.length,
      importedRecords: importResult.successCount,
      skippedRecords: parsedData.length - recordsToImport.length,
      errors: importResult.errors
    };
  } catch (error) {
    console.error('导入数据失败:', error);
    throw error;
  }
}

/**
 * 解析CSV文件
 */
function parseCSVFile(file) {
  return new Promise((resolve, reject) => {
    Papa.parse(file, {
      header: true,
      skipEmptyLines: true,
      encoding: 'utf-8',
      comments: '#', // 跳过以#开头的注释行
      delimiter: ',', // 明确指定分隔符
      quoteChar: '"',
      escapeChar: '"',
      transformHeader: (header) => {
        // 清理头部字段名，移除引号和空格
        return header.trim().replace(/^["']|["']$/g, '');
      },
      complete: (results) => {
        // 过滤掉解析错误，只保留严重错误
        const criticalErrors = results.errors.filter(error =>
          error.type === 'Delimiter' || error.type === 'Quotes'
        );

        if (criticalErrors.length > 0) {
          reject(new Error(`CSV解析错误: ${criticalErrors.map(e => e.message).join(', ')}`));
          return;
        }

        try {
          // 转换CSV数据为标准格式
          const records = results.data
            .filter(row => {
              // 确保row是对象且有有效数据
              return row && typeof row === 'object' &&
                     (row['日期'] || row['date']) &&
                     (row['体重(kg)'] || row['体重(g)'] || row['weight']);
            })
            .map(row => {
              const dateStr = row['日期'] || row['date'] || '';
              let weight = 0;

              // 尝试从不同字段获取体重数据
              if (row['体重(g)']) {
                weight = parseFloat(row['体重(g)']);
              } else if (row['体重(kg)']) {
                weight = convertWeight(parseFloat(row['体重(kg)']), 'kg', 'g');
              } else if (row['weight']) {
                // 假设weight字段是克为单位
                weight = parseFloat(row['weight']);
              }

              // 标准化日期格式
              let normalizedDate = '';
              try {
                const date = new Date(dateStr);
                if (!isNaN(date.getTime())) {
                  normalizedDate = date.toISOString().split('T')[0]; // YYYY-MM-DD格式
                }
              } catch (e) {
                console.warn('日期格式转换失败:', dateStr);
                normalizedDate = dateStr; // 保持原格式
              }

              return {
                date: normalizedDate,
                weight: weight,
                notes: row['备注'] || row['notes'] || ''
              };
            })
            .filter(record => {
              const isValid = record.date && record.weight > 0;
              if (!isValid) {
                console.warn('过滤无效记录:', record);
              }
              return isValid;
            });

          console.log(`CSV解析完成，有效记录数: ${records.length}`);
          resolve(records);
        } catch (error) {
          reject(new Error(`数据转换失败: ${error.message}`));
        }
      },
      error: (error) => {
        reject(new Error(`CSV文件读取失败: ${error.message}`));
      }
    });
  });
}

/**
 * 解析JSON文件
 */
function parseJSONFile(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = (e) => {
      try {
        const jsonData = JSON.parse(e.target.result);

        // 检查是否是标准导出格式
        if (jsonData.metadata && jsonData.records) {
          // 标准格式
          const records = jsonData.records.map(record => {
            let weight = 0;

            // 处理不同的weight格式
            if (typeof record.weight === 'object' && record.weight !== null) {
              weight = record.weight.grams || record.weight.g || 0;
            } else if (typeof record.weight === 'number') {
              weight = record.weight;
            }

            return {
              date: record.date,
              weight: weight,
              notes: record.notes || ''
            };
          }).filter(record => record.weight > 0); // 过滤无效记录

          console.log(`JSON解析完成，有效记录数: ${records.length}`);
          resolve(records);
        } else if (Array.isArray(jsonData)) {
          // 简单数组格式
          const validRecords = jsonData.filter(record =>
            record.date && (record.weight > 0 || record.weight === 0)
          );
          console.log(`JSON数组解析完成，有效记录数: ${validRecords.length}`);
          resolve(validRecords);
        } else {
          reject(new Error('不支持的JSON格式'));
        }
      } catch (error) {
        reject(new Error(`JSON文件解析失败: ${error.message}`));
      }
    };
    reader.onerror = () => reject(new Error('文件读取失败'));
    reader.readAsText(file, 'utf-8');
  });
}

/**
 * 验证导入数据
 */
function validateImportData(records) {
  const errors = [];
  
  if (!Array.isArray(records) || records.length === 0) {
    errors.push('没有找到有效的记录数据');
    return { isValid: false, errors };
  }

  records.forEach((record, index) => {
    // 验证日期
    if (!record.date) {
      errors.push(`第${index + 1}行: 缺少日期`);
    } else if (isNaN(Date.parse(record.date))) {
      errors.push(`第${index + 1}行: 日期格式无效`);
    }

    // 验证体重
    if (!record.weight && record.weight !== 0) {
      errors.push(`第${index + 1}行: 缺少体重数据`);
    } else if (isNaN(parseFloat(record.weight)) || parseFloat(record.weight) <= 0) {
      errors.push(`第${index + 1}行: 体重数据无效`);
    }
  });

  return {
    isValid: errors.length === 0,
    errors
  };
}

/**
 * 过滤重复记录
 */
async function filterDuplicateRecords(records, petId) {
  try {
    // 获取现有记录的日期
    const { data: existingRecords, error } = await supabase
      .from('weight_records')
      .select('date')
      .eq('pet_id', petId);

    if (error) throw error;

    // 标准化日期格式进行比较
    const existingDates = new Set(existingRecords.map(r => {
      const date = new Date(r.date);
      return date.toISOString().split('T')[0]; // 转换为 YYYY-MM-DD 格式
    }));

    console.log('现有日期:', Array.from(existingDates));

    const filteredRecords = records.filter(record => {
      const recordDate = new Date(record.date);
      const normalizedDate = recordDate.toISOString().split('T')[0];
      const isDuplicate = existingDates.has(normalizedDate);

      if (isDuplicate) {
        console.log(`跳过重复记录: ${normalizedDate}`);
      }

      return !isDuplicate;
    });

    console.log(`原始记录数: ${records.length}, 过滤后记录数: ${filteredRecords.length}`);
    return filteredRecords;
  } catch (error) {
    console.error('检查重复记录失败:', error);
    // 如果检查失败，返回所有记录
    return records;
  }
}

/**
 * 批量导入记录
 */
async function batchImportRecords(records, petId, batchSize) {
  const results = {
    successCount: 0,
    errors: []
  };

  for (let i = 0; i < records.length; i += batchSize) {
    const batch = records.slice(i, i + batchSize);
    
    try {
      const insertData = batch.map(record => ({
        pet_id: petId,
        weight: record.weight,
        date: record.date,
        notes: record.notes || null
      }));

      const { error } = await supabase
        .from('weight_records')
        .insert(insertData);

      if (error) throw error;
      
      results.successCount += batch.length;
    } catch (error) {
      console.error(`批次 ${Math.floor(i / batchSize) + 1} 导入失败:`, error);
      results.errors.push(`批次 ${Math.floor(i / batchSize) + 1}: ${error.message}`);
    }
  }

  return results;
}
