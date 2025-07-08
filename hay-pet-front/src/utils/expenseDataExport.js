// 花费数据导出导入工具类
import Papa from 'papaparse';
import { saveAs } from 'file-saver';
import JSZip from 'jszip';
import { globalSettings } from './settings';
import { supabase } from './supabase';

/**
 * 导出花费记录数据
 * @param {Array} records - 花费记录数组
 * @param {Object} options - 导出选项
 * @param {string} options.format - 导出格式 'csv' | 'json' | 'zip'
 * @param {string} options.filename - 文件名（不含扩展名）
 * @param {Object} options.petInfo - 宠物信息
 * @param {Object} options.dateRange - 日期范围 {start, end}
 * @param {Array} options.categories - 类别筛选
 * @param {boolean} options.includeImages - 是否包含图片信息
 * @param {boolean} options.downloadImages - 是否下载图片文件
 * @param {boolean} options.hideAmounts - 是否隐藏金额（隐私保护）
 */
export async function exportExpenseRecords(records, options = {}) {
  const {
    format = 'csv',
    filename = `expense-records-${new Date().toISOString().split('T')[0]}`,
    petInfo = {},
    dateRange = null,
    categories = [],
    includeImages = true,
    downloadImages = false,
    hideAmounts = false
  } = options;

  try {
    // 过滤日期范围
    let filteredRecords = records;
    if (dateRange && dateRange.start && dateRange.end) {
      filteredRecords = records.filter(record => {
        const recordDate = new Date(record.date || record.created_at);
        const startDate = new Date(dateRange.start);
        const endDate = new Date(dateRange.end);
        return recordDate >= startDate && recordDate <= endDate;
      });
    }

    // 过滤类别
    if (categories && categories.length > 0) {
      filteredRecords = filteredRecords.filter(record => 
        categories.includes(record.category)
      );
    }

    // 准备导出数据
    const exportData = prepareExpenseExportData(filteredRecords, petInfo, dateRange, {
      includeImages,
      hideAmounts,
      categories
    });

    if (format === 'csv') {
      await exportExpenseToCSV(exportData, filename);
    } else if (format === 'json') {
      await exportExpenseToJSON(exportData, filename);
    } else if (format === 'zip') {
      await exportExpenseToZipWithImages(exportData, filename, filteredRecords, downloadImages);
    } else {
      throw new Error(`不支持的导出格式: ${format}`);
    }

    const finalFilename = format === 'zip' ? `${filename}.zip` : `${filename}.${format}`;

    return {
      success: true,
      recordCount: filteredRecords.length,
      filename: finalFilename,
      format,
      totalAmount: hideAmounts ? '***' : filteredRecords.reduce((sum, record) => sum + parseFloat(record.amount || 0), 0),
      exportTime: new Date().toISOString()
    };
  } catch (error) {
    console.error('导出花费数据失败:', error);
    throw error;
  }
}

/**
 * 准备花费导出数据，标准化格式
 */
function prepareExpenseExportData(records, petInfo, dateRange, options = {}) {
  const { includeImages = true, hideAmounts = false, categories = [] } = options;
  
  const metadata = {
    exportDate: new Date().toISOString(),
    petId: petInfo.id || '',
    petName: petInfo.name || '',
    petBreed: petInfo.breed || '',
    petSpecies: petInfo.species || '',
    recordCount: records.length,
    dateRange: dateRange || {
      start: records.length > 0 ? records[records.length - 1].date : null,
      end: records.length > 0 ? records[0].date : null
    },
    currency: 'CNY', // 默认货币
    totalAmount: hideAmounts ? '***' : records.reduce((sum, record) => sum + parseFloat(record.amount || 0), 0),
    categories: categories.length > 0 ? categories : [...new Set(records.map(r => r.category))],
    exportOptions: {
      includeImages,
      hideAmounts
    },
    exportVersion: '1.0'
  };

  const processedRecords = records.map(record => {
    const baseRecord = {
      date: record.date || record.created_at?.split('T')[0],
      category: record.category,
      amount: {
        value: hideAmounts ? '***' : parseFloat(record.amount || 0),
        currency: record.currency || 'CNY',
        display: hideAmounts ? '***' : formatCurrency(record.amount)
      },
      description: record.description || '',
      notes: record.notes || '',
      createdAt: record.created_at,
      updatedAt: record.updated_at,
      id: record.id
    };

    // 处理图片信息
    if (includeImages) {
      const images = [];
      
      // 主图片
      if (record.image_url) {
        images.push({
          url: record.image_url,
          path: record.image_path,
          type: 'main'
        });
      }

      // 额外图片
      if (record.additional_images) {
        try {
          const additionalUrls = JSON.parse(record.additional_images);
          const additionalPaths = record.additional_image_paths ? 
            JSON.parse(record.additional_image_paths) : [];
          
          additionalUrls.forEach((url, index) => {
            images.push({
              url: url,
              path: additionalPaths[index] || '',
              type: 'additional'
            });
          });
        } catch (e) {
          console.warn('解析额外图片失败:', e);
        }
      }

      baseRecord.images = images;
    }

    return baseRecord;
  });

  return {
    metadata,
    records: processedRecords
  };
}

