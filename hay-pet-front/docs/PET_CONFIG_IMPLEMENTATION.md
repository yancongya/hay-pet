# Hay!Pet 宠物配置文件简化实现方案

> 简化版宠物类型和种类管理方案，专注于基本的配置文件和图片获取功能。

## 📋 功能概述

### 核心目标
- 通过简单的配置文件管理宠物类型和种类
- 从指定位置获取图片文件
- 提供基础的选择功能

### 主要特性
- 🎯 **简单配置**: 通过简化的 JSON 配置文件管理宠物数据
- 🖼️ **图片获取**: 从指定目录获取图片文件
- 🔧 **基础功能**: 提供类型和种类的基本选择功能

## 🏗️ 纯前端动态扫描架构

### 核心优势
- ✅ **零配置管理**: 无需手动维护配置文件，完全基于文件扫描
- ✅ **构建时优化**: 利用 Vite 的 `import.meta.glob` 在构建时预处理
- ✅ **类型安全**: 完整的 TypeScript 支持和类型推导
- ✅ **热更新**: 开发时添加图片文件即可实时更新
- ✅ **生产就绪**: 构建后无运行时开销，性能优异
- ✅ **智能解析**: 支持中英文混合命名和复杂品种名称

### 目录结构
```
src/
├── assets/
│   └── images/
│       └── pets/
│           ├── types/           # 宠物类型图片文件夹
│           │   ├── 猫咪.png     # 中文类型名
│           │   ├── 狗狗.jpg     # 支持多种格式
│           │   ├── 鸟类.webp    # 现代图片格式
│           │   ├── 兔子.png
│           │   ├── cat.png      # 英文类型名
│           │   └── dog.svg      # 矢量图支持
│           └── breeds/          # 宠物品种图片文件夹
│               ├── 猫咪_英国短毛猫.png
│               ├── 猫咪_布偶猫.jpg
│               ├── 猫咪_橘色田园猫.webp    # 复杂品种名
│               ├── 狗狗_金毛寻回犬.png
│               ├── 狗狗_西伯利亚哈士奇.png
│               ├── 鸟类_虎皮鹦鹉.png
│               ├── 鸟类_金丝雀.jpg
│               ├── cat_persian.png        # 英文命名
│               ├── cat_ragdoll.webp
│               └── dog_golden_retriever.png
├── components/
│   └── pet/
│       └── PetSelector.vue      # 智能宠物选择器组件
├── composables/
│   └── usePetConfig.js          # 动态配置管理 Composable
└── utils/
    └── petConfigScanner.js      # 高级配置扫描工具
```

### 智能文件命名规则
- **类型图片**: `{类型名称}.{ext}` 
  - 中文: `猫咪.png`, `狗狗.jpg`, `鸟类.webp`
  - 英文: `cat.png`, `dog.jpg`, `bird.webp`
  - 混合: `宠物鱼.png`, `pet_fish.jpg`

- **品种图片**: `{类型名称}_{品种名称}.{ext}`
  - 中文: `猫咪_英国短毛猫.png`, `狗狗_金毛寻回犬.jpg`
  - 英文: `cat_persian.png`, `dog_golden_retriever.jpg`
  - 混合: `猫咪_persian.png`, `dog_金毛.jpg`
  - 复杂: `鸟类_虎皮鹦鹉_蓝色变种.png`

- **支持格式**: `.png`, `.jpg`, `.jpeg`, `.webp`, `.svg`, `.avif`
- **命名容错**: 自动处理空格、特殊字符和大小写

## 📄 智能动态配置生成逻辑

### 扫描处理流程
```mermaid
graph TD
    A[启动扫描] --> B[扫描 types 目录]
    B --> C[解析类型文件名]
    C --> D[生成类型配置]
    D --> E[扫描 breeds 目录]
    E --> F[解析品种文件名]
    F --> G[建立类型-品种关联]
    G --> H[生成完整配置]
    H --> I[缓存配置数据]
    I --> J[返回配置对象]
```

### 智能解析规则
1. **类型识别**: 从文件名提取类型信息
2. **品种匹配**: 根据前缀匹配对应类型
3. **ID生成**: 自动生成唯一标识符
4. **路径处理**: 自动处理图片路径
5. **容错处理**: 处理命名不规范的文件

### 生成配置示例
```javascript
// 基于实际文件扫描生成的配置
const dynamicConfig = {
  version: '2.0.0',
  lastScanTime: '2024-01-15T10:30:00.000Z',
  scanInfo: {
    totalTypes: 4,
    totalBreeds: 12,
    supportedFormats: ['png', 'jpg', 'jpeg', 'webp', 'svg', 'avif'],
    typesWithBreeds: 3,
    typesWithoutBreeds: 1
  },
  petTypes: [
    {
      id: 'cat_猫咪',
      name: '猫咪',
      displayName: '猫咪 🐱',
      image: '/src/assets/images/pets/types/猫咪.png',
      englishName: 'cat',
      description: '温顺可爱的家庭伴侣',
      breeds: [
        {
          id: 'british_shorthair',
          name: '英国短毛猫',
          image: '/src/assets/images/pets/breeds/猫咪_英国短毛猫.png',
          description: '圆脸短毛，性格温和',
          popularity: 5,
          characteristics: ['温和', '安静', '适合家庭']
        },
        {
          id: 'ragdoll',
          name: '布偶猫',
          image: '/src/assets/images/pets/breeds/猫咪_布偶猫.jpg',
          description: '大型长毛猫，性格温顺',
          popularity: 5,
          characteristics: ['温顺', '粘人', '长毛']
        },
        {
          id: 'orange_tabby',
          name: '橘色田园猫',
          image: '/src/assets/images/pets/breeds/猫咪_橘色田园猫.webp',
          description: '活泼好动的橘猫',
          popularity: 4,
          characteristics: ['活泼', '亲人', '易胖']
        }
      ]
    },
    {
      id: 'dog_狗狗',
      name: '狗狗',
      displayName: '狗狗 🐕',
      image: '/src/assets/images/pets/types/狗狗.jpg',
      englishName: 'dog',
      description: '忠诚友好的人类朋友',
      breeds: [
        {
          id: 'golden_retriever',
          name: '金毛寻回犬',
          image: '/src/assets/images/pets/breeds/狗狗_金毛寻回犬.png',
          description: '温和友善，适合家庭',
          popularity: 5,
          characteristics: ['友善', '聪明', '易训练']
        },
        {
          id: 'siberian_husky',
          name: '西伯利亚哈士奇',
          image: '/src/assets/images/pets/breeds/狗狗_西伯利亚哈士奇.png',
          description: '精力充沛，需要大量运动',
          popularity: 4,
          characteristics: ['活跃', '独立', '耐寒']
        }
      ]
    },
    {
      id: 'bird_鸟类',
      name: '鸟类',
      displayName: '鸟类 🐦',
      image: '/src/assets/images/pets/types/鸟类.webp',
      englishName: 'bird',
      description: '色彩斑斓的飞行伙伴',
      breeds: [
        {
          id: 'budgerigar',
          name: '虎皮鹦鹉',
          image: '/src/assets/images/pets/breeds/鸟类_虎皮鹦鹉.png',
          description: '小型鹦鹉，容易饲养',
          popularity: 4,
          characteristics: ['活泼', '会说话', '群居']
        },
        {
          id: 'canary',
          name: '金丝雀',
          image: '/src/assets/images/pets/breeds/鸟类_金丝雀.jpg',
          description: '歌声优美的小鸟',
          popularity: 3,
          characteristics: ['歌声美', '小巧', '温和']
        }
      ]
    },
    {
      id: 'rabbit_兔子',
      name: '兔子',
      displayName: '兔子 🐰',
      image: '/src/assets/images/pets/types/兔子.png',
      englishName: 'rabbit',
      description: '温顺安静的毛茸伙伴',
      breeds: [] // 暂无品种图片
    }
  ],
  metadata: {
    generatedBy: 'petConfigScanner',
    scanPath: '/src/assets/images/pets/',
    cacheKey: 'pet_config_v2_' + Date.now(),
    validUntil: Date.now() + (24 * 60 * 60 * 1000) // 24小时缓存
  }
}
```
```

## 🔧 高级动态扫描实现

### 1. 智能配置扫描器 (petConfigScanner.js)

```javascript
// utils/petConfigScanner.js
/**
 * 高级宠物配置扫描器
 * 支持多种文件格式、智能命名解析、缓存优化
 */

// 支持的图片格式
const SUPPORTED_FORMATS = ['png', 'jpg', 'jpeg', 'webp', 'svg', 'avif']
const FORMAT_PATTERN = `\\.(${SUPPORTED_FORMATS.join('|')})$`

/**
 * 扫描宠物类型图片
 * @returns {Object} 类型图片映射
 */
export const scanPetTypes = () => {
  // 使用 Vite 的 import.meta.glob 扫描类型图片
  const typeImages = import.meta.glob(
    '/src/assets/images/pets/types/**/*.(png|jpg|jpeg|webp|svg|avif)',
    { 
      eager: true,
      as: 'url'
    }
  )
  
  const types = new Map()
  
  Object.entries(typeImages).forEach(([path, url]) => {
    const parsed = parseTypeFilename(path)
    if (parsed) {
      types.set(parsed.id, {
        id: parsed.id,
        name: parsed.name,
        displayName: parsed.displayName,
        englishName: parsed.englishName,
        image: url,
        originalPath: path,
        format: parsed.format,
        breeds: []
      })
    }
  })
  
  return types
}

/**
 * 扫描宠物品种图片
 * @returns {Array} 品种图片数组
 */
export const scanPetBreeds = () => {
  // 扫描品种图片
  const breedImages = import.meta.glob(
    '/src/assets/images/pets/breeds/**/*.(png|jpg|jpeg|webp|svg|avif)',
    { 
      eager: true,
      as: 'url'
    }
  )
  
  const breeds = []
  
  Object.entries(breedImages).forEach(([path, url]) => {
    const parsed = parseBreedFilename(path)
    if (parsed) {
      breeds.push({
        id: parsed.id,
        name: parsed.name,
        typeId: parsed.typeId,
        typeName: parsed.typeName,
        image: url,
        originalPath: path,
        format: parsed.format,
        description: generateDescription(parsed.name),
        popularity: calculatePopularity(parsed.name),
        characteristics: generateCharacteristics(parsed.name)
      })
    }
  })
  
  return breeds
}

