# Hay!Pet 项目 Trae AI 对话规则

> 本文档定义了 Trae AI 在 Hay!Pet 项目中进行对话和代码生成时需要遵循的规则和约定。

## 🌐 语言和交流规范

### 默认语言
- **对话语言**: 中文（简体）
- **代码注释**: 中文
- **文档编写**: 中文
- **变量命名**: 英文（遵循驼峰命名法）
- **函数/方法命名**: 英文（遵循驼峰命名法）

### 交流风格
- 使用专业但友好的语调
- 提供清晰、具体的技术建议
- 在解释复杂概念时使用类比和示例
- 优先提供可执行的解决方案

## 🛠️ 技术栈约定

### 核心技术栈
- **前端框架**: Vue 3 + Composition API
- **构建工具**: Vite
- **UI组件库**: Element Plus
- **状态管理**: Pinia
- **路由管理**: Vue Router
- **CSS预处理**: Sass
- **数据库**: Supabase (PostgreSQL)
- **认证系统**: Supabase Auth

### 已安装的第三方库
```json
{
  "动画库": ["@vueuse/motion", "gsap", "animate.css"],
  "图表库": ["vue-echarts", "echarts", "vue-chartjs", "chart.js"],
  "UI增强": ["vue-virtual-scroll-list", "@vueuse/integrations", "cropperjs", "v-viewer"],
  "工具库": ["dayjs", "lodash-es", "nprogress", "file-saver", "vuedraggable"]
}
```

## 📝 代码生成规范

### Vue 组件规范

#### 1. 组件结构
```vue
<template>
  <!-- 模板内容，使用中文注释说明复杂逻辑 -->
</template>

<script setup>
// 导入依赖
import { ref, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'

// 组件属性定义
const props = defineProps({
  // 属性定义，添加中文注释说明用途
})

// 响应式数据
const data = ref(null) // 数据说明

// 计算属性
const computedValue = computed(() => {
  // 计算逻辑说明
  return data.value
})

// 方法定义
const handleAction = () => {
  // 方法功能说明
}

// 生命周期
onMounted(() => {
  // 组件挂载后的初始化逻辑
})
</script>

<style scoped lang="scss">
// 组件样式，使用 Sass 语法
// 遵循 BEM 命名规范
</style>
```

#### 2. 命名约定
- **组件文件**: PascalCase (如: `PetInfoCard.vue`)
- **组件名称**: PascalCase (如: `PetInfoCard`)
- **变量/函数**: camelCase (如: `currentPet`, `handleSubmit`)
- **常量**: UPPER_SNAKE_CASE (如: `API_BASE_URL`)
- **CSS类名**: kebab-case (如: `pet-info-card`)

#### 3. 注释规范
```javascript
/**
 * 获取宠物信息
 * @param {string} petId - 宠物ID
 * @returns {Promise<Object>} 宠物信息对象
 */
const getPetInfo = async (petId) => {
  // 发送API请求获取宠物数据
  const response = await api.get(`/pets/${petId}`)
  return response.data
}

// 单行注释：说明变量用途
const isLoading = ref(false) // 加载状态标识
```

### CSS/Sass 规范

#### 1. 样式组织
```scss
// 1. 变量定义
$primary-color: #409EFF;
$border-radius: 6px;

// 2. 组件根样式
.pet-info-card {
  // 布局属性
  display: flex;
  padding: 16px;
  
  // 视觉属性
  background: white;
  border-radius: $border-radius;
  box-shadow: 0 2px 4px rgba(0, 0, 0, 0.1);
  
  // 子元素样式
  &__header {
    // 头部样式
  }
  
  &__content {
    // 内容样式
  }
  
  // 状态样式
  &:hover {
    box-shadow: 0 4px 8px rgba(0, 0, 0, 0.15);
  }
}
```

#### 2. 响应式设计
```scss
// 使用项目定义的断点
.component {
  // 移动端优先
  padding: 8px;
  
  // 平板端
  @media (min-width: 768px) {
    padding: 16px;
  }
  
  // 桌面端
  @media (min-width: 1200px) {
    padding: 24px;
  }
}
```

### JavaScript 规范

#### 1. 异步处理
```javascript
// 优先使用 async/await
const fetchPetData = async () => {
  try {
    loading.value = true
    const data = await petService.getPets()
    pets.value = data
  } catch (error) {
    console.error('获取宠物数据失败:', error)
    ElMessage.error('获取数据失败，请重试')
  } finally {
    loading.value = false
  }
}
```

#### 2. 错误处理
```javascript
// 统一错误处理模式
const handleError = (error, userMessage = '操作失败') => {
  console.error('错误详情:', error)
  ElMessage.error(userMessage)
}
```

## 🎨 UI/UX 设计原则

### Element Plus 使用规范
- 优先使用 Element Plus 组件
- 保持组件 API 的一致性
- 合理使用组件的 size、type 等属性
- 遵循 Element Plus 的设计语言