/**
 * 导出为CSV格式
 */
async function exportExpenseToCSV(exportData, filename) {
  // 准备CSV数据
  const csvData = exportData.records.map(record => {
    const baseData = {
      '日期': record.date,
      '类别': record.category,
      '金额': typeof record.amount.value === 'string' ? record.amount.value : record.amount.value.toFixed(2),
      '货币': record.amount.currency,
      '描述': record.description,
      '备注': record.notes,
      '记录时间': record.createdAt ? new Date(record.createdAt).toLocaleString('zh-CN') : '',
      '记录ID': record.id
    };

    // 如果包含图片信息，添加图片字段
    if (record.images && record.images.length > 0) {
      baseData['图片数量'] = record.images.length;
      baseData['主图片URL'] = record.images.find(img => img.type === 'main')?.url || '';
      baseData['所有图片URL'] = record.images.map(img => img.url).join(';');
    }

    return baseData;
  });

  // 添加元数据作为注释行
  const metadataComments = [
    `# 导出时间: ${new Date(exportData.metadata.exportDate).toLocaleString('zh-CN')}`,
    `# 宠物名称: ${exportData.metadata.petName}`,
    `# 宠物品种: ${exportData.metadata.petBreed}`,
    `# 记录数量: ${exportData.metadata.recordCount}`,
    `# 日期范围: ${exportData.metadata.dateRange.start} 至 ${exportData.metadata.dateRange.end}`,
    `# 总金额: ${exportData.metadata.totalAmount} ${exportData.metadata.currency}`,
    `# 包含类别: ${exportData.metadata.categories.join(', ')}`,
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
async function exportExpenseToJSON(exportData, filename) {
  const jsonString = JSON.stringify(exportData, null, 2);
  const blob = new Blob([jsonString], { type: 'application/json;charset=utf-8;' });
  saveAs(blob, `${filename}.json`);
}

/**
 * 导出为ZIP格式（包含图片）
 */
async function exportExpenseToZipWithImages(exportData, filename, records, downloadImages = false) {
  console.log('开始ZIP导出:', { filename, recordCount: records.length, downloadImages });

  const zip = new JSZip();

  // 添加数据文件
  const jsonString = JSON.stringify(exportData, null, 2);
  zip.file(`${filename}.json`, jsonString);
  console.log('已添加数据文件到ZIP');

  // 如果需要下载图片
  if (downloadImages) {
    // 创建图片文件夹
    const imagesFolder = zip.folder('images');

    // 下载并添加图片
    let imageCount = 0;
    const downloadPromises = [];

    for (const record of records) {
      const images = [];

      // 收集所有图片URL
      if (record.image_url) {
        images.push({ url: record.image_url, type: 'main', recordId: record.id });
      }

      if (record.additional_images) {
        try {
          const additionalUrls = JSON.parse(record.additional_images);
          additionalUrls.forEach((url, index) => {
            images.push({ url: url, type: `additional_${index}`, recordId: record.id });
          });
        } catch (e) {
          console.warn('解析额外图片失败:', e);
        }
      }

      // 下载图片
      for (const image of images) {
        imageCount++;
        const imageName = `record_${image.recordId}_${image.type}`;
        const imagePromise = downloadImageToZip(image.url, imageName, imagesFolder);
        downloadPromises.push(imagePromise);
      }
    }

    console.log(`准备下载 ${imageCount} 张图片`);

    // 等待所有图片下载完成
    const results = await Promise.allSettled(downloadPromises);
    const successCount = results.filter(r => r.status === 'fulfilled').length;
    const failCount = results.filter(r => r.status === 'rejected').length;

    console.log(`图片下载完成: 成功 ${successCount}, 失败 ${failCount}`);

    // 添加下载统计文件
    const downloadStats = {
      totalImages: imageCount,
      successCount,
      failCount,
      downloadTime: new Date().toISOString()
    };
    zip.file('download_stats.json', JSON.stringify(downloadStats, null, 2));
  }

  // 生成ZIP文件
  console.log('生成ZIP文件...');
  const zipBlob = await zip.generateAsync({ type: 'blob' });
  saveAs(zipBlob, `${filename}.zip`);
  console.log('ZIP文件导出完成');
}

/**
 * 下载图片到ZIP文件
 */
async function downloadImageToZip(imageUrl, imageName, folder) {
  try {
    console.log(`开始下载图片: ${imageName} from ${imageUrl}`);

    const response = await fetch(imageUrl, {
      mode: 'cors',
      credentials: 'omit'
    });

    if (!response.ok) {
      throw new Error(`HTTP error! status: ${response.status}`);
    }

    const blob = await response.blob();
    const extension = getImageExtension(imageUrl, blob.type);
    const finalName = `${imageName}.${extension}`;

    folder.file(finalName, blob);

    console.log(`图片下载成功: ${finalName} (${blob.size} bytes)`);
    return { success: true, name: finalName, size: blob.size };
  } catch (error) {
    console.error(`图片下载失败: ${imageUrl}`, error);

    // 创建错误日志文件
    const errorInfo = `下载失败: ${error.message}\n原始URL: ${imageUrl}\n时间: ${new Date().toISOString()}`;
    folder.file(`${imageName}_error.txt`, errorInfo);

    return { success: false, name: imageName, error: error.message };
  }
}

/**
 * 获取图片扩展名
 */
function getImageExtension(url, mimeType) {
  // 首先尝试从MIME类型获取
  if (mimeType) {
    const mimeToExt = {
      'image/jpeg': 'jpg',
      'image/jpg': 'jpg',
      'image/png': 'png',
      'image/gif': 'gif',
      'image/webp': 'webp',
      'image/svg+xml': 'svg'
    };
    if (mimeToExt[mimeType]) {
      return mimeToExt[mimeType];
    }
  }

  // 从URL获取扩展名
  const urlExt = url.split('.').pop()?.toLowerCase();
  if (urlExt && ['jpg', 'jpeg', 'png', 'gif', 'webp', 'svg'].includes(urlExt)) {
    return urlExt;
  }

  // 默认为jpg
  return 'jpg';
}

/**
 * 格式化货币显示
 */
function formatCurrency(amount) {
  const num = parseFloat(amount || 0);
  return `¥${num.toFixed(2)}`;
}

/**
 * 导入花费记录数据
 * @param {File} file - 上传的文件
 * @param {string} petId - 宠物ID
 * @param {Object} options - 导入选项
 */
export async function importExpenseRecords(file, petId, options = {}) {
  const {
    skipDuplicates = true,
    validateData = true,
    batchSize = 50
  } = options;

  try {
    const fileExtension = file.name.split('.').pop().toLowerCase();
    let parsedData;

    if (fileExtension === 'csv') {
      parsedData = await parseExpenseCSVFile(file);
    } else if (fileExtension === 'json') {
      parsedData = await parseExpenseJSONFile(file);
    } else {
      throw new Error(`不支持的文件格式: ${fileExtension}`);
    }

    // 数据验证
    if (validateData) {
      const validationResult = validateExpenseImportData(parsedData);
      if (!validationResult.isValid) {
        throw new Error(`数据验证失败: ${validationResult.errors.join(', ')}`);
      }
    }

    // 检查重复记录
    let recordsToImport = parsedData;
    if (skipDuplicates) {
      recordsToImport = await filterDuplicateExpenseRecords(parsedData, petId);
    }

    // 批量导入
    const importResult = await batchImportExpenseRecords(recordsToImport, petId, batchSize);

    return {
      success: true,
      totalRecords: parsedData.length,
      importedRecords: importResult.successCount,
      skippedRecords: parsedData.length - recordsToImport.length,
      errors: importResult.errors
    };
  } catch (error) {
    console.error('导入花费数据失败:', error);
    throw error;
  }
}

/**
 * 解析花费CSV文件
 */
function parseExpenseCSVFile(file) {
  return new Promise((resolve, reject) => {
    Papa.parse(file, {
      header: true,
      skipEmptyLines: true,
      encoding: 'utf-8',
      comments: '#', // 跳过以#开头的注释行
      delimiter: ',',
      quoteChar: '"',
      escapeChar: '"',
      transformHeader: (header) => {
        return header.trim().replace(/^["']|["']$/g, '');
      },
      complete: (results) => {
        const criticalErrors = results.errors.filter(error =>
          error.type === 'Delimiter' || error.type === 'Quotes'
        );

        if (criticalErrors.length > 0) {
          reject(new Error(`CSV解析错误: ${criticalErrors.map(e => e.message).join(', ')}`));
          return;
        }

        try {
          const records = results.data
            .filter(row => {
              return row && typeof row === 'object' &&
                     (row['日期'] || row['date']) &&
                     (row['金额'] || row['amount']) &&
                     (row['类别'] || row['category']);
            })
            .map(row => {
              const dateStr = row['日期'] || row['date'] || '';
              const amount = parseFloat(row['金额'] || row['amount'] || 0);
              const category = row['类别'] || row['category'] || '';
              const description = row['描述'] || row['description'] || '';
              const notes = row['备注'] || row['notes'] || '';
              const currency = row['货币'] || row['currency'] || 'CNY';

              // 标准化日期格式
              let normalizedDate = '';
              try {
                const date = new Date(dateStr);
                if (!isNaN(date.getTime())) {
                  normalizedDate = date.toISOString().split('T')[0];
                }
              } catch (e) {
                console.warn('日期格式转换失败:', dateStr);
                normalizedDate = dateStr;
              }

              return {
                date: normalizedDate,
                amount: amount,
                category: category,
                description: description,
                notes: notes,
                currency: currency
              };
            })
            .filter(record => {
              const isValid = record.date && record.amount >= 0 && record.category;
              if (!isValid) {
                console.warn('过滤无效记录:', record);
              }
              return isValid;
            });

          console.log(`花费CSV解析完成，有效记录数: ${records.length}`);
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
 * 解析花费JSON文件
 */
function parseExpenseJSONFile(file) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = (e) => {
      try {
        const jsonData = JSON.parse(e.target.result);

        // 检查是否是标准导出格式
        if (jsonData.metadata && jsonData.records) {
          // 标准格式
          const records = jsonData.records.map(record => {
            let amount = 0;

            // 处理不同的amount格式
            if (typeof record.amount === 'object' && record.amount !== null) {
              amount = record.amount.value || 0;
            } else if (typeof record.amount === 'number') {
              amount = record.amount;
            }

            return {
              date: record.date,
              amount: amount,
              category: record.category,
              description: record.description || '',
              notes: record.notes || '',
              currency: record.amount?.currency || 'CNY'
            };
          }).filter(record => record.amount >= 0 && record.category);

          console.log(`花费JSON解析完成，有效记录数: ${records.length}`);
          resolve(records);
        } else if (Array.isArray(jsonData)) {
          // 简单数组格式
          const validRecords = jsonData.filter(record =>
            record.date && (record.amount >= 0) && record.category
          );
          console.log(`花费JSON数组解析完成，有效记录数: ${validRecords.length}`);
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
 * 验证花费导入数据
 */
function validateExpenseImportData(records) {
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

    // 验证金额
    if (record.amount === undefined || record.amount === null) {
      errors.push(`第${index + 1}行: 缺少金额数据`);
    } else if (isNaN(parseFloat(record.amount)) || parseFloat(record.amount) < 0) {
      errors.push(`第${index + 1}行: 金额数据无效`);
    }

    // 验证类别
    if (!record.category || record.category.trim() === '') {
      errors.push(`第${index + 1}行: 缺少类别信息`);
    }
  });

  return {
    isValid: errors.length === 0,
    errors
  };
}

/**
 * 过滤重复花费记录
 */
async function filterDuplicateExpenseRecords(records, petId) {
  try {
    // 获取现有记录的日期和金额组合
    const { data: existingRecords, error } = await supabase
      .from('expense_records')
      .select('date, amount, category')
      .eq('pet_id', petId);

    if (error) throw error;

    // 创建现有记录的唯一标识集合
    const existingKeys = new Set(existingRecords.map(r => {
      const date = new Date(r.date);
      const normalizedDate = date.toISOString().split('T')[0];
      return `${normalizedDate}-${r.amount}-${r.category}`;
    }));

    console.log('现有花费记录标识:', Array.from(existingKeys));

    const filteredRecords = records.filter(record => {
      const recordDate = new Date(record.date);
      const normalizedDate = recordDate.toISOString().split('T')[0];
      const recordKey = `${normalizedDate}-${record.amount}-${record.category}`;
      const isDuplicate = existingKeys.has(recordKey);

      if (isDuplicate) {
        console.log(`跳过重复花费记录: ${recordKey}`);
      }

      return !isDuplicate;
    });

    console.log(`原始花费记录数: ${records.length}, 过滤后记录数: ${filteredRecords.length}`);
    return filteredRecords;
  } catch (error) {
    console.error('检查重复花费记录失败:', error);
    // 如果检查失败，返回所有记录
    return records;
  }
}

/**
 * 批量导入花费记录
 */
async function batchImportExpenseRecords(records, petId, batchSize) {
  const results = {
    successCount: 0,
    errors: []
  };

  // 获取当前用户信息
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) {
    throw new Error('用户未登录');
  }

  for (let i = 0; i < records.length; i += batchSize) {
    const batch = records.slice(i, i + batchSize);

    try {
      const insertData = batch.map(record => ({
        user_id: user.id,
        pet_id: petId,
        category: record.category,
        amount: record.amount,
        currency: record.currency || 'CNY',
        date: record.date,
        description: record.description || null,
        notes: record.notes || null
      }));

      const { error } = await supabase
        .from('expense_records')
        .insert(insertData);

      if (error) throw error;

      results.successCount += batch.length;
    } catch (error) {
      console.error(`花费记录批次 ${Math.floor(i / batchSize) + 1} 导入失败:`, error);
      results.errors.push(`批次 ${Math.floor(i / batchSize) + 1}: ${error.message}`);
    }
  }

  return results;
}

/**
 * 解析CSV数据
 * @param {string} csvContent - CSV文件内容
 * @returns {Array} 解析后的数据数组
 */
export function parseCSVData(csvContent) {
  return new Promise((resolve, reject) => {
    Papa.parse(csvContent, {
      header: true,
      skipEmptyLines: true,
      complete: (results) => {
        if (results.errors.length > 0) {
          reject(new Error('CSV解析错误: ' + results.errors[0].message));
          return;
        }

        const data = results.data.map((row, index) => ({
          id: `import_${index}`,
          date: row['日期'] || row['date'] || '',
          category: row['类别'] || row['category'] || '',
          amount: parseFloat(row['金额'] || row['amount'] || 0),
          description: row['描述'] || row['description'] || '',
          images: row['图片URL'] ? [row['图片URL']] : [],
          originalRow: index + 1
        }));

        resolve(data);
      },
      error: (error) => {
        reject(new Error('CSV解析失败: ' + error.message));
      }
    });
  });
}

/**
 * 解析JSON数据
 * @param {string} jsonContent - JSON文件内容
 * @returns {Array} 解析后的数据数组
 */
export function parseJSONData(jsonContent) {
  try {
    const jsonData = JSON.parse(jsonContent);

    let records = [];
    if (jsonData.records && Array.isArray(jsonData.records)) {
      records = jsonData.records;
    } else if (Array.isArray(jsonData)) {
      records = jsonData;
    } else {
      throw new Error('JSON格式不正确: 需要records数组或直接的数组格式');
    }

    const data = records.map((record, index) => {
      // 修复金额解析逻辑
      let amount = 0;
      if (typeof record.amount === 'object' && record.amount !== null) {
        // 处理导出格式的amount对象 {value: 100, currency: 'CNY'}
        const amountValue = record.amount.value;
        if (typeof amountValue === 'string' && amountValue === '***') {
          // 隐私模式下的金额，无法进行重复检测，设为0
          amount = 0;
        } else {
          amount = parseFloat(amountValue || 0);
        }
      } else if (typeof record.amount === 'number') {
        amount = record.amount;
      } else if (typeof record.amount === 'string') {
        amount = parseFloat(record.amount) || 0;
      }

      return {
        id: record.id || `import_${index}`,
        originalId: record.id || null, // 保存原始ID用于重复检测
        date: record.date || record.created_at || '',
        category: record.category || '',
        amount: amount,
        description: record.description || record.note || '',
        images: record.images || [],
        originalRow: index + 1,
        hasOriginalId: !!record.id // 标记是否有原始ID
      };
    });

    return data;
  } catch (error) {
    throw new Error('JSON解析失败: ' + error.message);
  }
}

/**
 * 验证导入数据完整性
 * @param {Array} data - 待验证的数据数组
 * @returns {Object} 验证结果 {isValid, errors}
 */
export function validateImportData(data) {
  const errors = [];
  const validCategories = ['用品', '医疗', '美容', '食物', '玩具', '其他'];

  data.forEach((record, index) => {
    const row = index + 1;

    // 验证必填字段
    if (!record.date) {
      errors.push({ row, field: 'date', message: '日期不能为空' });
    }

    if (!record.category) {
      errors.push({ row, field: 'category', message: '类别不能为空' });
    }

    if (record.amount === undefined || record.amount === null) {
      errors.push({ row, field: 'amount', message: '金额不能为空' });
    }

    // 验证数据格式
    if (record.date && !isValidDate(record.date)) {
      errors.push({ row, field: 'date', message: '日期格式不正确' });
    }

    if (record.amount !== undefined && record.amount !== null) {
      if (isNaN(record.amount) || record.amount < 0) {
        errors.push({ row, field: 'amount', message: '金额必须为非负数' });
      }

      // 检查小数位数
      const decimalPlaces = (record.amount.toString().split('.')[1] || '').length;
      if (decimalPlaces > 2) {
        errors.push({ row, field: 'amount', message: '金额最多支持两位小数' });
      }
    }

    if (record.category && !validCategories.includes(record.category)) {
      errors.push({
        row,
        field: 'category',
        message: `无效的类别"${record.category}"，支持的类别：${validCategories.join('、')}`
      });
    }
  });

  return {
    isValid: errors.length === 0,
    errors
  };
}

/**
 * 验证日期格式
 * @param {string} dateString - 日期字符串
 * @returns {boolean} 是否为有效日期
 */
function isValidDate(dateString) {
  // 支持多种日期格式
  const dateFormats = [
    /^\d{4}-\d{2}-\d{2}$/, // YYYY-MM-DD
    /^\d{4}\/\d{2}\/\d{2}$/, // YYYY/MM/DD
    /^\d{2}\/\d{2}\/\d{4}$/, // MM/DD/YYYY
    /^\d{2}-\d{2}-\d{4}$/, // MM-DD-YYYY
  ];

  const isFormatValid = dateFormats.some(format => format.test(dateString));
  if (!isFormatValid) return false;

  const date = new Date(dateString);
  return date instanceof Date && !isNaN(date.getTime());
}

/**
 * 数据清洗和标准化
 * @param {Array} data - 原始数据数组
 * @returns {Array} 清洗后的数据数组
 */
export function cleanImportData(data) {
  return data.map(record => {
    const cleaned = { ...record };

    // 清洗日期格式
    if (cleaned.date) {
      cleaned.date = standardizeDate(cleaned.date);
    }

    // 清洗金额数据
    if (cleaned.amount !== undefined && cleaned.amount !== null) {
      cleaned.amount = standardizeAmount(cleaned.amount);
    }

    // 清洗类别
    if (cleaned.category) {
      cleaned.category = mapCategory(cleaned.category.toString().trim());
    }

    // 清洗描述
    if (cleaned.description) {
      cleaned.description = cleaned.description.toString().trim();
    }

    return cleaned;
  });
}

/**
 * 花费类别映射
 * @param {string} category - 原始类别名称
 * @returns {string} 映射后的标准类别名称
 */
export function mapCategory(category) {
  const categoryMap = {
    // 中文映射
    '食品': '用品',
    '食物': '用品',
    '粮食': '用品',
    '零食': '用品',
    '医疗费': '医疗',
    '看病': '医疗',
    '治疗': '医疗',
    '药品': '医疗',
    '疫苗': '医疗',
    '洗澡': '美容',
    '护理': '美容',
    '修剪': '美容',
    '造型': '美容',
    '玩具': '玩具',
    '用品': '用品',
    '其它': '其他',
    '其他': '其他',

    // 英文映射
    'food': '用品',
    'medical': '医疗',
    'grooming': '美容',
    'beauty': '美容',
    'toy': '玩具',
    'toys': '玩具',
    'supplies': '用品',
    'other': '其他',
    'others': '其他'
  };

  const normalizedCategory = category?.toString().toLowerCase().trim();

  // 直接匹配
  for (const [key, value] of Object.entries(categoryMap)) {
    if (key.toLowerCase() === normalizedCategory) {
      return value;
    }
  }

  // 模糊匹配
  if (normalizedCategory.includes('食') || normalizedCategory.includes('food')) {
    return '用品';
  }
  if (normalizedCategory.includes('医') || normalizedCategory.includes('medical')) {
    return '医疗';
  }
  if (normalizedCategory.includes('美') || normalizedCategory.includes('洗') || normalizedCategory.includes('grooming')) {
    return '美容';
  }
  if (normalizedCategory.includes('玩') || normalizedCategory.includes('toy')) {
    return '玩具';
  }

  return category; // 无法映射时返回原值
}

/**
 * 标准化日期格式为ISO格式
 * @param {string} dateString - 原始日期字符串
 * @returns {string} ISO格式日期字符串
 */
function standardizeDate(dateString) {
  try {
    const date = new Date(dateString);
    if (isNaN(date.getTime())) {
      return dateString; // 无法解析时返回原值
    }
    return date.toISOString().split('T')[0]; // YYYY-MM-DD格式
  } catch (error) {
    return dateString;
  }
}

/**
 * 标准化金额数据
 * @param {any} amount - 原始金额数据
 * @returns {number} 标准化后的金额
 */
function standardizeAmount(amount) {
  if (typeof amount === 'number') {
    return Math.round(amount * 100) / 100; // 保留两位小数
  }

  if (typeof amount === 'string') {
    // 移除货币符号和空白字符
    const cleanAmount = amount.replace(/[¥$€£,\s]/g, '');
    const parsed = parseFloat(cleanAmount);

    if (isNaN(parsed)) {
      return 0;
    }

    return Math.round(parsed * 100) / 100;
  }

  return 0;
}

/**
 * 重复数据检测算法
 * @param {Array} importData - 导入的数据
 * @param {Array} existingData - 现有数据（可选）
 * @returns {Object} 检测结果 {duplicates, internalDuplicates}
 */
export async function detectDuplicateRecords(importData, existingData = []) {
  console.log('开始重复检测，导入数据:', importData.length, '现有数据:', existingData.length);

  const duplicates = []; // 与现有数据重复的记录索引
  const internalDuplicates = []; // 导入数据内部重复的记录索引
  const duplicateDetails = []; // 重复详情

  // 创建现有数据的哈希表 - 支持ID和内容双重检测
  const existingRecordsByID = new Map(); // 基于ID的映射
  const existingRecordsByContent = new Map(); // 基于内容的映射

  existingData.forEach(record => {
    // 如果有ID，建立ID映射
    if (record.id) {
      existingRecordsByID.set(record.id, record);
    }

    // 建立内容映射
    const contentKey = createRecordKey(record);
    existingRecordsByContent.set(contentKey, record);
  });

  console.log('现有记录ID映射:', existingRecordsByID.size);
  console.log('现有记录内容映射:', existingRecordsByContent.size);

  // 创建导入数据的哈希表用于检测内部重复
  const importRecordsByID = new Map();
  const importRecordsByContent = new Map();

  importData.forEach((record, index) => {
    let isDuplicate = false;
    let duplicateReason = '';
    let duplicateWith = null;

    console.log(`检查记录 ${index}:`, {
      id: record.id,
      originalId: record.originalId,
      hasOriginalId: record.hasOriginalId,
      date: record.date,
      category: record.category,
      amount: record.amount
    });

    // 优先使用ID检测重复（如果导入记录有原始ID）
    if (record.hasOriginalId && record.originalId) {
      console.log(`使用ID检测: ${record.originalId}`);
      if (existingRecordsByID.has(record.originalId)) {
        isDuplicate = true;
        duplicateReason = '记录重复！';
        duplicateWith = existingRecordsByID.get(record.originalId);
        console.log('发现ID重复:', record.originalId);
      } else if (importRecordsByID.has(record.originalId)) {
        isDuplicate = true;
        duplicateReason = '导入数据内ID重复';
        duplicateWith = importRecordsByID.get(record.originalId);
        internalDuplicates.push(index);
        console.log('发现导入数据内ID重复:', record.originalId);
      } else {
        importRecordsByID.set(record.originalId, record);
      }
    }

    // 如果ID检测没有发现重复，使用内容检测
    if (!isDuplicate) {
      const contentKey = createRecordKey(record);
      console.log(`使用内容检测: ${contentKey}`);
      if (existingRecordsByContent.has(contentKey)) {
        isDuplicate = true;
        duplicateReason = '记录重复！';
        duplicateWith = existingRecordsByContent.get(contentKey);
        console.log('发现内容重复:', contentKey);
      } else if (importRecordsByContent.has(contentKey)) {
        isDuplicate = true;
        duplicateReason = '导入数据内容重复';
        duplicateWith = importRecordsByContent.get(contentKey);
        internalDuplicates.push(index);
        console.log('发现导入数据内容重复:', contentKey);
      } else {
        importRecordsByContent.set(contentKey, record);
      }
    }

    if (isDuplicate) {
      duplicates.push(index);
      duplicateDetails.push({
        index,
        record,
        reason: duplicateReason,
        duplicateWith
      });
      console.log(`记录 ${index} 标记为重复:`, duplicateReason);
    }
  });

  const result = {
    duplicates,
    internalDuplicates,
    totalDuplicates: [...new Set([...duplicates, ...internalDuplicates])],
    duplicateDetails
  };

  console.log('重复检测完成:', result);
  return result;
}

/**
 * 创建记录的唯一键
 * @param {Object} record - 记录对象
 * @returns {string} 唯一键
 */
function createRecordKey(record) {
  // 使用日期、类别、金额组合作为唯一键
  // 统一格式：日期标准化为YYYY-MM-DD，金额保留2位小数
  let normalizedDate = '';
  if (record.date) {
    try {
      const date = new Date(record.date);
      if (!isNaN(date.getTime())) {
        normalizedDate = date.toISOString().split('T')[0];
      } else {
        normalizedDate = record.date;
      }
    } catch (e) {
      normalizedDate = record.date;
    }
  }

  const category = record.category || '';
  const amount = parseFloat(record.amount || 0);

  // 使用与filterDuplicateExpenseRecords相同的格式
  return `${normalizedDate}-${amount.toFixed(2)}-${category}`;
}