/**
 * 智能解析类型文件名
 * @param {string} filePath - 文件路径
 * @returns {Object|null} 解析结果
 */
export const parseTypeFilename = (filePath) => {
  try {
    // 提取文件名（不含扩展名）
    const fileName = filePath.split('/').pop()
    const nameWithoutExt = fileName.replace(new RegExp(FORMAT_PATTERN, 'i'), '')
    const format = fileName.match(new RegExp(FORMAT_PATTERN, 'i'))?.[1]?.toLowerCase()
    
    if (!nameWithoutExt || !format) return null
    
    // 清理文件名
    const cleanName = cleanFileName(nameWithoutExt)
    
    // 生成ID和显示名
    const id = generateTypeId(cleanName)
    const { name, englishName, displayName } = parseTypeName(cleanName)
    
    return {
      id,
      name,
      englishName,
      displayName,
      format,
      originalName: nameWithoutExt
    }
  } catch (error) {
    console.warn('解析类型文件名失败:', filePath, error)
    return null
  }
}

/**
 * 智能解析品种文件名
 * @param {string} filePath - 文件路径
 * @returns {Object|null} 解析结果
 */
export const parseBreedFilename = (filePath) => {
  try {
    const fileName = filePath.split('/').pop()
    const nameWithoutExt = fileName.replace(new RegExp(FORMAT_PATTERN, 'i'), '')
    const format = fileName.match(new RegExp(FORMAT_PATTERN, 'i'))?.[1]?.toLowerCase()
    
    if (!nameWithoutExt || !format) return null
    
    // 分割类型和品种
    const parts = nameWithoutExt.split('_')
    if (parts.length < 2) return null
    
    const typeName = cleanFileName(parts[0])
    const breedName = cleanFileName(parts.slice(1).join('_'))
    
    const typeId = generateTypeId(typeName)
    const breedId = generateBreedId(breedName)
    
    return {
      id: breedId,
      name: breedName,
      typeId,
      typeName,
      format,
      originalName: nameWithoutExt
    }
  } catch (error) {
    console.warn('解析品种文件名失败:', filePath, error)
    return null
  }
}

/**
 * 生成类型ID
 * @param {string} name - 类型名称
 * @returns {string} 类型ID
 */
export const generateTypeId = (name) => {
  // 检测是否为英文
  const isEnglish = /^[a-zA-Z\s_-]+$/.test(name)
  
  if (isEnglish) {
    return name.toLowerCase().replace(/[\s_-]+/g, '_')
  } else {
    // 中文或混合，使用拼音或保持原样
    const englishPart = name.match(/[a-zA-Z]+/g)?.join('_').toLowerCase()
    const chinesePart = name.replace(/[a-zA-Z\s_-]/g, '')
    
    if (englishPart && chinesePart) {
      return `${englishPart}_${chinesePart}`
    } else if (englishPart) {
      return englishPart
    } else {
      return chinesePart
    }
  }
}

/**
 * 生成品种ID
 * @param {string} name - 品种名称
 * @returns {string} 品种ID
 */
export const generateBreedId = (name) => {
  // 简化处理，移除特殊字符并转换为小写
  return name
    .replace(/[\s_-]+/g, '_')
    .replace(/[^\w\u4e00-\u9fff_]/g, '')
    .toLowerCase()
}

/**
 * 解析类型名称
 * @param {string} name - 原始名称
 * @returns {Object} 解析后的名称信息
 */
const parseTypeName = (name) => {
  // 类型名称映射
  const typeMapping = {
    '猫': { name: '猫咪', english: 'cat', emoji: '🐱' },
    '猫咪': { name: '猫咪', english: 'cat', emoji: '🐱' },
    'cat': { name: '猫咪', english: 'cat', emoji: '🐱' },
    '狗': { name: '狗狗', english: 'dog', emoji: '🐕' },
    '狗狗': { name: '狗狗', english: 'dog', emoji: '🐕' },
    'dog': { name: '狗狗', english: 'dog', emoji: '🐕' },
    '鸟': { name: '鸟类', english: 'bird', emoji: '🐦' },
    '鸟类': { name: '鸟类', english: 'bird', emoji: '🐦' },
    'bird': { name: '鸟类', english: 'bird', emoji: '🐦' },
    '兔': { name: '兔子', english: 'rabbit', emoji: '🐰' },
    '兔子': { name: '兔子', english: 'rabbit', emoji: '🐰' },
    'rabbit': { name: '兔子', english: 'rabbit', emoji: '🐰' },
    '鱼': { name: '鱼类', english: 'fish', emoji: '🐠' },
    '鱼类': { name: '鱼类', english: 'fish', emoji: '🐠' },
    'fish': { name: '鱼类', english: 'fish', emoji: '🐠' }
  }
  
  const lowerName = name.toLowerCase()
  const mapping = typeMapping[lowerName] || typeMapping[name]
  
  if (mapping) {
    return {
      name: mapping.name,
      englishName: mapping.english,
      displayName: `${mapping.name} ${mapping.emoji}`
    }
  }
  
  // 默认处理
  return {
    name: name,
    englishName: name.toLowerCase(),
    displayName: name
  }
}

/**
 * 清理文件名
 * @param {string} fileName - 原始文件名
 * @returns {string} 清理后的文件名
 */
const cleanFileName = (fileName) => {
  return fileName
    .trim()
    .replace(/[\s_-]+/g, '_')
    .replace(/^_+|_+$/g, '')
}

/**
 * 生成品种描述
 * @param {string} breedName - 品种名称
 * @returns {string} 描述
 */
const generateDescription = (breedName) => {
  // 简单的描述生成逻辑
  const descriptions = {
    '金毛': '温和友善，适合家庭',
    '哈士奇': '精力充沛，需要大量运动',
    '布偶': '大型长毛猫，性格温顺',
    '英短': '圆脸短毛，性格温和',
    '虎皮': '小型鹦鹉，容易饲养',
    '金丝雀': '歌声优美的小鸟'
  }
  
  for (const [key, desc] of Object.entries(descriptions)) {
    if (breedName.includes(key)) {
      return desc
    }
  }
  
  return `可爱的${breedName}`
}

/**
 * 计算品种受欢迎程度
 * @param {string} breedName - 品种名称
 * @returns {number} 受欢迎程度 (1-5)
 */
const calculatePopularity = (breedName) => {
  const popularBreeds = {
    '金毛': 5,
    '布偶': 5,
    '英短': 5,
    '哈士奇': 4,
    '虎皮': 4,
    '金丝雀': 3
  }
  
  for (const [key, popularity] of Object.entries(popularBreeds)) {
    if (breedName.includes(key)) {
      return popularity
    }
  }
  
  return 3 // 默认受欢迎程度
}

/**
 * 生成品种特征
 * @param {string} breedName - 品种名称
 * @returns {Array} 特征数组
 */
const generateCharacteristics = (breedName) => {
  const characteristics = {
    '金毛': ['友善', '聪明', '易训练'],
    '哈士奇': ['活跃', '独立', '耐寒'],
    '布偶': ['温顺', '粘人', '长毛'],
    '英短': ['温和', '安静', '适合家庭'],
    '虎皮': ['活泼', '会说话', '群居'],
    '金丝雀': ['歌声美', '小巧', '温和']
  }
  
  for (const [key, chars] of Object.entries(characteristics)) {
    if (breedName.includes(key)) {
      return chars
    }
  }
  
  return ['可爱', '友好'] // 默认特征
}

/**
 * 生成完整的宠物配置
 * @returns {Object} 完整配置对象
 */
export const generatePetConfig = () => {
  try {
    const types = scanPetTypes()
    const breeds = scanPetBreeds()
    
    // 将品种分配到对应的类型
    breeds.forEach(breed => {
      const type = types.get(breed.typeId)
      if (type) {
        type.breeds.push(breed)
      } else {
        console.warn(`未找到品种 ${breed.name} 对应的类型: ${breed.typeId}`)
      }
    })
    
    // 转换为数组并排序
    const petTypes = Array.from(types.values())
      .sort((a, b) => a.name.localeCompare(b.name))
    
    // 为每个类型的品种排序
    petTypes.forEach(type => {
      type.breeds.sort((a, b) => {
        // 按受欢迎程度降序，然后按名称升序
        if (a.popularity !== b.popularity) {
          return b.popularity - a.popularity
        }
        return a.name.localeCompare(b.name)
      })
    })
    
    const config = {
      version: '2.0.0',
      lastScanTime: new Date().toISOString(),
      scanInfo: {
        totalTypes: petTypes.length,
        totalBreeds: breeds.length,
        supportedFormats: SUPPORTED_FORMATS,
        typesWithBreeds: petTypes.filter(t => t.breeds.length > 0).length,
        typesWithoutBreeds: petTypes.filter(t => t.breeds.length === 0).length
      },
      petTypes,
      metadata: {
        generatedBy: 'petConfigScanner',
        scanPath: '/src/assets/images/pets/',
        cacheKey: `pet_config_v2_${Date.now()}`,
        validUntil: Date.now() + (24 * 60 * 60 * 1000) // 24小时缓存
      }
    }
    
    return validateConfig(config)
  } catch (error) {
    console.error('生成宠物配置失败:', error)
    throw new Error(`配置生成失败: ${error.message}`)
  }
}

/**
 * 验证配置完整性
 * @param {Object} config - 配置对象
 * @returns {Object} 验证后的配置
 */
