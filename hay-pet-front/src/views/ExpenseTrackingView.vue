<template>
  <div class="expense-tracking-view">
    <div v-if="!currentPetId" class="no-pet-selected">
      <el-empty description="请先在左侧选择一个宠物以查看或记录花费"></el-empty>
    </div>
    <div v-else>
      <div class="expense-actions">
        <el-button type="primary" @click="openAddDialog">
          <el-icon><Plus /></el-icon>
          添加花费记录
        </el-button>
        <el-button 
          v-if="selectedRecords.length > 0" 
          type="danger" 
          @click="batchDeleteRecords"
        >
          <el-icon><Delete /></el-icon>
          删除选中 ({{ selectedRecords.length }})
        </el-button>
      </div>

      <!-- 统计卡片 -->
      <el-row :gutter="20" style="margin-bottom: 20px;">
        <el-col :span="8">
          <el-card class="stat-card">
            <div class="stat-content">
              <div class="stat-value">{{ formatCurrency(totalExpenses) }}</div>
              <div class="stat-label">总花费</div>
            </div>
          </el-card>
        </el-col>
        <el-col :span="8">
          <el-card class="stat-card">
            <div class="stat-content">
              <div class="stat-value">{{ formatCurrency(monthlyExpenses) }}</div>
              <div class="stat-label">本月花费</div>
            </div>
          </el-card>
        </el-col>
        <el-col :span="8">
          <el-card class="stat-card">
            <div class="stat-content">
              <div class="stat-value">{{ expenseRecords.length }}</div>
              <div class="stat-label">记录总数</div>
            </div>
          </el-card>
        </el-col>
      </el-row>

      <!-- 花费记录表格 -->
      <el-table 
        :data="expenseRecords" 
        style="width: 100%" 
        @selection-change="handleSelectionChange"
        empty-text="暂无花费记录"
      >
        <el-table-column type="selection" width="55"></el-table-column>
        <el-table-column prop="date" label="日期" width="120">
          <template #default="scope">
            <span :title="formatFullDateTime(scope.row.created_at)">
              {{ formatDate(scope.row.date) }}
            </span>
          </template>
        </el-table-column>
        <el-table-column prop="category" label="类别" width="120"></el-table-column>
        <el-table-column prop="amount" label="金额" width="120">
          <template #default="scope">
            {{ formatCurrency(scope.row.amount) }}
          </template>
        </el-table-column>
        <el-table-column prop="description" label="描述" show-overflow-tooltip></el-table-column>
        <el-table-column prop="notes" label="备注" show-overflow-tooltip></el-table-column>
        <el-table-column label="操作" width="150">
          <template #default="scope">
            <el-button link type="primary" size="small" @click="editRecord(scope.row)">
              编辑
            </el-button>
            <el-button link type="danger" size="small" @click="deleteRecord(scope.row.id)">
              删除
            </el-button>
          </template>
        </el-table-column>
      </el-table>

      <!-- 按类别统计图表 -->
      <el-card style="margin-top: 20px;">
        <template #header>
          <div class="card-header">
            <span>按类别统计</span>
          </div>
        </template>
        <div class="category-stats">
          <div v-for="stat in categoryStats" :key="stat.category" class="category-item">
            <div class="category-name">{{ stat.category }}</div>
            <div class="category-amount">{{ formatCurrency(stat.amount) }}</div>
            <div class="category-percentage">{{ stat.percentage }}%</div>
          </div>
        </div>
      </el-card>

      <!-- 添加/编辑花费对话框 -->
      <el-dialog 
        v-model="dialogVisible" 
        :title="isEditMode ? '编辑花费记录' : '添加花费记录'"
        width="500px"
        @close="resetForm"
      >
        <el-form ref="formRef" :model="form" :rules="rules" label-width="100px">
          <el-form-item label="日期" prop="date">
            <el-date-picker 
              v-model="form.date" 
              type="date" 
              placeholder="选择日期"
              style="width: 100%;"
            ></el-date-picker>
          </el-form-item>
          <el-form-item label="类别" prop="category">
            <el-select v-model="form.category" placeholder="选择类别" style="width: 100%;">
              <el-option label="食物" value="食物"></el-option>
              <el-option label="医疗" value="医疗"></el-option>
              <el-option label="玩具" value="玩具"></el-option>
              <el-option label="用品" value="用品"></el-option>
              <el-option label="美容" value="美容"></el-option>
              <el-option label="训练" value="训练"></el-option>
              <el-option label="其他" value="其他"></el-option>
            </el-select>
          </el-form-item>
          <el-form-item label="金额" prop="amount">
            <el-input-number 
              v-model="form.amount" 
              :precision="2" 
              :step="0.1" 
              :min="0"
              style="width: 100%;"
            ></el-input-number>
          </el-form-item>
          <el-form-item label="描述" prop="description">
            <el-input 
              v-model="form.description" 
              type="textarea" 
              :rows="3"
              placeholder="请输入花费描述"
            ></el-input>
          </el-form-item>
          <el-form-item label="备注">
            <el-input 
              v-model="form.notes" 
              type="textarea" 
              :rows="2"
              placeholder="可选备注信息"
            ></el-input>
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="dialogVisible = false">取消</el-button>
            <el-button type="primary" @click="saveRecord" :loading="saving">
              {{ isEditMode ? '更新' : '保存' }}
            </el-button>
          </span>
        </template>
      </el-dialog>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, onBeforeUnmount, inject } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import { Plus, Delete } from '@element-plus/icons-vue'

