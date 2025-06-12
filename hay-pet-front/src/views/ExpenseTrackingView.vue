<template>
  <div class="expense-tracking-view">
    <h2>花费记录</h2>
    <el-button type="primary" @click="showAddDialog = true" style="margin-bottom: 20px;">添加花费</el-button>

    <!-- 花费列表 -->
    <el-table :data="expenses" style="width: 100%">
      <el-table-column prop="date" label="日期" width="180"></el-table-column>
      <el-table-column prop="category" label="类别" width="150"></el-table-column>
      <el-table-column prop="amount" label="金额 (元)" width="120">
        <template #default="scope">
          {{ parseFloat(scope.row.amount).toFixed(2) }}
        </template>
      </el-table-column>
      <el-table-column prop="description" label="描述"></el-table-column>
      <el-table-column label="操作" width="120">
        <template #default="scope">
          <el-button link type="primary" size="small" @click="editExpense(scope.row)">编辑</el-button>
          <el-button link type="danger" size="small" @click="deleteExpense(scope.row.id)">删除</el-button>
        </template>
      </el-table-column>
    </el-table>

    <!-- 统计信息 -->
    <el-card style="margin-top: 20px;">
      <template #header>
        <div>统计信息</div>
      </template>
      <p>总花费: {{ totalExpenses.toFixed(2) }} 元</p>
      <!-- 更多统计图表占位 -->
      <p>按类别统计图表将显示在此处。</p>
    </el-card>

    <!-- 添加/编辑花费对话框 -->
    <el-dialog v-model="showAddDialog" :title="isEditMode ? '编辑花费' : '添加花费'">
      <el-form :model="currentExpense" label-width="100px">
        <el-form-item label="日期">
          <el-date-picker v-model="currentExpense.date" type="date" placeholder="选择日期"></el-date-picker>
        </el-form-item>
        <el-form-item label="类别">
          <el-select v-model="currentExpense.category" placeholder="选择类别">
            <el-option label="食物" value="食物"></el-option>
            <el-option label="医疗" value="医疗"></el-option>
            <el-option label="玩具" value="玩具"></el-option>
            <el-option label="用品" value="用品"></el-option>
            <el-option label="其他" value="其他"></el-option>
          </el-select>
        </el-form-item>
        <el-form-item label="金额 (元)">
          <el-input-number v-model="currentExpense.amount" :precision="2" :step="0.1" :min="0"></el-input-number>
        </el-form-item>
        <el-form-item label="描述">
          <el-input type="textarea" v-model="currentExpense.description"></el-input>
        </el-form-item>
      </el-form>
      <template #footer>
        <span class="dialog-footer">
          <el-button @click="showAddDialog = false">取消</el-button>
          <el-button type="primary" @click="saveExpense">保存</el-button>
        </span>
      </template>
    </el-dialog>

  </div>
</template>

<script setup>
import { ref, onMounted, computed } from 'vue';

const expenses = ref([]);
const showAddDialog = ref(false);
const isEditMode = ref(false);
const currentExpense = ref({
  id: null,
  date: '',
  category: '',
  amount: 0,
  description: ''
});

const fetchExpenses = () => {
  expenses.value = [
    { id: 1, date: '2023-10-02', category: '食物', amount: 150.00, description: '猫粮一袋' },
    { id: 2, date: '2023-10-10', category: '医疗', amount: 300.50, description: '体检费用' },
  ];
  console.log('获取花费记录');
};

const totalExpenses = computed(() => {
  return expenses.value.reduce((sum, expense) => sum + parseFloat(expense.amount), 0);
});

const saveExpense = () => {
  if (isEditMode.value) {
    const index = expenses.value.findIndex(e => e.id === currentExpense.value.id);
    if (index !== -1) {
      expenses.value.splice(index, 1, { ...currentExpense.value });
    }
    console.log('编辑花费:', currentExpense.value);
  } else {
    const newExpense = { ...currentExpense.value, id: Date.now() };
    expenses.value.push(newExpense);
    console.log('添加花费:', newExpense);
  }
  showAddDialog.value = false;
  resetCurrentExpense();
};

const editExpense = (expense) => {
  isEditMode.value = true;
  currentExpense.value = { ...expense };
  showAddDialog.value = true;
};

const deleteExpense = (id) => {
  expenses.value = expenses.value.filter(e => e.id !== id);
  console.log('删除花费, ID:', id);
};

const resetCurrentExpense = () => {
  isEditMode.value = false;
  currentExpense.value = {
    id: null,
    date: '',
    category: '',
    amount: 0,
    description: ''
  };
};

onMounted(() => {
  fetchExpenses();
});

</script>

<style scoped>
.expense-tracking-view {
  padding: 20px;
}
.dialog-footer button:first-child {
  margin-right: 10px;
}
</style>