export const validateConfig = (config) => {
  const errors = []
  
  // 基本结构验证
  if (!config.petTypes || !Array.isArray(config.petTypes)) {
    errors.push('缺少 petTypes 数组')
  }
  
  // 类型验证
  config.petTypes?.forEach((type, index) => {
    if (!type.id) errors.push(`第 ${index + 1} 个类型缺少 id`)
    if (!type.name) errors.push(`第 ${index + 1} 个类型缺少 name`)
    if (!type.image) errors.push(`第 ${index + 1} 个类型缺少 image`)
    
    // 品种验证
    if (type.breeds && Array.isArray(type.breeds)) {
      type.breeds.forEach((breed, breedIndex) => {
        if (!breed.id) errors.push(`${type.name} 的第 ${breedIndex + 1} 个品种缺少 id`)
        if (!breed.name) errors.push(`${type.name} 的第 ${breedIndex + 1} 个品种缺少 name`)
        if (!breed.image) errors.push(`${type.name} 的第 ${breedIndex + 1} 个品种缺少 image`)
      })
    }
  })
  
  if (errors.length > 0) {
    console.warn('配置验证发现问题:', errors)
    config.validationErrors = errors
  }
  
  config.isValid = errors.length === 0
  return config
}
```

### 1. 文件扫描工具

#### utils/petConfigScanner.js
```javascript
/**
 * 宠物配置扫描工具 - 纯前端动态扫描宠物图片文件
 */

// 支持的图片格式
const SUPPORTED_EXTENSIONS = ['png', 'jpg', 'jpeg', 'webp', 'svg']

/**
 * 扫描宠物类型图片
 * @returns {Promise<Object>} 类型图片映射对象
 */
export const scanPetTypes = async () => {
  try {
    // 使用 import.meta.glob 扫描类型图片
    const typeModules = import.meta.glob('/src/assets/images/pets/types/*.{png,jpg,jpeg,webp,svg}', {
      as: 'url',
      eager: false
    })
    
    const typeImages = {}
    
    for (const [path, moduleLoader] of Object.entries(typeModules)) {
      const filename = path.split('/').pop()
      const parsed = parseTypeFilename(filename)
      
      if (parsed.isValid) {
        typeImages[parsed.typeName] = {
          id: parsed.id,
          name: parsed.typeName,
          image: await moduleLoader(),
          filename: filename
        }
      }
    }
    
    return typeImages
  } catch (error) {
    console.error('扫描宠物类型图片失败:', error)
    return {}
  }
}

/**
 * 扫描宠物品种图片
 * @returns {Promise<Object>} 品种图片映射对象
 */
export const scanPetBreeds = async () => {
  try {
    // 使用 import.meta.glob 扫描品种图片
    const breedModules = import.meta.glob('/src/assets/images/pets/breeds/*.{png,jpg,jpeg,webp,svg}', {
      as: 'url',
      eager: false
    })
    
    const breedImages = {}
    
    for (const [path, moduleLoader] of Object.entries(breedModules)) {
      const filename = path.split('/').pop()
      const parsed = parseBreedFilename(filename)
      
      if (parsed.isValid) {
        if (!breedImages[parsed.typeName]) {
          breedImages[parsed.typeName] = []
        }
        
        breedImages[parsed.typeName].push({
          id: parsed.id,
          name: parsed.breedName,
          image: await moduleLoader(),
          filename: filename,
          typeName: parsed.typeName
        })
      }
    }
    
    return breedImages
  } catch (error) {
    console.error('扫描宠物品种图片失败:', error)
    return {}
  }
}

/**
 * 解析类型文件名
 * @param {string} filename - 文件名
 * @returns {Object} 解析结果
 */
export const parseTypeFilename = (filename) => {
  try {
    // 检查文件扩展名
    const extension = filename.split('.').pop().toLowerCase()
    if (!SUPPORTED_EXTENSIONS.includes(extension)) {
      return { isValid: false, error: '不支持的文件格式' }
    }
    
    // 移除扩展名
    const nameWithoutExt = filename.replace(/\.[^/.]+$/, '')
    
    // 类型文件不应包含下划线
    if (nameWithoutExt.includes('_')) {
      return { isValid: false, error: '类型文件名不应包含下划线' }
    }
    
    // 验证文件名不为空
    if (!nameWithoutExt.trim()) {
      return { isValid: false, error: '文件名不能为空' }
    }
    
    return {
      isValid: true,
      typeName: nameWithoutExt.trim(),
      id: generateId(nameWithoutExt.trim())
    }
  } catch (error) {
    return { isValid: false, error: error.message }
  }
}

/**
 * 解析品种文件名
 * @param {string} filename - 文件名
 * @returns {Object} 解析结果
 */
export const parseBreedFilename = (filename) => {
  try {
    // 检查文件扩展名
    const extension = filename.split('.').pop().toLowerCase()
    if (!SUPPORTED_EXTENSIONS.includes(extension)) {
      return { isValid: false, error: '不支持的文件格式' }
    }
    
    // 移除扩展名
    const nameWithoutExt = filename.replace(/\.[^/.]+$/, '')
    
    // 品种文件必须包含下划线
    if (!nameWithoutExt.includes('_')) {
      return { isValid: false, error: '品种文件名必须包含下划线分隔符' }
    }
    
    // 分割类型和品种名称（只分割第一个下划线）
    const underscoreIndex = nameWithoutExt.indexOf('_')
    const typeName = nameWithoutExt.substring(0, underscoreIndex).trim()
    const breedName = nameWithoutExt.substring(underscoreIndex + 1).trim()
    
    // 验证类型名和品种名不为空
    if (!typeName || !breedName) {
      return { isValid: false, error: '类型名和品种名不能为空' }
    }
    
    return {
      isValid: true,
      typeName: typeName,
      breedName: breedName,
      id: generateId(`${typeName}_${breedName}`)
    }
  } catch (error) {
    return { isValid: false, error: error.message }
  }
}

/**
 * 生成唯一ID
 * @param {string} name - 名称
 * @returns {string} 生成的ID
 */
export const generateId = (name) => {
  return name
    .toLowerCase()
    .replace(/[^a-z0-9\u4e00-\u9fa5]/g, '_') // 保留中文字符
    .replace(/_+/g, '_') // 合并多个下划线
    .replace(/^_|_$/g, '') // 移除首尾下划线
}

/**
 * 生成完整的宠物配置
 * @returns {Promise<Object>} 完整配置数据
 */
export const generatePetConfig = async () => {
  try {
    console.log('开始扫描宠物配置...')
    
    // 并行扫描类型和品种图片
    const [typeImages, breedImages] = await Promise.all([
      scanPetTypes(),
      scanPetBreeds()
    ])
    
    console.log('扫描结果:', { typeImages, breedImages })
    
    // 构建最终配置
    const types = []
    
    // 遍历所有类型
    for (const [typeName, typeData] of Object.entries(typeImages)) {
      const typeConfig = {
        id: typeData.id,
        name: typeName,
        image: typeData.image,
        breeds: []
      }
      
      // 添加该类型的品种
      if (breedImages[typeName]) {
        typeConfig.breeds = breedImages[typeName].map(breed => ({
          id: breed.id,
          name: breed.breedName,
          image: breed.image
        }))
      }
      
      types.push(typeConfig)
    }
    
    // 计算统计信息
    const totalBreeds = Object.values(breedImages)
      .reduce((total, breeds) => total + breeds.length, 0)
    
    const config = {
      types,
      lastScanTime: new Date().toISOString(),
      totalTypes: types.length,
      totalBreeds,
      scanInfo: {
        typeFiles: Object.keys(typeImages).length,
        breedFiles: totalBreeds,
        supportedExtensions: SUPPORTED_EXTENSIONS
      }
    }
    
    console.log('配置生成完成:', config)
    return config
  } catch (error) {
    console.error('生成宠物配置失败:', error)
    throw new Error(`配置生成失败: ${error.message}`)
  }
}

/**
 * 验证配置数据的完整性
 * @param {Object} config - 配置数据
 * @returns {Object} 验证结果
 */
export const validateConfig = (config) => {
  const errors = []
  const warnings = []
  
  if (!config || typeof config !== 'object') {
    errors.push('配置数据无效')
    return { isValid: false, errors, warnings }
  }
  
  if (!Array.isArray(config.types)) {
    errors.push('types 必须是数组')
  } else {
    // 检查每个类型
    config.types.forEach((type, index) => {
      if (!type.id || !type.name) {
        errors.push(`类型 ${index + 1} 缺少必要字段 (id, name)`)
      }
      
      if (!type.image) {
        warnings.push(`类型 "${type.name}" 缺少图片`)
      }
      
      if (!Array.isArray(type.breeds)) {
        errors.push(`类型 "${type.name}" 的 breeds 必须是数组`)
      } else if (type.breeds.length === 0) {
        warnings.push(`类型 "${type.name}" 没有品种数据`)
      }
    })
  }
  
  return {
    isValid: errors.length === 0,
    errors,
    warnings
  }
}
```

### 2. 动态配置管理 Composable

#### usePetConfig.js (高级版本)
```javascript
import { ref, computed, watch, onMounted, nextTick } from 'vue'
import { ElMessage } from 'element-plus'
import { generatePetConfig, validateConfig } from '@/utils/petConfigScanner'

// 全局状态管理
const globalState = {
  config: ref(null),
  isLoading: ref(false),
  error: ref(null),
  lastScanTime: ref(null),
  cacheKey: ref(null),
  scanCount: ref(0)
}

// 缓存管理
const CACHE_PREFIX = 'hay_pet_config_'
const CACHE_DURATION = 24 * 60 * 60 * 1000 // 24小时
const MAX_CACHE_SIZE = 5 // 最多保留5个缓存版本

/**
 * 高级宠物配置管理组合式函数
 * @param {Object} options - 配置选项
 * @returns {Object} 配置管理对象
 */