const supabase = inject('supabase')
const globalSettings = inject('globalSettings')

// 响应式数据
const currentPetId = ref(null)
const expenseRecords = ref([])
const selectedRecords = ref([])
const dialogVisible = ref(false)
const isEditMode = ref(false)
const saving = ref(false)
const formRef = ref(null)

// 表单数据
const form = ref({
  id: null,
  date: new Date(),
  category: '',
  amount: null,
  description: '',
  notes: ''
})

// 表单验证规则
const rules = {
  date: [{ required: true, message: '请选择日期', trigger: 'change' }],
  category: [{ required: true, message: '请选择类别', trigger: 'change' }],
  amount: [
    { required: true, message: '请输入金额', trigger: 'blur' },
    { type: 'number', min: 0.01, message: '金额必须大于0', trigger: 'blur' }
  ]
  // description 字段改为非必填
}

// 计算属性
const totalExpenses = computed(() => {
  return expenseRecords.value.reduce((sum, record) => sum + parseFloat(record.amount || 0), 0)
})

const monthlyExpenses = computed(() => {
  const currentMonth = new Date().getMonth()
  const currentYear = new Date().getFullYear()
  return expenseRecords.value
    .filter(record => {
      const recordDate = new Date(record.date)
      return recordDate.getMonth() === currentMonth && recordDate.getFullYear() === currentYear
    })
    .reduce((sum, record) => sum + parseFloat(record.amount || 0), 0)
})

const categoryStats = computed(() => {
  const stats = {}
  expenseRecords.value.forEach(record => {
    const category = record.category
    if (!stats[category]) {
      stats[category] = 0
    }
    stats[category] += parseFloat(record.amount || 0)
  })
  
  const total = totalExpenses.value
  return Object.entries(stats)
    .map(([category, amount]) => ({
      category,
      amount,
      percentage: total > 0 ? ((amount / total) * 100).toFixed(1) : 0
    }))
    .sort((a, b) => b.amount - a.amount)
})

// 工具函数
const formatDate = (date) => {
  if (!date) return ''
  return new Date(date).toLocaleDateString('zh-CN')
}

const formatFullDateTime = (datetime) => {
  if (!datetime) return ''
  return new Date(datetime).toLocaleString('zh-CN')
}

const formatCurrency = (amount) => {
  return `¥${parseFloat(amount || 0).toFixed(2)}`
}

// 数据操作函数
const fetchExpenseRecords = async () => {
  if (!currentPetId.value) return
  
  try {
    const { data, error } = await supabase
      .from('expense_records')
      .select('*')
      .eq('pet_id', currentPetId.value)
      .order('date', { ascending: false })
    
    if (error) throw error
    expenseRecords.value = data || []
  } catch (error) {
    console.error('获取花费记录失败:', error)
    ElMessage.error('获取花费记录失败')
  }
}

const saveRecord = async () => {
  if (!formRef.value || !currentPetId.value) {
    ElMessage.error('请先选择一个宠物')
    return
  }
  
  try {
    await formRef.value.validate()
    saving.value = true
    
    const recordData = {
      pet_id: currentPetId.value,
      category: Array.isArray(form.value.category) ? form.value.category[0] : form.value.category,
      amount: form.value.amount,
      date: form.value.date,
      description: Array.isArray(form.value.description) ? form.value.description[0] : form.value.description,
      notes: form.value.notes || null
    }
    
    console.log('保存记录数据:', recordData)
    
    let result
    if (isEditMode.value) {
      result = await supabase
        .from('expense_records')
        .update(recordData)
        .eq('id', form.value.id)
    } else {
      result = await supabase
        .from('expense_records')
        .insert([recordData])
    }
    
    if (result.error) throw result.error
    
    ElMessage.success(isEditMode.value ? '花费记录更新成功' : '花费记录添加成功')
    dialogVisible.value = false
    await fetchExpenseRecords()
  } catch (error) {
    console.error('保存花费记录失败:', error)
    ElMessage.error('保存花费记录失败')
  } finally {
    saving.value = false
  }
}