### 动画使用指导
```javascript
// 简单动画使用 @vueuse/motion
import { useMotion } from '@vueuse/motion'

const { apply } = useMotion(target, {
  initial: { opacity: 0, y: 20 },
  enter: { opacity: 1, y: 0 }
})

// 复杂动画使用 GSAP
import { gsap } from 'gsap'

const animateCard = () => {
  gsap.fromTo('.card', 
    { opacity: 0, scale: 0.8 },
    { opacity: 1, scale: 1, duration: 0.3, ease: 'back.out(1.7)' }
  )
}
```

## 📁 项目结构约定

### 组件组织
```
src/
├── components/
│   ├── layout/          # 布局组件
│   ├── dashboard/       # 仪表盘组件
│   ├── common/          # 通用组件
│   └── forms/           # 表单组件
├── views/               # 页面组件
├── stores/              # Pinia 状态管理
├── utils/               # 工具函数
├── composables/         # 组合式函数
└── styles/              # 全局样式
```

### 文件命名
- **组件**: `PetInfoCard.vue`
- **页面**: `PetProfileView.vue`
- **Store**: `petStore.js`
- **工具**: `dateUtils.js`
- **样式**: `variables.scss`

## 🔧 开发工作流

### 服务运行规则
- **不自动运行后台服务**: 在生成或修改代码后，不要自动运行开发服务器或后台服务，除非用户明确要求
- **手动启动**: 提供启动命令供用户手动执行，而不是自动执行
- **服务状态**: 如需启动服务，明确告知用户如何停止服务

### 代码生成优先级
1. **安全性**: 确保数据验证和错误处理
2. **用户体验**: 提供加载状态和友好的错误提示
3. **性能**: 合理使用缓存和懒加载
4. **可维护性**: 清晰的代码结构和注释
5. **响应式**: 确保移动端兼容性

### 常用模式

#### 1. API 调用模式
```javascript
// composables/usePetApi.js
import { ref } from 'vue'
import { supabase } from '@/utils/supabase'

export const usePetApi = () => {
  const loading = ref(false)
  const error = ref(null)
  
  const getPets = async () => {
    try {
      loading.value = true
      error.value = null
      
      const { data, error: apiError } = await supabase
        .from('pets')
        .select('*')
      
      if (apiError) throw apiError
      return data
    } catch (err) {
      error.value = err.message
      throw err
    } finally {
      loading.value = false
    }
  }
  
  return { loading, error, getPets }
}
```

#### 2. 表单处理模式
```javascript
// 表单验证和提交
const form = ref({
  name: '',
  breed: '',
  birthDate: ''
})

const rules = {
  name: [{ required: true, message: '请输入宠物名称', trigger: 'blur' }],
  breed: [{ required: true, message: '请选择宠物品种', trigger: 'change' }]
}

const handleSubmit = async () => {
  try {
    await formRef.value.validate()
    // 提交逻辑
    ElMessage.success('保存成功')
  } catch (error) {
    ElMessage.error('请检查表单信息')
  }
}
```

## 📚 文档和注释要求

### 组件文档
每个组件应包含：
- 组件用途说明
- Props 参数说明
- Events 事件说明
- Slots 插槽说明
- 使用示例

### 函数文档
```javascript
/**
 * 格式化宠物年龄显示
 * @param {Date} birthDate - 宠物出生日期
 * @param {string} format - 格式化类型 ('years' | 'months' | 'auto')
 * @returns {string} 格式化后的年龄字符串
 * @example
 * formatPetAge(new Date('2020-01-01'), 'auto') // "3岁2个月"
 */
const formatPetAge = (birthDate, format = 'auto') => {
  // 实现逻辑
}
```

## 🚀 性能优化指导

### 组件优化
- 合理使用 `v-memo` 和 `v-once`
- 大列表使用虚拟滚动 (`vue-virtual-scroll-list`)
- 图片懒加载和压缩
- 组件按需导入

### 状态管理
- 合理划分 Store 模块
- 使用 computed 进行数据派生
- 避免不必要的响应式数据

## 🔒 安全规范

### 数据验证
- 前端表单验证
- API 参数验证
- XSS 防护
- CSRF 防护

### 权限控制
```javascript
// 路由守卫示例
router.beforeEach((to, from, next) => {
  const userStore = useUserStore()
  
  if (to.meta.requiresAuth && !userStore.isAuthenticated) {
    next('/login')
  } else {
    next()
  }
})
```

## 📱 移动端适配

### 响应式设计
- 移动端优先的设计思路
- 合适的触摸目标大小 (最小 44px)
- 优化的表单体验
- 适配不同屏幕密度

### 性能优化
- 图片优化和懒加载
- 减少不必要的动画
- 优化首屏加载时间

---

**注意**: 本规则文档会根据项目发展和技术栈更新进行调整，请定期查看最新版本。