export const usePetConfig = (options = {}) => {
  const {
    enableCache = true,
    autoRefresh = true,
    refreshInterval = 30000, // 30秒检查一次
    enableHotReload = true,
    onConfigChange = null,
    onError = null
  } = options

  // 本地状态
  const localError = ref(null)
  const isRefreshing = ref(false)
  const refreshTimer = ref(null)

  // 计算属性
  const config = computed(() => globalState.config.value)
  const isLoading = computed(() => globalState.isLoading.value || isRefreshing.value)
  const error = computed(() => globalState.error.value || localError.value)
  const lastScanTime = computed(() => globalState.lastScanTime.value)
  const scanCount = computed(() => globalState.scanCount.value)

  // 宠物类型列表
  const petTypes = computed(() => {
    return config.value?.types || []
  })

  // 扫描信息
  const scanInfo = computed(() => {
    return config.value?.scanInfo || {
      totalTypes: 0,
      totalBreeds: 0,
      supportedExtensions: [],
      typeFiles: 0,
      breedFiles: 0
    }
  })

  // 配置统计
  const stats = computed(() => {
    const types = petTypes.value
    const totalBreeds = types.reduce((sum, type) => sum + (type.breeds?.length || 0), 0)
    
    return {
      totalTypes: types.length,
      totalBreeds,
      averageBreedsPerType: types.length > 0 ? (totalBreeds / types.length).toFixed(1) : 0,
      typesWithBreeds: types.filter(t => t.breeds?.length > 0).length,
      typesWithoutBreeds: types.filter(t => !t.breeds?.length).length,
      mostPopularType: getMostPopularType(types),
      supportedExtensions: config.value?.scanInfo?.supportedExtensions || []
    }
  })

  // 是否有效配置
  const isValidConfig = computed(() => {
    if (!config.value) return false
    const validation = validateConfig(config.value)
    return validation.isValid && petTypes.value.length > 0
  })

  // 缓存状态
  const cacheStatus = computed(() => {
    const cacheKey = globalState.cacheKey.value
    if (!cacheKey || !enableCache) return null
    
    const cached = getCachedConfig(cacheKey)
    return {
      exists: !!cached,
      key: cacheKey,
      timestamp: cached?.timestamp,
      isExpired: cached ? isExpired(cached.timestamp) : true,
      size: cached ? JSON.stringify(cached).length : 0
    }
  })

  /**
   * 加载配置
   * @param {boolean} forceRefresh - 强制刷新
   * @returns {Promise<Object>} 配置对象
   */
  const loadConfig = async (forceRefresh = false) => {
    try {
      globalState.isLoading.value = true
      globalState.error.value = null
      localError.value = null

      // 尝试从缓存加载
      if (enableCache && !forceRefresh) {
        const cached = loadFromCache()
        if (cached) {
          globalState.config.value = cached
          globalState.lastScanTime.value = cached.lastScanTime
          globalState.cacheKey.value = cached.metadata?.cacheKey
          return cached
        }
      }

      // 生成新配置
      const newConfig = await generatePetConfig()
      
      // 验证配置
      const validation = validateConfig(newConfig)
      
      if (!validation.isValid) {
        throw new Error(`配置验证失败: ${validation.errors?.join(', ')}`)
      }

      // 添加元数据
      newConfig.metadata = {
        generatedBy: 'usePetConfig',
        scanPath: '/src/assets/images/pets/',
        cacheKey: `${CACHE_PREFIX}${Date.now()}`,
        validUntil: Date.now() + CACHE_DURATION
      }

      // 更新全局状态
      globalState.config.value = newConfig
      globalState.lastScanTime.value = newConfig.lastScanTime
      globalState.cacheKey.value = newConfig.metadata.cacheKey
      globalState.scanCount.value += 1

      // 保存到缓存
      if (enableCache) {
        saveToCache(newConfig)
      }

      // 触发配置变更回调
      if (onConfigChange) {
        await nextTick()
        onConfigChange(newConfig)
      }

      ElMessage.success(`配置加载成功！发现 ${newConfig.totalTypes} 个类型，${newConfig.totalBreeds} 个品种`)
      return newConfig
    } catch (err) {
      const errorMsg = `加载宠物配置失败: ${err.message}`
      globalState.error.value = errorMsg
      
      if (onError) {
        onError(err)
      }
      
      ElMessage.error(errorMsg)
      console.error(errorMsg, err)
      throw err
    } finally {
      globalState.isLoading.value = false
    }
  }

  /**
   * 刷新配置
   * @returns {Promise<Object>} 配置对象
   */
  const refreshConfig = async () => {
    try {
      isRefreshing.value = true
      return await loadConfig(true)
    } finally {
      isRefreshing.value = false
    }
  }

  /**
   * 搜索宠物
   * @param {string} query - 搜索关键词
   * @param {Object} options - 搜索选项
   * @returns {Object} 搜索结果
   */
  const searchPets = (query, options = {}) => {
    const {
      searchTypes = true,
      searchBreeds = true,
      fuzzyMatch = true,
      maxResults = 50
    } = options

    if (!query || !config.value) {
      return { types: [], breeds: [], total: 0 }
    }

    const normalizedQuery = query.toLowerCase().trim()
    const results = { types: [], breeds: [], total: 0 }

    petTypes.value.forEach(type => {
      // 搜索类型
      if (searchTypes && matchesQuery(type, normalizedQuery, fuzzyMatch)) {
        results.types.push({
          ...type,
          matchScore: calculateMatchScore(type, normalizedQuery)
        })
      }

      // 搜索品种
      if (searchBreeds && type.breeds) {
        type.breeds.forEach(breed => {
          if (matchesQuery(breed, normalizedQuery, fuzzyMatch)) {
            results.breeds.push({
              ...breed,
              typeName: type.name,
              typeId: type.id,
              matchScore: calculateMatchScore(breed, normalizedQuery)
            })
          }
        })
      }
    })

    // 排序结果
    results.types.sort((a, b) => b.matchScore - a.matchScore)
    results.breeds.sort((a, b) => b.matchScore - a.matchScore)

    // 限制结果数量
    if (maxResults > 0) {
      results.types = results.types.slice(0, maxResults)
      results.breeds = results.breeds.slice(0, maxResults)
    }

    results.total = results.types.length + results.breeds.length
    return results
  }

  /**
   * 根据ID获取类型
   * @param {string} typeId - 类型ID
   * @returns {Object|null} 类型对象
   */
  const getTypeById = (typeId) => {
    return petTypes.value.find(type => type.id === typeId) || null
  }

  /**
   * 根据ID获取品种
   * @param {string} breedId - 品种ID
   * @returns {Object|null} 品种对象
   */
  const getBreedById = (breedId) => {
    for (const type of petTypes.value) {
      if (type.breeds) {
        const breed = type.breeds.find(b => b.id === breedId)
        if (breed) {
          return { ...breed, typeName: type.name, typeId: type.id }
        }
      }
    }
    return null
  }

  /**
   * 获取类型的品种列表
   * @param {string} typeId - 类型ID
   * @returns {Array} 品种列表
   */
  const getBreedsByType = (typeId) => {
    const type = getTypeById(typeId)
    return type?.breeds || []
  }

  /**
   * 清除缓存
   */
  const clearCache = () => {
    if (!enableCache) return
    
    try {
      const keys = Object.keys(localStorage).filter(key => key.startsWith(CACHE_PREFIX))
      keys.forEach(key => localStorage.removeItem(key))
      ElMessage.success(`已清除 ${keys.length} 个缓存项`)
      console.log(`已清除 ${keys.length} 个缓存项`)
    } catch (error) {
      console.warn('清除缓存失败:', error)
      ElMessage.warning('清除缓存失败')
    }
  }

  /**
   * 获取缓存信息
   * @returns {Object} 缓存信息
   */
  const getCacheInfo = () => {
    if (!enableCache) return null
    
    try {
      const keys = Object.keys(localStorage).filter(key => key.startsWith(CACHE_PREFIX))
      const caches = keys.map(key => {
        try {
          const data = JSON.parse(localStorage.getItem(key))
          return {
            key,
            timestamp: data.timestamp,
            size: JSON.stringify(data).length,
            isExpired: isExpired(data.timestamp),
            version: data.config?.version
          }
        } catch {
          return null
        }
      }).filter(Boolean)
      
      return {
        total: caches.length,
        totalSize: caches.reduce((sum, cache) => sum + cache.size, 0),
        expired: caches.filter(cache => cache.isExpired).length,
        caches: caches.sort((a, b) => b.timestamp - a.timestamp)
      }
    } catch (error) {
      console.warn('获取缓存信息失败:', error)
      return null
    }
  }

  // 内部辅助函数
  const loadFromCache = () => {
    if (!enableCache) return null
    
    try {
      const keys = Object.keys(localStorage).filter(key => key.startsWith(CACHE_PREFIX))
      
      for (const key of keys) {
        try {
          const cached = JSON.parse(localStorage.getItem(key))
          if (cached && !isExpired(cached.timestamp)) {
            return cached.config
          }
        } catch {
          // 删除损坏的缓存
          localStorage.removeItem(key)
        }
      }
    } catch (error) {
      console.warn('从缓存加载失败:', error)
    }
    
    return null
  }

  const saveToCache = (config) => {
    if (!enableCache) return
    
    try {
      const cacheKey = config.metadata?.cacheKey || `${CACHE_PREFIX}${Date.now()}`
      const cacheData = {
        config,
        timestamp: Date.now(),
        version: '2.0.0'
      }
      
      localStorage.setItem(cacheKey, JSON.stringify(cacheData))
      
      // 清理过期缓存
      cleanupCache()
    } catch (error) {
      console.warn('保存到缓存失败:', error)
    }
  }

  const getCachedConfig = (cacheKey) => {
    if (!enableCache || !cacheKey) return null
    
    try {
      const cached = localStorage.getItem(cacheKey)
      return cached ? JSON.parse(cached) : null
    } catch {
      return null
    }
  }

  const isExpired = (timestamp) => {
    return Date.now() - timestamp > CACHE_DURATION
  }

  const cleanupCache = () => {
    try {
      const keys = Object.keys(localStorage).filter(key => key.startsWith(CACHE_PREFIX))
      const caches = keys.map(key => {
        try {
          const data = JSON.parse(localStorage.getItem(key))
          return { key, timestamp: data.timestamp }
        } catch {
          return { key, timestamp: 0 }
        }
      })
      
      // 删除过期缓存
      caches.forEach(cache => {
        if (isExpired(cache.timestamp)) {
          localStorage.removeItem(cache.key)
        }
      })
      
      // 保留最新的几个缓存
      const validCaches = caches.filter(cache => !isExpired(cache.timestamp))
      if (validCaches.length > MAX_CACHE_SIZE) {
        validCaches
          .sort((a, b) => a.timestamp - b.timestamp)
          .slice(0, validCaches.length - MAX_CACHE_SIZE)
          .forEach(cache => localStorage.removeItem(cache.key))
      }
    } catch (error) {
      console.warn('清理缓存失败:', error)
    }
  }

  const matchesQuery = (item, query, fuzzyMatch) => {
    const searchFields = [item.name, item.id]
      .filter(Boolean)
      .map(field => field.toLowerCase())
    
    if (fuzzyMatch) {
      return searchFields.some(field => field.includes(query))
    } else {
      return searchFields.some(field => field === query)
    }
  }

  const calculateMatchScore = (item, query) => {
    let score = 0
    const name = item.name?.toLowerCase() || ''
    const id = item.id?.toLowerCase() || ''
    
    if (name.includes(query)) {
      if (name === query) score += 100 // 完全匹配
      else if (name.startsWith(query)) score += 50 // 前缀匹配
      else score += 20 // 包含匹配
    }
    
    if (id.includes(query)) {
      score += 10 // ID匹配加分
    }
    
    return score
  }

  const getMostPopularType = (types) => {
    if (!types.length) return null
    
    return types.reduce((most, current) => {
      const currentBreeds = current.breeds?.length || 0
      const mostBreeds = most.breeds?.length || 0
      return currentBreeds > mostBreeds ? current : most
    })
  }

  // 设置自动刷新
  const setupAutoRefresh = () => {
    if (!autoRefresh || refreshTimer.value) return
    
    refreshTimer.value = setInterval(async () => {
      try {
        // 检查是否需要刷新
        const lastScan = globalState.lastScanTime.value
        if (lastScan && Date.now() - new Date(lastScan).getTime() > refreshInterval) {
          await refreshConfig()
        }
      } catch (error) {
        console.warn('自动刷新失败:', error)
      }
    }, refreshInterval)
  }

  // 清理定时器
  const cleanup = () => {
    if (refreshTimer.value) {
      clearInterval(refreshTimer.value)
      refreshTimer.value = null
    }
  }

  // 监听配置变化
  watch(
    () => config.value,
    (newConfig, oldConfig) => {
      if (newConfig && newConfig !== oldConfig) {
        console.log('宠物配置已更新:', {
          types: newConfig.types?.length || 0,
          lastScan: newConfig.lastScanTime
        })
      }
    },
    { deep: true }
  )

  // 组件挂载时初始化
  onMounted(() => {
    // 如果没有配置，自动加载
    if (!config.value) {
      loadConfig()
    }
    
    // 设置自动刷新
    setupAutoRefresh()
  })

  // 返回API
  return {
    // 状态
    config,
    isLoading,
    error,
    lastScanTime,
    scanCount,
    petTypes,
    scanInfo,
    stats,
    isValidConfig,
    cacheStatus,
    
    // 方法
    loadConfig,
    refreshConfig,
    searchPets,
    getTypeById,
    getBreedById,
    getBreedsByType,
    clearCache,
    getCacheInfo,
    cleanup
  }
}