const editRecord = (record) => {
  isEditMode.value = true
  form.value = {
    id: record.id,
    date: new Date(record.date),
    category: Array.isArray(record.category) ? record.category[0] : record.category,
    amount: parseFloat(record.amount),
    description: Array.isArray(record.description) ? record.description[0] : record.description,
    notes: record.notes || ''
  }
  dialogVisible.value = true
}

const deleteRecord = async (id) => {
  try {
    await ElMessageBox.confirm(
      '确定要删除这条花费记录吗？',
      '确认删除',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    )
    
    const { error } = await supabase
      .from('expense_records')
      .delete()
      .eq('id', id)
    
    if (error) throw error
    
    ElMessage.success('花费记录删除成功')
    await fetchExpenseRecords()
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除花费记录失败:', error)
      ElMessage.error('删除花费记录失败')
    }
  }
}

const batchDeleteRecords = async () => {
  try {
    await ElMessageBox.confirm(
      `确定要删除选中的 ${selectedRecords.value.length} 条花费记录吗？`,
      '批量删除确认',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    )
    
    const ids = selectedRecords.value.map(record => record.id)
    const { error } = await supabase
      .from('expense_records')
      .delete()
      .in('id', ids)
    
    if (error) throw error
    
    ElMessage.success(`成功删除 ${selectedRecords.value.length} 条花费记录`)
    selectedRecords.value = []
    await fetchExpenseRecords()
  } catch (error) {
    if (error !== 'cancel') {
      console.error('批量删除花费记录失败:', error)
      ElMessage.error('批量删除花费记录失败')
    }
  }
}

const handleSelectionChange = (selection) => {
  selectedRecords.value = selection
}

const openAddDialog = () => {
  isEditMode.value = false
  resetForm()
  dialogVisible.value = true
}

const resetForm = () => {
  form.value = {
    id: null,
    date: new Date(),
    category: '',
    amount: null,
    description: '',
    notes: ''
  }
  if (formRef.value) {
    formRef.value.clearValidate()
  }
}

const handleCurrentPetChanged = (event) => {
  const petId = event.detail?.petId || event
  currentPetId.value = petId
  if (petId) {
    fetchExpenseRecords()
  } else {
    expenseRecords.value = []
  }
}

// 生命周期
onMounted(() => {
  // 监听当前宠物变化
  window.addEventListener('currentPetChanged', handleCurrentPetChanged, { passive: true })
  
  // 获取当前选中的宠物ID
  const petId = localStorage.getItem('currentPetId')
  if (petId) {
    currentPetId.value = petId
    fetchExpenseRecords()
  } else {
    // 在模拟模式下设置默认宠物ID
    currentPetId.value = 'mock-pet-1'
    localStorage.setItem('currentPetId', 'mock-pet-1')
    fetchExpenseRecords()
  }
})

onBeforeUnmount(() => {
  window.removeEventListener('currentPetChanged', handleCurrentPetChanged)
})
</script>

<style scoped>
.expense-tracking-view {
  padding: 20px;
}

.no-pet-selected {
  display: flex;
  justify-content: center;
  align-items: center;
  height: 400px;
}

.expense-actions {
  margin-bottom: 20px;
}

.expense-actions .el-button {
  margin-right: 10px;
}

.stat-card {
  text-align: center;
}

.stat-content {
  padding: 20px;
}

.stat-value {
  font-size: 24px;
  font-weight: bold;
  color: #409eff;
  margin-bottom: 8px;
}

.stat-label {
  font-size: 14px;
  color: #909399;
}

.category-stats {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(200px, 1fr));
  gap: 16px;
}

.category-item {
  padding: 16px;
  border: 1px solid #ebeef5;
  border-radius: 4px;
  text-align: center;
}

.category-name {
  font-weight: bold;
  margin-bottom: 8px;
}

.category-amount {
  font-size: 18px;
  color: #409eff;
  margin-bottom: 4px;
}

.category-percentage {
  font-size: 12px;
  color: #909399;
}

.card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.dialog-footer {
  text-align: right;
}

.dialog-footer .el-button {
  margin-left: 10px;
}
</style>