/**
 * 全局单例宠物配置
 * @returns {Object} 全局配置对象
 */
export const useGlobalPetConfig = () => {
  return usePetConfig({
    enableCache: true,
    autoRefresh: true,
    refreshInterval: 60000, // 1分钟
    enableHotReload: true
  })
}

// 导出全局状态（用于调试）
export const debugGlobalState = () => globalState

/**
 * 从缓存加载配置
 */
    
    return false
  }
  
  /**
   * 保存配置到缓存
   */
  const saveToCache = (configData) => {
    try {
      localStorage.setItem(CACHE_KEY, JSON.stringify(configData))
      localStorage.setItem(CACHE_EXPIRY_KEY, (Date.now() + CACHE_DURATION).toString())
      console.log('配置已保存到缓存')
    } catch (error) {
      console.warn('保存配置到缓存失败:', error)
    }
  }
  
  /**
   * 清除缓存
   */
  const clearCache = () => {
    try {
      localStorage.removeItem(CACHE_KEY)
      localStorage.removeItem(CACHE_EXPIRY_KEY)
      console.log('配置缓存已清除')
    } catch (error) {
      console.warn('清除缓存失败:', error)
    }
  }
  
  /**
   * 加载配置数据
   */
  const loadConfig = async (useCache = true) => {
    try {
      loading.value = true
      error.value = null
      
      // 尝试从缓存加载
      if (useCache && loadFromCache()) {
        loading.value = false
        return
      }
      
      console.log('开始扫描宠物配置文件...')
      
      // 生成新配置
      const configData = await generatePetConfig()
      
      // 验证配置
      const validation = validateConfig(configData)
      if (!validation.isValid) {
        throw new Error(`配置验证失败: ${validation.errors.join(', ')}`)
      }
      
      // 显示警告信息
      if (validation.warnings.length > 0) {
        console.warn('配置警告:', validation.warnings)
        validation.warnings.forEach(warning => {
          ElMessage.warning(warning)
        })
      }
      
      // 更新状态
      config.value = configData
      lastScanTime.value = configData.lastScanTime
      scanInfo.value = configData.scanInfo
      
      // 保存到缓存
      saveToCache(configData)
      
      console.log('配置加载成功:', configData)
      ElMessage.success(`配置加载成功！发现 ${configData.totalTypes} 个类型，${configData.totalBreeds} 个品种`)
      
    } catch (err) {
      error.value = err.message
      console.error('配置加载失败:', err)
      ElMessage.error(`配置加载失败: ${err.message}`)
      
      // 加载失败时尝试使用缓存
      if (!loadFromCache()) {
        // 如果缓存也没有，提供默认配置
        config.value = {
          types: [],
          lastScanTime: new Date().toISOString(),
          totalTypes: 0,
          totalBreeds: 0,
          scanInfo: {
            typeFiles: 0,
            breedFiles: 0,
            supportedExtensions: ['png', 'jpg', 'jpeg', 'webp', 'svg']
          }
        }
      }
    } finally {
      loading.value = false
    }
  }
  
  /**
   * 刷新配置（强制重新扫描）
   */
  const refreshConfig = async () => {
    clearCache()
    await loadConfig(false)
  }
  
  // 获取所有宠物类型
  const petTypes = computed(() => types.value)

  // 根据类型ID获取品种列表
  const getBreedsByType = (typeId) => {
    const type = types.value.find(t => t.id === typeId)
    return type ? type.breeds : []
  }

  // 获取类型信息
  const getTypeById = (typeId) => {
    return types.value.find(t => t.id === typeId)
  }

  // 获取类型图片路径
  const getTypeImagePath = (typeId) => {
    const type = getTypeById(typeId)
    return type ? type.image : null
  }

  // 获取种类图片路径
  const getKindImagePath = (typeId, breedId) => {
    const breeds = getBreedsByType(typeId)
    const breed = breeds.find(b => b.id === breedId)
    return breed ? breed.image : null
  }
  
  /**
   * 搜索类型和品种
   */
  const searchPets = (keyword) => {
    if (!keyword || !keyword.trim()) return { types: [], breeds: [] }
    
    const searchTerm = keyword.trim().toLowerCase()
    const matchedTypes = []
    const matchedBreeds = []
    
    types.value.forEach(type => {
      // 搜索类型
      if (type.name.toLowerCase().includes(searchTerm)) {
        matchedTypes.push(type)
      }
      
      // 搜索品种
      type.breeds.forEach(breed => {
        if (breed.name.toLowerCase().includes(searchTerm)) {
          matchedBreeds.push({
            ...breed,
            typeName: type.name,
            typeId: type.id
          })
        }
      })
    })
    
    return { types: matchedTypes, breeds: matchedBreeds }
  }
  
  // 监听配置变化，自动保存到缓存
  watch(config, (newConfig) => {
    if (newConfig) {
      saveToCache(newConfig)
    }
  }, { deep: true })

  return {
    config,
    loading,
    error,
    petTypes,
    types,
    totalTypes,
    totalBreeds,
    isConfigValid,
    configStats,
    getBreedsByType,
    getTypeById,
    getTypeImagePath,
    getKindImagePath,
    refreshConfig,
    loadConfig,
    clearCache,
    searchPets
  }
}

/**
 * 全局宠物配置实例（单例模式）
 */
let globalPetConfig = null

export const useGlobalPetConfig = () => {
  if (!globalPetConfig) {
    globalPetConfig = usePetConfig()
    // 自动加载配置
    globalPetConfig.loadConfig()
  }
  return globalPetConfig
}
```

### 3. 动态宠物选择器组件

#### PetSelector.vue
```vue
<template>
  <div class="pet-selector">
    <!-- 加载状态 -->
    <div v-if="loading" class="loading-state">
      <el-icon class="is-loading"><Loading /></el-icon>
      <span>正在扫描宠物配置...</span>
    </div>
    
    <!-- 错误状态 -->
    <div v-else-if="error" class="error-state">
      <el-alert
        title="配置加载失败"
        :description="error"
        type="error"
        show-icon
      />
      <el-button @click="handleRefresh" type="primary" class="retry-btn">
        重新扫描
      </el-button>
    </div>
    
    <!-- 正常状态 -->
    <div v-else class="selector-content">
      <!-- 头部操作区 -->
      <div class="header-actions">
        <div class="actions-left">
          <el-button @click="handleRefresh" :loading="loading" size="small">
            <el-icon><Refresh /></el-icon>
            刷新配置
          </el-button>
          <el-button @click="handleClearSelection" size="small" type="info">
            <el-icon><Close /></el-icon>
            清除选择
          </el-button>
        </div>
        <div class="scan-info">
          <el-tag size="small" type="info">
            最后扫描: {{ formattedScanTime }}
          </el-tag>
          <el-tag size="small" type="success">
            {{ totalTypes }} 类型 / {{ totalBreeds }} 品种
          </el-tag>
        </div>
      </div>
      
      <!-- 搜索功能 -->
      <div class="search-section">
        <el-input
          v-model="searchKeyword"
          placeholder="搜索宠物类型或品种..."
          clearable
          @input="handleSearch"
        >
          <template #prefix>
            <el-icon><Search /></el-icon>
          </template>
        </el-input>
      </div>
      
      <!-- 搜索结果 -->
      <div v-if="searchKeyword && searchResults" class="search-results">
        <h3>搜索结果</h3>
        <div v-if="searchResults.types.length > 0" class="search-types">
          <h4>匹配的类型:</h4>
          <div class="type-grid">
            <div
              v-for="type in searchResults.types"
              :key="type.id"
              class="type-item"
              :class="{ active: internalSelectedType === type.id }"
              @click="handleTypeSelect(type.id)"
            >
              <img :src="type.image" :alt="type.name" class="type-image" @error="handleImageError" />
              <span class="type-name">{{ type.name }}</span>
              <span class="breed-count">({{ type.breeds.length }} 个品种)</span>
            </div>
          </div>
        </div>
        <div v-if="searchResults.breeds.length > 0" class="search-breeds">
          <h4>匹配的品种:</h4>
          <div class="breed-grid">
            <div
              v-for="breed in searchResults.breeds"
              :key="breed.id"
              class="breed-item"
              :class="{ active: internalSelectedBreed === breed.id }"
              @click="handleBreedSelect(breed.typeId, breed.id)"
            >
              <img :src="breed.image" :alt="breed.name" class="breed-image" @error="handleImageError" />
              <span class="breed-name">{{ breed.name }}</span>
              <span class="type-info">({{ breed.typeName }})</span>
            </div>
          </div>
        </div>
        <div v-if="searchResults.types.length === 0 && searchResults.breeds.length === 0" class="no-results">
          <el-empty description="没有找到匹配的结果" />
        </div>
      </div>
      
      <!-- 正常选择模式 -->
      <div v-else class="normal-selection">
        <!-- 类型选择 -->
        <div class="type-selection">
          <h3>选择宠物类型</h3>
          <div v-if="types.length === 0" class="empty-state">
            <el-empty description="没有找到宠物类型图片" />
            <p class="help-text">
              请在 <code>src/assets/images/pets/types/</code> 目录下添加类型图片
            </p>
          </div>
          <div v-else class="type-grid">
            <div
              v-for="type in types"
              :key="type.id"
              class="type-item"
              :class="{ active: internalSelectedType === type.id }"
              @click="handleTypeSelect(type.id)"
            >
              <img :src="type.image" :alt="type.name" class="type-image" @error="handleImageError" />
              <span class="type-name">{{ type.name }}</span>
              <span class="breed-count">({{ type.breeds.length }} 个品种)</span>
            </div>
          </div>
        </div>
        
        <!-- 品种选择 -->
        <div v-if="internalSelectedType" class="breed-selection">
          <h3>选择品种</h3>
          <div v-if="currentBreeds.length === 0" class="empty-state">
            <el-empty description="该类型暂无品种" />
            <p class="help-text">
              请在 <code>src/assets/images/pets/breeds/</code> 目录下添加 <strong>{{ getTypeName(internalSelectedType) }}_品种名称.png</strong> 格式的图片
            </p>
          </div>
          <div v-else class="breed-grid">
            <div
              v-for="breed in currentBreeds"
              :key="breed.id"
              class="breed-item"
              :class="{ active: internalSelectedBreed === breed.id }"
              @click="handleBreedSelect(internalSelectedType, breed.id)"
            >
              <img :src="breed.image" :alt="breed.name" class="breed-image" @error="handleImageError" />
              <span class="breed-name">{{ breed.name }}</span>
            </div>
          </div>
        </div>
      </div>
      
      <!-- 预览区域 -->
      <div v-if="internalSelectedType" class="preview-section">
        <h3>当前选择</h3>
        <div class="selection-preview">
          <div class="preview-item">
            <img :src="getTypeImagePath(internalSelectedType)" :alt="getTypeName(internalSelectedType)" @error="handleImageError" />
            <span>类型: {{ getTypeName(internalSelectedType) }}</span>
          </div>
          <div v-if="internalSelectedBreed" class="preview-item">
            <img :src="getKindImagePath(internalSelectedType, internalSelectedBreed)" :alt="getBreedName(internalSelectedBreed)" @error="handleImageError" />
            <span>品种: {{ getBreedName(internalSelectedBreed) }}</span>
          </div>
        </div>
      </div>
      
      <!-- 配置信息显示 -->
      <div class="config-info">
        <el-collapse>
          <el-collapse-item title="扫描配置信息" name="config">
            <div class="config-details">
              <div class="stats-grid">
                <div class="stat-item">
                  <span class="stat-label">总类型数:</span>
                  <span class="stat-value">{{ totalTypes }}</span>
                </div>
                <div class="stat-item">
                  <span class="stat-label">总品种数:</span>
                  <span class="stat-value">{{ totalBreeds }}</span>
                </div>
                <div class="stat-item">
                  <span class="stat-label">有品种的类型:</span>
                  <span class="stat-value">{{ configStats?.typesWithBreeds || 0 }}</span>
                </div>
                <div class="stat-item">
                  <span class="stat-label">无品种的类型:</span>
                  <span class="stat-value">{{ configStats?.typesWithoutBreeds || 0 }}</span>
                </div>
              </div>
              
              <div class="scan-details">
                <p><strong>最后扫描时间:</strong> {{ formattedScanTime }}</p>
                <p><strong>支持的格式:</strong> {{ supportedFormats }}</p>
              </div>
              
              <div class="scanned-files">
                <h4>已扫描的配置:</h4>
                <el-tree
                  :data="treeData"
                  :props="{ children: 'breeds', label: 'name' }"
                  default-expand-all
                  class="config-tree"
                >
                  <template #default="{ node, data }">
                    <span class="tree-node">
                      <span>{{ data.name }}</span>
                      <span v-if="data.breeds" class="node-count">({{ data.breeds.length }})</span>
                    </span>
                  </template>
                </el-tree>
              </div>
            </div>
          </el-collapse-item>
        </el-collapse>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, watch, onMounted } from 'vue'
import { Loading, Refresh, Close, Search } from '@element-plus/icons-vue'
import { ElMessage } from 'element-plus'
import { useGlobalPetConfig } from '@/composables/usePetConfig'

// Props 定义
const props = defineProps({
  modelValue: {
    type: Object,
    default: () => ({ typeId: null, breedId: null })
  },
  disabled: {
    type: Boolean,
    default: false
  },
  showPreview: {
    type: Boolean,
    default: true
  },
  showConfigInfo: {
    type: Boolean,
    default: true
  }
})

// Emits 定义
const emit = defineEmits([
  'update:modelValue',
  'type-change',
  'breed-change',
  'selection-complete'
])

// 使用全局宠物配置
const {
  loading,
  error,
  types,
  totalTypes,
  totalBreeds,
  configStats,
  getBreedsByType,
  getTypeImagePath,
  getKindImagePath,
  refreshConfig,
  clearCache,
  searchPets
} = useGlobalPetConfig()

// 内部选择状态
const internalSelectedType = ref(props.modelValue.typeId)
const internalSelectedBreed = ref(props.modelValue.breedId)

// 搜索相关
const searchKeyword = ref('')
const searchResults = ref(null)

// 当前品种列表
const currentBreeds = computed(() => {
  return internalSelectedType.value ? getBreedsByType(internalSelectedType.value) : []
})

// 格式化扫描时间
const formattedScanTime = computed(() => {
  return new Date().toLocaleString('zh-CN')
})

// 支持的格式
const supportedFormats = computed(() => {
  return 'png, jpg, jpeg, webp, svg'
})

// 树形数据
const treeData = computed(() => {
  return types.value.map(type => ({
    name: type.name,
    breeds: type.breeds.map(breed => ({ name: breed.name }))
  }))
})

// 处理类型选择
const handleTypeSelect = (typeId) => {
  if (props.disabled) return
  
  internalSelectedType.value = typeId
  internalSelectedBreed.value = null
  
  const newValue = { typeId, breedId: null }
  emit('update:modelValue', newValue)
  emit('type-change', typeId)
}

// 处理品种选择
const handleBreedSelect = (typeId, breedId) => {
  if (props.disabled) return
  
  internalSelectedType.value = typeId
  internalSelectedBreed.value = breedId
  
  const newValue = { typeId, breedId }
  emit('update:modelValue', newValue)
  emit('breed-change', breedId)
  emit('selection-complete', newValue)
}

// 处理刷新
const handleRefresh = async () => {
  try {
    await refreshConfig()
    ElMessage.success('配置刷新成功')
  } catch (error) {
    ElMessage.error(`刷新失败: ${error.message}`)
  }
}

// 处理清除选择
const handleClearSelection = () => {
  internalSelectedType.value = null
  internalSelectedBreed.value = null
  searchKeyword.value = ''
  searchResults.value = null
  
  const newValue = { typeId: null, breedId: null }
  emit('update:modelValue', newValue)
}

// 处理搜索
const handleSearch = () => {
  if (!searchKeyword.value.trim()) {
    searchResults.value = null
    return
  }
  
  searchResults.value = searchPets(searchKeyword.value)
}

// 处理图片加载错误
const handleImageError = (event) => {
  console.warn('图片加载失败:', event.target.src)
  // 可以设置默认图片
  // event.target.src = '/default-pet-image.png'
}

// 获取类型名称
const getTypeName = (typeId) => {
  const type = types.value.find(t => t.id === typeId)
  return type?.name || ''
}

// 获取品种名称
const getBreedName = (breedId) => {
  const breeds = getBreedsByType(internalSelectedType.value)
  const breed = breeds.find(b => b.id === breedId)
  return breed?.name || ''
}

// 监听 props 变化
watch(() => props.modelValue, (newValue) => {
  internalSelectedType.value = newValue.typeId
  internalSelectedBreed.value = newValue.breedId
}, { deep: true })

// 组件挂载时的初始化
onMounted(() => {
  // 如果有初始值，确保内部状态同步
  if (props.modelValue.typeId) {
    internalSelectedType.value = props.modelValue.typeId
    internalSelectedBreed.value = props.modelValue.breedId
  }
})
</script>

<style scoped lang="scss">
.pet-selector {
  .loading-state {
    display: flex;
    align-items: center;
    gap: 8px;
    padding: 20px;
    text-align: center;
  }

  .error-state {
    .retry-btn {
      margin-top: 12px;
    }
  }

  .header-actions {
    display: flex;
    justify-content: space-between;
    align-items: center;
    margin-bottom: 16px;
    
    .actions-left {
      display: flex;
      gap: 8px;
    }
    
    .scan-info {
      display: flex;
      gap: 8px;
    }
  }

  .search-section {
    margin-bottom: 16px;
  }

  .type-grid, .breed-grid {
    display: grid;
    grid-template-columns: repeat(auto-fill, minmax(120px, 1fr));
    gap: 12px;
    margin-top: 12px;
  }

  .type-item, .breed-item {
    display: flex;
    flex-direction: column;
    align-items: center;
    padding: 12px;
    border: 2px solid #e4e7ed;
    border-radius: 8px;
    cursor: pointer;
    transition: all 0.3s;
    
    &:hover {
      border-color: #409eff;
      background-color: #f0f9ff;
    }
    
    &.active {
      border-color: #409eff;
      background-color: #e1f3ff;
    }
  }

  .type-image, .breed-image {
    width: 60px;
    height: 60px;
    object-fit: cover;
    border-radius: 6px;
    margin-bottom: 8px;
  }

  .type-name, .breed-name {
    font-weight: 500;
    text-align: center;
  }

  .breed-count, .type-info {
    font-size: 12px;
    color: #909399;
    margin-top: 4px;
  }

  .preview-section {
    margin: 20px 0;
    
    .selection-preview {
      display: flex;
      gap: 20px;
      
      .preview-item {
        display: flex;
        flex-direction: column;
        align-items: center;
        
        img {
          width: 80px;
          height: 80px;
          object-fit: cover;
          border-radius: 8px;
          margin-bottom: 8px;
        }
      }
    }
  }

  .config-details {
    .stats-grid {
      display: grid;
      grid-template-columns: repeat(2, 1fr);
      gap: 12px;
      margin-bottom: 16px;
      
      .stat-item {
        display: flex;
        justify-content: space-between;
        padding: 8px;
        background-color: #f5f7fa;
        border-radius: 4px;
      }
    }
    
    .scan-details {
      margin-bottom: 16px;
    }
    
    .config-tree {
      margin-top: 8px;
    }
  }

  .empty-state {
    text-align: center;
    padding: 20px;
    
    .help-text {
      margin-top: 12px;
      font-size: 14px;
      color: #606266;
      
      code {
        background-color: #f5f7fa;
        padding: 2px 4px;
        border-radius: 3px;
        font-family: monospace;
      }
    }
  }
}
</style>
```
## 📝 实现步骤

### 第一步：准备图片资源
1. 在 `src/public/avatar_type/` 目录下放置宠物类型图片
   - 命名规则：`{类型名称}.png` (如: `鹦鹉.png`, `狗.png`, `猫.png`)
2. 在 `src/public/avatar_kind/` 目录下放置宠物品种图片
   - 命名规则：`{类型名称}_{品种名称}.png` (如: `鹦鹉_玄风.png`, `狗_金毛.png`)

### 第二步：创建文件扫描工具
1. 创建 `utils/fileScanner.js` 文件
2. 实现图片文件扫描和解析功能
3. 支持动态识别文件名规则

### 第三步：创建动态配置管理
1. 创建 `usePetConfig.js` composable
2. 实现文件扫描和配置生成功能
3. 提供刷新配置的方法

### 第四步：创建动态选择器组件
1. 创建 `PetSelector.vue` 组件
2. 集成动态配置功能
3. 添加刷新和预览功能
4. 显示当前扫描到的配置信息

### 第五步：集成到表单
1. 在新增宠物表单中使用 `PetSelector` 组件
2. 获取用户选择的类型和品种数据
3. 保存到数据库

### 第六步：测试和优化
1. 测试添加新图片后的刷新功能
2. 验证文件名解析的准确性
3. 优化加载性能和用户体验

## 🎯 使用示例

```vue
<template>
  <el-form>
    <PetSelector 
      v-model:type="petForm.type"
      v-model:breed="petForm.breed"
    />
  </el-form>
</template>

<script setup>
import { ref } from 'vue'
import PetSelector from '@/components/pet/PetSelector.vue'

const petForm = ref({
  type: '',
  breed: ''
})
</script>
```

## ✅ 总结

这个动态扫描方案提供了：
- 🔄 **零配置管理**: 无需手动维护配置文件，完全基于文件扫描
- 📁 **智能识别**: 根据文件名自动识别类型和品种关系
- 🔄 **热更新支持**: 添加新图片后重启服务器或点击刷新即可更新
- 🖼️ **直观预览**: 选择器中直接显示图片预览
- 📊 **配置透明**: 可查看当前扫描到的所有配置信息

### 优势对比
相比静态配置方案：
- ✅ **维护成本更低**: 添加新宠物只需放入图片文件
- ✅ **扩展性更强**: 支持任意数量的类型和品种
- ✅ **用户友好**: 文件名即显示名称，直观易懂
- ✅ **错误更少**: 避免手动配置文件的语法错误

### 文件命名示例
```
public/
├── avatar_type/
│   ├── 鹦鹉.png          # 生成类型：鹦鹉
│   ├── 狗.png            # 生成类型：狗
│   ├── 猫.png            # 生成类型：猫
│   └── 兔子.png          # 生成类型：兔子
└── avatar_kind/
    ├── 鹦鹉_玄风.png      # 鹦鹉类型下的玄风品种
    ├── 鹦鹉_虎皮.png      # 鹦鹉类型下的虎皮品种
    ├── 狗_金毛.png        # 狗类型下的金毛品种
    ├── 狗_哈士奇.png      # 狗类型下的哈士奇品种
    ├── 猫_波斯.png        # 猫类型下的波斯品种
    └── 猫_布偶.png        # 猫类型下的布偶品种
```

专注于核心需求：**动态类型识别** + **智能品种匹配** + **零配置管理**。

    width="600px"
    @close="handleClose"
  >
    <el-form 
      ref="formRef"
      :model="form"
      :rules="rules"
      label-width="100px"
    >
      <!-- 基本信息 -->
      <el-form-item label="宠物名称" prop="name">
        <el-input v-model="form.name" placeholder="请输入宠物名称" />
      </el-form-item>
      
      <!-- 类型选择 -->
      <PetTypeSelector 
        v-model="form.typeId"
        @type-changed="handleTypeChange"
      />
      
      <!-- 品种选择 -->
      <PetBreedSelector 
        v-model="form.breedId"
        :type-id="form.typeId"
        @breed-changed="handleBreedChange"
      />
      
      <!-- 头像选择 -->
      <PetAvatarPreview 
        v-model="form.avatar"
        :type-id="form.typeId"
        :breed-id="form.breedId"
        :pet-name="form.name"
        @avatar-changed="handleAvatarChange"
      />
      
      <!-- 其他信息 -->
      <el-form-item label="性别" prop="gender">
        <el-radio-group v-model="form.gender">
          <el-radio label="male">雄性</el-radio>
          <el-radio label="female">雌性</el-radio>
          <el-radio label="unknown">未知</el-radio>
        </el-radio-group>
      </el-form-item>
      
      <el-form-item label="出生日期">
        <el-date-picker 
          v-model="form.birthDate"
          type="date"
          placeholder="选择出生日期"
          style="width: 100%"
        />
      </el-form-item>
      
      <el-form-item label="体重 (kg)">
        <el-input-number 
          v-model="form.weight"
          :min="0"
          :max="200"
          :precision="2"
          style="width: 100%"
        />
      </el-form-item>
    </el-form>
    
    <template #footer>
      <el-button @click="handleClose">取消</el-button>
      <el-button 
        type="primary" 
        @click="handleSubmit"
        :loading="submitting"
      >
        保存
      </el-button>
    </template>
  </el-dialog>
</template>

<script setup>
import { ref, reactive } from 'vue'
import { ElMessage } from 'element-plus'
import PetTypeSelector from '@/components/pet/PetTypeSelector.vue'
import PetBreedSelector from '@/components/pet/PetBreedSelector.vue'
import PetAvatarPreview from '@/components/pet/PetAvatarPreview.vue'
import { usePetStore } from '@/stores/pet'

const props = defineProps({
  modelValue: {
    type: Boolean,
    default: false
  }
})

const emit = defineEmits(['update:modelValue', 'pet-added'])

const petStore = usePetStore()
const formRef = ref(null)
const submitting = ref(false)

const visible = computed({
  get: () => props.modelValue,
  set: (value) => emit('update:modelValue', value)
})

const form = reactive({
  name: '',
  typeId: '',
  breedId: '',
  avatar: '',
  gender: '',
  birthDate: null,
  weight: null,
  customType: '',
  customBreed: ''
})

const rules = {
  name: [{ required: true, message: '请输入宠物名称', trigger: 'blur' }],
  typeId: [{ required: true, message: '请选择宠物类型', trigger: 'change' }]
}

// 处理类型变化
const handleTypeChange = ({ typeId, typeName }) => {
  form.typeId = typeId
  if (typeId === 'custom') {
    form.customType = typeName
  } else {
    form.customType = ''
  }
  // 重置品种选择
  form.breedId = ''
  form.customBreed = ''
}

// 处理品种变化
const handleBreedChange = ({ breedId, breedName }) => {
  form.breedId = breedId
  if (breedId === 'custom') {
    form.customBreed = breedName
  } else {
    form.customBreed = ''
  }
}

// 处理头像变化
const handleAvatarChange = (avatarUrl) => {
  form.avatar = avatarUrl
}

// 提交表单
const handleSubmit = async () => {
  try {
    await formRef.value.validate()
    submitting.value = true
    
    const petData = {
      name: form.name,
      type: form.typeId === 'custom' ? form.customType : form.typeId,
      breed: form.breedId === 'custom' ? form.customBreed : form.breedId,
      avatar: form.avatar,
      gender: form.gender,
      birth_date: form.birthDate,
      weight: form.weight
    }
    
    await petStore.addPet(petData)
    
    ElMessage.success('宠物添加成功')
    emit('pet-added', petData)
    handleClose()
  } catch (error) {
    ElMessage.error('添加失败：' + error.message)
  } finally {
    submitting.value = false
  }
}

// 关闭对话框
const handleClose = () => {
  visible.value = false
  // 重置表单
  Object.assign(form, {
    name: '',
    typeId: '',
    breedId: '',
    avatar: '',
    gender: '',
    birthDate: null,
    weight: null,
    customType: '',
    customBreed: ''
  })
  formRef.value?.resetFields()
}
</script>
```

### 第四阶段：优化和扩展

#### 4.1 性能优化
- 实现头像懒加载
- 添加图片缓存机制
- 优化配置文件加载

#### 4.2 用户体验优化
- 添加加载动画
- 实现头像预览放大功能
- 添加拖拽上传支持

#### 4.3 错误处理和边界情况
- 网络错误处理
- 文件格式验证
- 配置文件损坏处理

## 📱 移动端适配

### 响应式设计
```scss
// 移动端适配样式
@media (max-width: 768px) {
  .pet-avatar-preview {
    .avatar-display {
      width: 100px;
      height: 100px;
    }
    
    .default-avatars-grid {
      grid-template-columns: repeat(3, 1fr);
    }
    
    .default-avatar-item {
      img {
        width: 40px;
        height: 40px;
      }
    }
  }
  
  .pet-type-selector,
  .pet-breed-selector {
    .el-select {
      width: 100%;
    }
  }
}
```

### 触摸优化
- 增大触摸目标大小
- 优化滑动和点击体验
- 添加触觉反馈

## 🔧 配置管理工具

### 配置文件验证器
```javascript
// utils/configValidator.js
export class PetConfigValidator {
  static validate(config) {
    const errors = []
    
    // 验证基本结构
    if (!config.petTypes || !Array.isArray(config.petTypes)) {
      errors.push('缺少 petTypes 数组')
    }
    
    // 验证每个宠物类型
    config.petTypes?.forEach((type, index) => {
      if (!type.id) {
        errors.push(`第 ${index + 1} 个宠物类型缺少 id`)
      }
      if (!type.name) {
        errors.push(`第 ${index + 1} 个宠物类型缺少 name`)
      }
      
      // 验证品种
      if (type.breeds && Array.isArray(type.breeds)) {
        type.breeds.forEach((breed, breedIndex) => {
          if (!breed.id) {
            errors.push(`${type.name} 的第 ${breedIndex + 1} 个品种缺少 id`)
          }
          if (!breed.name) {
            errors.push(`${type.name} 的第 ${breedIndex + 1} 个品种缺少 name`)
          }
        })
      }
    })
    
    return {
      isValid: errors.length === 0,
      errors
    }
  }
  
  static async validateAvatars(config) {
    const missingAvatars = []
    
    for (const type of config.petTypes || []) {
      // 检查类型默认头像
      if (type.defaultAvatar) {
        const exists = await this.checkFileExists(type.defaultAvatar)
        if (!exists) {
          missingAvatars.push(`类型头像: ${type.defaultAvatar}`)
        }
      }
      
      // 检查品种头像
      for (const breed of type.breeds || []) {
        if (breed.avatar) {
          const exists = await this.checkFileExists(breed.avatar)
          if (!exists) {
            missingAvatars.push(`品种头像: ${breed.avatar}`)
          }
        }
      }
    }
    
    return missingAvatars
  }
  
  static async checkFileExists(url) {
    try {
      const response = await fetch(url, { method: 'HEAD' })
      return response.ok
    } catch {
      return false
    }
  }
}
```

### 配置文件生成器
```javascript
// utils/configGenerator.js
export class PetConfigGenerator {
  static generateFromAvatars(avatarFiles) {
    const typeMap = new Map()
    
    // 解析头像文件名
    avatarFiles.forEach(file => {
      const parsed = this.parseFileName(file.name)
      if (parsed) {
        if (!typeMap.has(parsed.type)) {
          typeMap.set(parsed.type, {
            id: parsed.type,
            name: this.formatTypeName(parsed.type),
            icon: `${parsed.type}.png`,
            defaultAvatar: `/avatars/types/${parsed.type}.png`,
            breeds: []
          })
        }
        
        if (parsed.breed) {
          const type = typeMap.get(parsed.type)
          type.breeds.push({
            id: parsed.breed,
            name: this.formatBreedName(parsed.breed),
            avatar: `/avatars/breeds/${file.name}`,
            description: ''
          })
        }
      }
    })
    
    return {
      version: '1.0.0',
      lastUpdated: new Date().toISOString().split('T')[0],
      petTypes: Array.from(typeMap.values()),
      customTypes: {
        enabled: true,
        maxCustomTypes: 10,
        defaultAvatar: '/avatars/default/custom.png'
      },
      avatarSettings: {
        supportedFormats: ['png', 'jpg', 'jpeg', 'webp'],
        maxFileSize: '2MB',
        recommendedSize: '200x200',
        fallbackAvatar: '/avatars/default/pet.png'
      }
    }
  }
  
  static parseFileName(fileName) {
    const nameWithoutExt = fileName.replace(/\.[^/.]+$/, '')
    const parts = nameWithoutExt.split('_')
    
    if (parts.length === 1) {
      return { type: parts[0], breed: null }
    } else if (parts.length >= 2) {
      return { type: parts[0], breed: parts.slice(1).join('_') }
    }
    
    return null
  }
  
  static formatTypeName(typeId) {
    const typeNames = {
      cat: '猫咪',
      dog: '狗狗',
      rabbit: '兔子',
      bird: '鸟类',
      fish: '鱼类',
      hamster: '仓鼠',
      guinea_pig: '豚鼠'
    }
    return typeNames[typeId] || typeId
  }
  
  static formatBreedName(breedId) {
    // 将下划线替换为空格，首字母大写
    return breedId
      .split('_')
      .map(word => word.charAt(0).toUpperCase() + word.slice(1))
      .join(' ')
  }
}
```

## 🧪 测试策略

### 单元测试
```javascript
// tests/composables/usePetConfig.test.js
import { describe, it, expect, beforeEach } from 'vitest'
import { usePetConfig } from '@/composables/usePetConfig'

describe('usePetConfig', () => {
  let petConfig
  
  beforeEach(() => {
    petConfig = usePetConfig()
  })
  
  it('should load pet types correctly', () => {
    expect(petConfig.petTypes.value).toBeInstanceOf(Array)
    expect(petConfig.petTypes.value.length).toBeGreaterThan(0)
  })
  
  it('should get breeds by type', () => {
    const catBreeds = petConfig.getBreedsByType('cat')
    expect(catBreeds).toBeInstanceOf(Array)
  })
  
  it('should get default avatar for type', () => {
    const avatar = petConfig.getDefaultAvatar('cat')
    expect(avatar).toContain('/avatars/')
  })
  
  it('should get breed-specific avatar', () => {
    const avatar = petConfig.getDefaultAvatar('cat', 'persian')
    expect(avatar).toContain('persian')
  })
})
```

### 组件测试
```javascript
// tests/components/PetTypeSelector.test.js
import { mount } from '@vue/test-utils'
import { describe, it, expect } from 'vitest'
import PetTypeSelector from '@/components/pet/PetTypeSelector.vue'
import ElementPlus from 'element-plus'

describe('PetTypeSelector', () => {
  it('should render pet types', () => {
    const wrapper = mount(PetTypeSelector, {
      global: {
        plugins: [ElementPlus]
      }
    })
    
    expect(wrapper.find('.pet-type-selector').exists()).toBe(true)
  })
  
  it('should emit type-changed event', async () => {
    const wrapper = mount(PetTypeSelector, {
      global: {
        plugins: [ElementPlus]
      }
    })
    
    await wrapper.vm.handleTypeChange('cat')
    expect(wrapper.emitted('type-changed')).toBeTruthy()
  })
})
```

## 📚 使用文档

### 快速开始

1. **安装依赖**
```bash
npm install
```

2. **准备配置文件**
```bash
# 复制示例配置
cp src/config/pet_config.example.json src/config/pet_config.json
```

3. **添加头像资源**
```bash
# 将头像文件放入对应目录
# src/public/avatars/types/
# src/public/avatars/breeds/
```

4. **在组件中使用**
```vue
<template>
  <AddPetForm v-model="showForm" @pet-added="handlePetAdded" />
</template>

<script setup>
import AddPetForm from '@/components/forms/AddPetForm.vue'

const showForm = ref(false)

const handlePetAdded = (petData) => {
  console.log('新宠物已添加:', petData)
}
</script>
```

### API 参考

#### usePetConfig
```javascript
const {
  petTypes,           // 所有宠物类型
  getBreedsByType,    // 根据类型获取品种
  getDefaultAvatar,   // 获取默认头像
  validateConfig      // 验证配置文件
} = usePetConfig()
```

#### usePetAvatars
```javascript
const {
  currentAvatarUrl,   // 当前头像URL
  setDefaultAvatar,   // 设置默认头像
  uploadCustomAvatar, // 上传自定义头像
  resetAvatar         // 重置头像
} = usePetAvatars()
```

## 🔮 未来扩展

### 高级功能
- **AI 品种识别**: 通过上传照片自动识别宠物品种
- **头像生成器**: 基于宠物特征生成个性化头像
- **社区头像库**: 用户共享的头像资源
- **动态头像**: 支持 GIF 和视频头像

### 配置管理增强
- **在线配置编辑器**: 可视化配置文件编辑界面
- **配置版本管理**: 支持配置文件的版本控制和回滚
- **多语言支持**: 配置文件的国际化
- **云端同步**: 配置文件的云端存储和同步

### 性能优化
- **CDN 集成**: 头像资源的 CDN 分发
- **图片压缩**: 自动图片压缩和格式转换
- **缓存策略**: 智能的本地缓存机制
- **懒加载**: 头像的懒加载和预加载

---

## 📝 总结

本实现方案提供了一个完整的宠物配置文件管理系统，通过配置驱动的方式实现了：

✅ **灵活的配置管理**: JSON 配置文件支持动态添加宠物类型和品种  
✅ **智能头像匹配**: 自动根据类型和品种匹配对应的默认头像  
✅ **优秀的用户体验**: 直观的选择界面和流畅的交互体验  
✅ **可扩展的架构**: 模块化设计支持功能的持续扩展  
✅ **完善的错误处理**: 全面的错误处理和边界情况管理  
✅ **移动端适配**: 响应式设计确保在各种设备上的良好体验  

通过这套方案，Hay!Pet 应用将获得更加专业和用户友好的宠物管理体验，为后续功能扩展奠定坚实基础。

## 🚀 立即开始

准备好开始实施这个方案了吗？按照文档中的实施步骤，从第一阶段的基础配置开始，逐步构建完整的宠物配置管理系统。

如有任何问题或需要技术支持，请参考文档中的 API 参考和测试策略部分，或联系开发团队获取帮助。

---

*最后更新时间: 2024-01-15*  
*文档版本: v1.0.0*