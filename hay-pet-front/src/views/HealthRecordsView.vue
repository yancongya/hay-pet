<template>
  <div class="health-records-view">
    <div v-if="!currentPetId" class="no-pet-selected">
      <el-empty description="请先在左侧选择一个宠物以查看健康记录" />
    </div>
    <div v-else>
      <!-- 页面标题和操作按钮 -->
      <div class="page-header">
        <div class="header-content">
          <h2 class="page-title">健康记录</h2>
          <div class="header-actions">
            <el-button
              class="add-record-btn"
              type="primary"
              size="large"
              @click="openAddDialog"
            >
              <el-icon class="add-icon"><Plus /></el-icon>
              <span class="btn-text">添加健康记录</span>
            </el-button>
          </div>
        </div>
      </div>

      <!-- 日历面板 -->
      <div class="calendar-section">
        <el-card class="calendar-card" shadow="hover">
          <template #header>
            <div class="calendar-header">
              <div class="calendar-title-section">
                <span class="calendar-title">日历视图</span>
                <div class="current-date-info">
                  {{ formatCurrentDate(selectedDate) }}
                </div>
              </div>
              <div class="calendar-controls">
                <div class="date-navigation">
                  <!-- 年份选择器 -->
                  <el-select
                    v-model="currentYear"
                    @change="handleYearChange"
                    size="small"
                    class="year-selector"
                    placeholder="年份"
                  >
                    <el-option
                      v-for="year in yearOptions"
                      :key="year"
                      :label="`${year}年`"
                      :value="year"
                    />
                  </el-select>

                  <!-- 月份选择器 -->
                  <el-select
                    v-model="currentMonth"
                    @change="handleMonthChange"
                    size="small"
                    class="month-selector"
                    placeholder="月份"
                  >
                    <el-option
                      v-for="(month, index) in monthOptions"
                      :key="index"
                      :label="month"
                      :value="index"
                    />
                  </el-select>

                  <!-- 今天按钮 -->
                  <el-button
                    @click="goToToday"
                    size="small"
                    type="primary"
                    class="today-btn"
                  >
                    <el-icon><Calendar /></el-icon>
                    今天
                  </el-button>
                </div>

                <el-button-group class="view-toggle">
                  <el-button
                    :type="calendarView === 'month' ? 'primary' : 'default'"
                    @click="calendarView = 'month'"
                    size="small"
                  >月视图</el-button>
                  <el-button
                    :type="calendarView === 'week' ? 'primary' : 'default'"
                    @click="calendarView = 'week'"
                    size="small"
                  >周视图</el-button>
                </el-button-group>
              </div>
            </div>
          </template>
          <el-calendar
            v-model="selectedDate"
            class="health-calendar"
            @pick="handleDatePick"
            ref="calendarRef"
          >
            <template #date-cell="{ data }">
              <div
                class="calendar-cell"
                :class="{
                  'has-records': getRecordsForDate(data.day).length > 0,
                  'selected-date': isSelectedDate(data.day)
                }"
                @click="handleDateClick(data.day)"
                @mouseenter="handleDateHover(data.day, $event)"
                @mouseleave="handleDateLeave"
              >
                <div class="date-number">{{ data.day.split('-').pop() }}</div>
                <div class="record-indicators" v-if="getRecordsForDate(data.day).length > 0">
                  <div
                    v-for="record in getRecordsForDate(data.day).slice(0, 3)"
                    :key="record.id"
                    :class="['record-dot', getRecordTypeClass(record.record_type)]"
                  ></div>
                  <div
                    v-if="getRecordsForDate(data.day).length > 3"
                    class="more-indicator"
                  >+{{ getRecordsForDate(data.day).length - 3 }}</div>
                </div>
              </div>
            </template>
          </el-calendar>
        </el-card>
      </div>

      <!-- 悬浮提示框 -->
      <div
        v-if="showTooltip && tooltipRecords.length > 0"
        class="records-tooltip"
        :style="tooltipStyle"
      >
        <div class="tooltip-header">
          <el-icon><Calendar /></el-icon>
          {{ formatTooltipDate(tooltipDate) }}
        </div>
        <div class="tooltip-content">
          <div
            v-for="(record, index) in tooltipRecords.slice(0, 5)"
            :key="record.id"
            class="tooltip-record"
          >
            <el-tag
              :type="getRecordTypeTag(record.record_type)"
              size="small"
              class="record-type-tag"
            >
              {{ getRecordTypeLabel(record.record_type) }}
            </el-tag>
            <span class="record-desc">
              {{ truncateDescription(record.description) }}
            </span>
          </div>
          <div
            v-if="tooltipRecords.length > 5"
            class="more-records-hint"
          >
            还有 {{ tooltipRecords.length - 5 }} 条记录...
          </div>
        </div>
      </div>

      <!-- 统计卡片面板 -->
      <div v-if="healthRecords.length > 0" class="stats-section">
        <div class="stats-grid">
          <el-card class="stat-card total-records" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Document /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">总记录数</div>
                <div class="stat-value">{{ healthRecords.length }}</div>
                <div class="stat-date">全部记录</div>
              </div>
            </div>
          </el-card>

          <el-card class="stat-card month-records" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Calendar /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">本月记录</div>
                <div class="stat-value">{{ monthlyRecords }}</div>
                <div class="stat-date">{{ currentMonthDisplay }}</div>
              </div>
            </div>
          </el-card>

          <el-card class="stat-card pending-reminders" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Bell /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">待处理提醒</div>
                <div class="stat-value">{{ pendingReminders }}</div>
                <div class="stat-date">需要关注</div>
              </div>
            </div>
          </el-card>

          <el-card class="stat-card recent-activity" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Clock /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">最近活动</div>
                <div class="stat-value">{{ recentActivity }}</div>
                <div class="stat-date">{{ latestRecordDate }}</div>
              </div>
            </div>
          </el-card>
        </div>
      </div>

      <!-- 分类筛选和视图切换 -->
      <div class="filter-section">
        <el-card shadow="hover">
          <div class="filter-content">
            <div class="filter-left">
              <div class="filter-group">
                <span class="filter-label">记录类型：</span>
                <el-radio-group v-model="selectedRecordType" @change="handleTypeFilter">
                  <el-radio-button value="">全部</el-radio-button>
                  <el-radio-button value="vaccination">疫苗</el-radio-button>
                  <el-radio-button value="checkup">体检</el-radio-button>
                  <el-radio-button value="medication">用药</el-radio-button>
                  <el-radio-button value="other">其他</el-radio-button>
                </el-radio-group>
              </div>
            </div>
            <div class="filter-right">
              <div class="view-controls">
                <span class="view-label">视图模式：</span>
                <el-radio-group v-model="viewMode" @change="handleViewModeChange">
                  <el-radio-button value="cards">卡片</el-radio-button>
                  <el-radio-button value="timeline">时间线</el-radio-button>
                  <el-radio-button value="table">表格</el-radio-button>
                </el-radio-group>
              </div>
              <el-button
                v-if="selectedRecords.length > 0"
                class="delete-batch-btn"
                type="danger"
                size="default"
                @click="batchDeleteRecords"
              >
                <el-icon class="delete-icon"><Delete /></el-icon>
                <span class="btn-text">删除选中 ({{ selectedRecords.length }})</span>
              </el-button>
            </div>
          </div>
        </el-card>
      </div>

      <!-- 记录展示区域 -->
      <div class="records-section">
        <!-- 卡片视图 -->
        <div v-if="viewMode === 'cards'" class="cards-view">
          <div v-if="filteredRecords.length > 0" class="records-grid">
            <el-card
              v-for="record in filteredRecords"
              :key="record.id"
              class="record-card"
              shadow="hover"
              @click="selectRecord(record)"
              :class="{ 'selected': selectedRecords.includes(record) }"
            >
              <div class="record-content">
                <div class="record-header">
                  <div class="record-type-badge">
                    <el-tag :type="getRecordTypeTag(record.record_type)" size="large">
                      {{ getRecordTypeLabel(record.record_type) }}
                    </el-tag>
                  </div>
                  <div class="record-date">
                    <el-icon><Calendar /></el-icon>
                    {{ formatDate(record.date) }}
                  </div>
                </div>
                <div class="record-body">
                  <div class="record-description">
                    {{ record.description || '无描述' }}
                  </div>
                  <div v-if="record.next_due_date" class="record-reminder">
                    <el-icon><Bell /></el-icon>
                    下次提醒：{{ formatDate(record.next_due_date) }}
                  </div>
                </div>
                <div class="record-actions">
                  <el-button type="primary" link @click.stop="editRecord(record)">
                    <el-icon><Edit /></el-icon>
                  </el-button>
                  <el-button type="danger" link @click.stop="deleteRecord(record.id)">
                    <el-icon><Delete /></el-icon>
                  </el-button>
                </div>
              </div>
            </el-card>
          </div>
          <el-empty v-else description="暂无健康记录，快去添加吧！">
            <el-button type="primary" @click="openAddDialog">
              <el-icon><Plus /></el-icon>
              添加第一条记录
            </el-button>
          </el-empty>
        </div>

        <!-- 时间线视图 -->
        <div v-else-if="viewMode === 'timeline'" class="timeline-view">
          <el-card shadow="hover">
            <template #header>
              <span class="timeline-title">健康记录时间线</span>
            </template>
            <el-timeline v-if="filteredRecords.length > 0">
              <el-timeline-item
                v-for="record in sortedRecords"
                :key="record.id"
                :timestamp="formatFullDateTime(record.date)"
                placement="top"
                :type="getTimelineType(record.record_type)"
                size="large"
              >
                <el-card class="timeline-card" shadow="never">
                  <div class="timeline-content">
                    <div class="timeline-header">
                      <el-tag :type="getRecordTypeTag(record.record_type)">
                        {{ getRecordTypeLabel(record.record_type) }}
                      </el-tag>
                      <div class="timeline-actions">
                        <el-button type="primary" link @click="editRecord(record)">
                          <el-icon><Edit /></el-icon>
                        </el-button>
                        <el-button type="danger" link @click="deleteRecord(record.id)">
                          <el-icon><Delete /></el-icon>
                        </el-button>
                      </div>
                    </div>
                    <div class="timeline-body">
                      <p>{{ record.description || '无描述' }}</p>
                      <div v-if="record.next_due_date" class="timeline-reminder">
                        <el-icon><Bell /></el-icon>
                        下次提醒：{{ formatDate(record.next_due_date) }}
                      </div>
                    </div>
                  </div>
                </el-card>
              </el-timeline-item>
            </el-timeline>
            <el-empty v-else description="暂无健康记录，快去添加吧！">
              <el-button type="primary" @click="openAddDialog">
                <el-icon><Plus /></el-icon>
                添加第一条记录
              </el-button>
            </el-empty>
          </el-card>
        </div>

        <!-- 表格视图 -->
        <div v-else-if="viewMode === 'table'" class="table-view">
          <el-card shadow="hover">
            <template #header>
              <div class="table-header">
                <span class="table-title">记录列表</span>
              </div>
            </template>
            <el-table
              v-if="filteredRecords.length > 0"
              :data="filteredRecords"
              style="width: 100%"
              @selection-change="handleSelectionChange"
              :row-class-name="tableRowClassName"
            >
              <el-table-column type="selection" width="55" />
              <el-table-column label="日期" width="180">
                <template #default="{ row }">
                  <div class="date-cell">
                    <el-icon class="date-icon"><Calendar /></el-icon>
                    <span :title="formatFullDateTime(row.date)">{{ formatDate(row.date) }}</span>
                  </div>
                </template>
              </el-table-column>
              <el-table-column label="类型" width="120">
                <template #default="{ row }">
                  <el-tag :type="getRecordTypeTag(row.record_type)">
                    {{ getRecordTypeLabel(row.record_type) }}
                  </el-tag>
                </template>
              </el-table-column>
              <el-table-column label="描述">
                <template #default="{ row }">
                  <span class="description-text">{{ row.description || '-' }}</span>
                </template>
              </el-table-column>
              <el-table-column label="下次提醒" width="150">
                <template #default="{ row }">
                  <span v-if="row.next_due_date" class="reminder-text">
                    <el-icon><Bell /></el-icon>
                    {{ formatDate(row.next_due_date) }}
                  </span>
                  <span v-else>-</span>
                </template>
              </el-table-column>
              <el-table-column label="操作" width="150">
                <template #default="{ row }">
                  <div class="action-buttons">
                    <el-button type="primary" link @click="editRecord(row)">
                      <el-icon><Edit /></el-icon>
                    </el-button>
                    <el-button type="danger" link @click="deleteRecord(row.id)">
                      <el-icon><Delete /></el-icon>
                    </el-button>
                  </div>
                </template>
              </el-table-column>
            </el-table>
            <el-empty v-else description="暂无健康记录，快去添加吧！">
              <el-button type="primary" @click="openAddDialog">
                <el-icon><Plus /></el-icon>
                添加第一条记录
              </el-button>
            </el-empty>
          </el-card>
        </div>
      </div>

      <!-- 添加/编辑记录对话框 -->
      <el-dialog v-model="showAddDialog" :title="isEditMode ? '编辑健康记录' : '添加健康记录'" width="500px">
        <el-form :model="currentRecord" label-width="100px">
          <el-form-item label="日期" required>
            <el-date-picker 
              v-model="currentRecord.date" 
              type="date" 
              placeholder="选择记录日期" 
              style="width: 100%;"
              format="YYYY-MM-DD"
              value-format="YYYY-MM-DD"
            ></el-date-picker>
          </el-form-item>
          <el-form-item label="记录类型" required>
            <el-select v-model="currentRecord.record_type" placeholder="选择类型" style="width: 100%;">
              <el-option
                v-for="item in recordTypes"
                :key="item.value"
                :label="item.label"
                :value="item.value">
              </el-option>
            </el-select>
          </el-form-item>
          <el-form-item label="描述/备注">
            <el-input type="textarea" :rows="3" v-model="currentRecord.notes" placeholder="请输入详细描述或备注信息"></el-input>
          </el-form-item>
          <el-form-item label="下次提醒日期">
            <el-date-picker 
              v-model="currentRecord.next_due_date" 
              type="date" 
              placeholder="选择下次提醒日期 (可选)" 
              style="width: 100%;"
              format="YYYY-MM-DD"
              value-format="YYYY-MM-DD"
              clearable
            ></el-date-picker>
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showAddDialog = false">取消</el-button>
            <el-button type="primary" @click="saveRecord">保存</el-button>
          </span>
        </template>
      </el-dialog>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, inject, watch, computed } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { Plus, Delete, Edit, Calendar, Bell, Clock, Document } from '@element-plus/icons-vue';

const supabase = inject('supabase');
const healthRecords = ref([]);
const selectedRecords = ref([]);
const showAddDialog = ref(false);
const isEditMode = ref(false);

// 新增的响应式数据
const selectedDate = ref(new Date());
const calendarView = ref('month');
const viewMode = ref('cards'); // cards, timeline, table
const selectedRecordType = ref(''); // 筛选的记录类型

// 日历导航相关
const currentYear = ref(new Date().getFullYear());
const currentMonth = ref(new Date().getMonth());
const calendarRef = ref(null);

// 悬浮提示相关
const showTooltip = ref(false);
const tooltipDate = ref('');
const tooltipRecords = ref([]);
const tooltipStyle = ref({});
const tooltipTimer = ref(null);

// 日期筛选相关
const selectedDateForFilter = ref('');
const isDateFiltered = ref(false);
const currentRecord = ref({
  id: null,
  pet_id: null,
  date: '',
  record_type: '',
  description: '',
  notes: '', // 对应数据库的 description
  next_due_date: null
});

const recordTypes = [
  { value: 'vaccination', label: '疫苗接种' },
  { value: 'deworming', label: '驱虫' },
  { value: 'checkup', label: '体检' },
  { value: 'illness', label: '疾病就诊' },
  { value: 'medication', label: '用药记录' },
  { value: 'allergy', label: '过敏记录' },
  { value: 'surgery', label: '手术记录' },
  { value: 'other', label: '其他' },
];

const currentPetId = ref(localStorage.getItem('currentPetId'));

const formatDate = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  return date.toLocaleDateString(); // 使用本地化日期格式
};

// 格式化完整日期时间（用于悬浮显示）
const formatFullDateTime = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  return date.toLocaleString(); // 显示完整的日期和时间
};

// 获取记录类型标签样式
const getRecordTypeTag = (type) => {
  const tagMap = {
    'vaccination': 'success',
    'deworming': 'warning', 
    'checkup': 'info',
    'medication': 'info',
    'allergy': 'danger',
    'surgery': 'danger',
    'other': 'info'
  };
  return tagMap[type] || 'info';
};

// 获取记录类型标签文本
const getRecordTypeLabel = (type) => {
  const record = recordTypes.find(rt => rt.value === type);
  return record ? record.label : type;
};

// 新增方法
// 获取指定日期的记录
const getRecordsForDate = (dateStr) => {
  const targetDate = new Date(dateStr);
  targetDate.setHours(0, 0, 0, 0);

  return healthRecords.value.filter(record => {
    const recordDate = new Date(record.date || record.created_at);
    recordDate.setHours(0, 0, 0, 0);
    return recordDate.getTime() === targetDate.getTime();
  });
};

// 获取记录类型对应的CSS类
const getRecordTypeClass = (type) => {
  const classMap = {
    'vaccination': 'vaccination',
    'deworming': 'deworming',
    'checkup': 'checkup',
    'illness': 'illness',
    'medication': 'medication',
    'allergy': 'allergy',
    'surgery': 'surgery',
    'other': 'other'
  };
  return classMap[type] || 'other';
};

// 获取时间线类型
const getTimelineType = (recordType) => {
  const typeMap = {
    'vaccination': 'success',
    'deworming': 'warning',
    'checkup': 'primary',
    'illness': 'danger',
    'medication': 'info',
    'allergy': 'danger',
    'surgery': 'danger',
    'other': 'info'
  };
  return typeMap[recordType] || 'info';
};

// 处理日期选择
const handleDatePick = (date) => {
  selectedDate.value = date;
  // 可以在这里添加根据日期筛选记录的逻辑
};

// 处理记录类型筛选
const handleTypeFilter = (type) => {
  selectedRecordType.value = type;
};

// 处理视图模式切换
const handleViewModeChange = (mode) => {
  viewMode.value = mode;
};

// 选择记录（用于卡片视图）
const selectRecord = (record) => {
  const index = selectedRecords.value.findIndex(r => r.id === record.id);
  if (index > -1) {
    selectedRecords.value.splice(index, 1);
  } else {
    selectedRecords.value.push(record);
  }
};

// 表格行类名
const tableRowClassName = ({ rowIndex }) => {
  return rowIndex % 2 === 0 ? 'even-row' : 'odd-row';
};

// 新增方法 - 日历导航相关
// 格式化当前日期显示
const formatCurrentDate = (date) => {
  return new Date(date).toLocaleDateString('zh-CN', {
    year: 'numeric',
    month: 'long'
  });
};

// 处理年份变化
const handleYearChange = (year) => {
  const newDate = new Date(selectedDate.value);
  newDate.setFullYear(year);
  selectedDate.value = newDate;
  currentYear.value = year;
};

// 处理月份变化
const handleMonthChange = (month) => {
  const newDate = new Date(selectedDate.value);
  newDate.setMonth(month);
  selectedDate.value = newDate;
  currentMonth.value = month;
};

// 回到今天
const goToToday = () => {
  const today = new Date();
  selectedDate.value = today;
  currentYear.value = today.getFullYear();
  currentMonth.value = today.getMonth();

  // 清除日期筛选
  isDateFiltered.value = false;
  selectedDateForFilter.value = '';
};

// 判断是否为选中日期
const isSelectedDate = (dateStr) => {
  if (!isDateFiltered.value || !selectedDateForFilter.value) return false;
  const targetDate = new Date(selectedDateForFilter.value);
  const cellDate = new Date(dateStr);
  targetDate.setHours(0, 0, 0, 0);
  cellDate.setHours(0, 0, 0, 0);
  return targetDate.getTime() === cellDate.getTime();
};

// 处理日期点击
const handleDateClick = (dateStr) => {
  const records = getRecordsForDate(dateStr);
  if (records.length > 0) {
    selectedDateForFilter.value = dateStr;
    isDateFiltered.value = true;

    // 滚动到记录展示区域
    setTimeout(() => {
      const recordsSection = document.querySelector('.records-section');
      if (recordsSection) {
        recordsSection.scrollIntoView({ behavior: 'smooth', block: 'start' });
      }
    }, 100);
  }
};

// 悬浮提示相关方法
// 处理日期悬浮
const handleDateHover = (dateStr, event) => {
  const records = getRecordsForDate(dateStr);
  if (records.length === 0) return;

  // 清除之前的定时器
  if (tooltipTimer.value) {
    clearTimeout(tooltipTimer.value);
  }

  // 延迟显示提示框
  tooltipTimer.value = setTimeout(() => {
    tooltipDate.value = dateStr;
    tooltipRecords.value = records;

    // 计算提示框位置
    const rect = event.target.getBoundingClientRect();
    const scrollTop = window.pageYOffset || document.documentElement.scrollTop;
    const scrollLeft = window.pageXOffset || document.documentElement.scrollLeft;

    tooltipStyle.value = {
      position: 'absolute',
      left: `${rect.left + scrollLeft + rect.width / 2}px`,
      top: `${rect.top + scrollTop - 10}px`,
      transform: 'translateX(-50%) translateY(-100%)',
      zIndex: 9999
    };

    showTooltip.value = true;
  }, 300);
};

// 处理鼠标离开
const handleDateLeave = () => {
  if (tooltipTimer.value) {
    clearTimeout(tooltipTimer.value);
  }

  // 延迟隐藏提示框
  setTimeout(() => {
    showTooltip.value = false;
  }, 200);
};

// 格式化提示框日期
const formatTooltipDate = (dateStr) => {
  return new Date(dateStr).toLocaleDateString('zh-CN', {
    month: 'long',
    day: 'numeric',
    weekday: 'long'
  });
};

// 截断描述文本
const truncateDescription = (description) => {
  if (!description) return '无描述';
  return description.length > 20 ? description.substring(0, 20) + '...' : description;
};

// 计算属性：是否全选
const isAllSelected = computed(() => {
  return healthRecords.value.length > 0 && selectedRecords.value.length === healthRecords.value.length;
});

// 新增计算属性
// 筛选后的记录
const filteredRecords = computed(() => {
  let records = healthRecords.value;

  // 按记录类型筛选
  if (selectedRecordType.value) {
    records = records.filter(record => record.record_type === selectedRecordType.value);
  }

  // 按日期筛选
  if (isDateFiltered.value && selectedDateForFilter.value) {
    const targetDate = new Date(selectedDateForFilter.value);
    targetDate.setHours(0, 0, 0, 0);

    records = records.filter(record => {
      const recordDate = new Date(record.date || record.created_at);
      recordDate.setHours(0, 0, 0, 0);
      return recordDate.getTime() === targetDate.getTime();
    });
  }

  return records;
});

// 排序后的记录（用于时间线视图）
const sortedRecords = computed(() => {
  return [...filteredRecords.value].sort((a, b) => {
    return new Date(b.date || b.created_at).getTime() - new Date(a.date || a.created_at).getTime();
  });
});

// 本月记录数
const monthlyRecords = computed(() => {
  const currentMonthNum = new Date().getMonth();
  const currentYearNum = new Date().getFullYear();
  return healthRecords.value.filter(record => {
    const recordDate = new Date(record.date || record.created_at);
    return recordDate.getMonth() === currentMonthNum && recordDate.getFullYear() === currentYearNum;
  }).length;
});

// 当前月份显示
const currentMonthDisplay = computed(() => {
  return new Date().toLocaleDateString('zh-CN', { year: 'numeric', month: 'long' });
});

// 待处理提醒数
const pendingReminders = computed(() => {
  const today = new Date();
  today.setHours(0, 0, 0, 0);
  return healthRecords.value.filter(record => {
    if (!record.next_due_date) return false;
    const dueDate = new Date(record.next_due_date);
    dueDate.setHours(0, 0, 0, 0);
    return dueDate <= today;
  }).length;
});

// 最近活动
const recentActivity = computed(() => {
  if (healthRecords.value.length === 0) return '无记录';
  const latestRecord = healthRecords.value.reduce((latest, current) => {
    const latestDate = new Date(latest.created_at || latest.date);
    const currentDate = new Date(current.created_at || current.date);
    return currentDate > latestDate ? current : latest;
  });
  return getRecordTypeLabel(latestRecord.record_type);
});

// 最新记录日期
const latestRecordDate = computed(() => {
  if (healthRecords.value.length === 0) return '无记录';
  const latestRecord = healthRecords.value.reduce((latest, current) => {
    const latestDate = new Date(latest.created_at || latest.date);
    const currentDate = new Date(current.created_at || current.date);
    return currentDate > latestDate ? current : latest;
  });
  return formatDate(latestRecord.date || latestRecord.created_at);
});

// 年份选项
const yearOptions = computed(() => {
  const currentYear = new Date().getFullYear();
  const years = [];
  for (let i = currentYear - 10; i <= currentYear + 5; i++) {
    years.push(i);
  }
  return years;
});

// 月份选项
const monthOptions = computed(() => {
  return [
    '1月', '2月', '3月', '4月', '5月', '6月',
    '7月', '8月', '9月', '10月', '11月', '12月'
  ];
});

// 处理选择变化
const handleSelectionChange = (selection) => {
  selectedRecords.value = selection;
};

// 切换全选状态
const toggleSelectAll = () => {
  if (isAllSelected.value) {
    selectedRecords.value = [];
  } else {
    selectedRecords.value = [...healthRecords.value];
  }
};

// 批量删除记录
const batchDeleteRecords = async () => {
  if (selectedRecords.value.length === 0) {
    ElMessage.warning('请先选择要删除的记录');
    return;
  }

  try {
    await ElMessageBox.confirm(
      `确定要删除选中的 ${selectedRecords.value.length} 条健康记录吗？此操作不可恢复。`,
      '批量删除确认',
      {
        confirmButtonText: '确定删除',
        cancelButtonText: '取消',
        type: 'warning',
      }
    );

    const idsToDelete = selectedRecords.value.map(record => record.id);
    
    const { error } = await supabase
      .from('health_records')
      .delete()
      .in('id', idsToDelete);

    if (error) throw error;

    ElMessage.success(`成功删除 ${selectedRecords.value.length} 条记录`);
    selectedRecords.value = [];
    fetchHealthRecords();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('批量删除记录失败:', error.message);
      ElMessage.error('批量删除记录失败: ' + error.message);
    }
  }
};

const fetchHealthRecords = async () => {
  if (!currentPetId.value) {
    healthRecords.value = [];
    return;
  }
  try {
    const { data, error } = await supabase
      .from('health_records')
      .select('*')
      .eq('pet_id', currentPetId.value)
      .order('date', { ascending: false });
    if (error) throw error;
    healthRecords.value = data.map(record => ({...record, date: formatDate(record.date), next_due_date: record.next_due_date ? formatDate(record.next_due_date) : null }));
  } catch (error) {
    console.error('获取健康记录失败:', error.message);
    ElMessage.error('获取健康记录失败: ' + error.message);
    healthRecords.value = [];
  }
};

const openAddDialog = () => {
  resetCurrentRecord();
  isEditMode.value = false;
  showAddDialog.value = true;
};

const saveRecord = async () => {
  if (!currentPetId.value) {
    ElMessage.error('请先选择一个宠物');
    return;
  }
  if (!currentRecord.value.date || !currentRecord.value.record_type) {
    ElMessage.error('日期和记录类型不能为空');
    return;
  }

  const recordToSave = {
    ...currentRecord.value,
    pet_id: currentPetId.value,
    // 确保日期是 YYYY-MM-DD 格式，如果已经是此格式则不需要转换
    date: currentRecord.value.date instanceof Date ? currentRecord.value.date.toISOString().split('T')[0] : currentRecord.value.date,
    next_due_date: currentRecord.value.next_due_date instanceof Date ? currentRecord.value.next_due_date.toISOString().split('T')[0] : (currentRecord.value.next_due_date || null),
    description: currentRecord.value.notes // 将表单的 notes 映射到数据库的 description
  };
  // 移除前端专用的字段或确保它们不会被发送到数据库（如果数据库没有这些列）
  delete recordToSave.notes; 

  try {
    if (isEditMode.value) {
      const { error } = await supabase
        .from('health_records')
        .update(recordToSave)
        .eq('id', currentRecord.value.id);
      if (error) throw error;
      ElMessage.success('健康记录更新成功！');
    } else {
      // 新增记录时删除id字段，让数据库自动生成
      delete recordToSave.id;
      const { error } = await supabase
        .from('health_records')
        .insert([recordToSave]);
      if (error) throw error;
      ElMessage.success('健康记录添加成功！');
    }
    showAddDialog.value = false;
    fetchHealthRecords();
  } catch (error) {
    console.error('保存健康记录失败:', error.message);
    ElMessage.error('保存健康记录失败: ' + error.message);
  }
};

const editRecord = (record) => {
  isEditMode.value = true;
  // 从 healthRecords 查找原始记录，因为 record 可能是格式化后的
  const originalRecord = healthRecords.value.find(r => r.id === record.id);
  if (originalRecord) {
      currentRecord.value = { 
          ...originalRecord, 
          date: originalRecord.date ? new Date(originalRecord.date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3')) : '', // 将 "YYYY年M月D日" 转回 Date 对象或 YYYY-MM-DD
          next_due_date: originalRecord.next_due_date ? new Date(originalRecord.next_due_date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3')) : null,
          notes: originalRecord.description // 将数据库的 description 映射回表单的 notes
      };
  } else {
      // Fallback if not found, though ideally it should always be found
      currentRecord.value = { 
          ...record, 
          date: record.date ? new Date(record.date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3')) : '',
          next_due_date: record.next_due_date ? new Date(record.next_due_date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3')) : null,
          notes: record.description
      };
  }
  showAddDialog.value = true;
};

const deleteRecord = async (id) => {
  try {
    await ElMessageBox.confirm('确定要删除这条健康记录吗？', '提示', {
      confirmButtonText: '确定',
      cancelButtonText: '取消',
      type: 'warning',
    });
    const { error } = await supabase
      .from('health_records')
      .delete()
      .eq('id', id);
    if (error) throw error;
    ElMessage.success('健康记录删除成功！');
    fetchHealthRecords();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除健康记录失败:', error.message);
      ElMessage.error('删除健康记录失败: ' + error.message);
    }
  }
};

const resetCurrentRecord = () => {
  currentRecord.value = {
    id: null,
    pet_id: currentPetId.value,
    date: '',
    record_type: '',
    description: '', // 数据库字段
    notes: '',       // 表单字段
    next_due_date: null
  };
};

const handleCurrentPetChanged = (event) => {
  currentPetId.value = event.detail.petId;
  fetchHealthRecords();
};

// 监听selectedDate变化，同步年月选择器
watch(selectedDate, (newDate) => {
  currentYear.value = newDate.getFullYear();
  currentMonth.value = newDate.getMonth();
}, { immediate: true });

onMounted(() => {
  fetchHealthRecords();
  window.addEventListener('currentPetChanged', handleCurrentPetChanged, { passive: true });
});

import { onBeforeUnmount } from 'vue';
onBeforeUnmount(() => {
  window.removeEventListener('currentPetChanged', handleCurrentPetChanged);
});

</script>

<style scoped>
.health-records-view {
  padding: 20px;
  background: #f8f9fa;
  min-height: 100vh;
}

.no-pet-selected {
  display: flex;
  justify-content: center;
  align-items: center;
  height: 60vh;
}

/* 页面头部 */
.page-header {
  margin-bottom: 24px;
}

.header-content {
  display: flex;
  justify-content: space-between;
  align-items: center;
  background: white;
  padding: 20px 24px;
  border-radius: 12px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
}

.page-title {
  margin: 0;
  font-size: 24px;
  font-weight: 600;
  color: #303133;
  background: linear-gradient(135deg, #409EFF, #67C23A);
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  background-clip: text;
}

.header-actions {
  display: flex;
  gap: 16px;
  align-items: center;
}

/* 自定义按钮样式 */
.add-record-btn {
  position: relative;
  background: linear-gradient(135deg, #409EFF 0%, #36D1DC 50%, #5B86E5 100%);
  border: none;
  border-radius: 12px;
  padding: 12px 24px;
  font-weight: 600;
  font-size: 14px;
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  overflow: hidden;
}

.add-record-btn::before {
  content: '';
  position: absolute;
  top: 0;
  left: -100%;
  width: 100%;
  height: 100%;
  background: linear-gradient(90deg, transparent, rgba(255, 255, 255, 0.2), transparent);
  transition: left 0.5s;
}

.add-record-btn:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 20px rgba(64, 158, 255, 0.4);
}

.add-record-btn:hover::before {
  left: 100%;
}

.add-record-btn:active {
  transform: translateY(0);
  box-shadow: 0 2px 8px rgba(64, 158, 255, 0.3);
}

.delete-batch-btn {
  background: linear-gradient(135deg, #F56C6C 0%, #FF6B9D 50%, #C44569 100%);
  border: none;
  border-radius: 12px;
  padding: 12px 24px;
  font-weight: 600;
  font-size: 14px;
  box-shadow: 0 4px 12px rgba(245, 108, 108, 0.3);
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
}

.delete-batch-btn:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 20px rgba(245, 108, 108, 0.4);
}

.delete-batch-btn:active {
  transform: translateY(0);
  box-shadow: 0 2px 8px rgba(245, 108, 108, 0.3);
}

.add-icon, .delete-icon {
  margin-right: 8px;
  transition: transform 0.3s ease;
}

.add-record-btn:hover .add-icon {
  transform: rotate(90deg) scale(1.1);
}

.delete-batch-btn:hover .delete-icon {
  transform: scale(1.1);
}

.btn-text {
  position: relative;
  z-index: 1;
}

/* 日历面板 */
.calendar-section {
  margin-bottom: 24px;
}

.calendar-card {
  border-radius: 12px;
  overflow: hidden;
}

.calendar-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  flex-wrap: wrap;
  gap: 16px;
}

.calendar-title-section {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.calendar-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
}

.current-date-info {
  font-size: 14px;
  color: #909399;
  font-weight: 500;
}

.calendar-controls {
  display: flex;
  align-items: center;
  gap: 16px;
  flex-wrap: wrap;
}

.date-navigation {
  display: flex;
  align-items: center;
  gap: 8px;
}

.year-selector, .month-selector {
  width: 80px;
}

.today-btn {
  background: linear-gradient(135deg, #67C23A, #85CE61);
  border: none;
  border-radius: 8px;
  font-weight: 500;
  transition: all 0.3s ease;
}

.today-btn:hover {
  transform: translateY(-1px);
  box-shadow: 0 4px 12px rgba(103, 194, 58, 0.3);
}

.view-toggle .el-button {
  border-radius: 8px;
  font-weight: 500;
}

.health-calendar {
  margin-top: 16px;
}

.calendar-cell {
  position: relative;
  height: 100%;
  padding: 4px;
  cursor: pointer;
  border-radius: 6px;
  transition: all 0.3s ease;
  min-height: 60px;
  display: flex;
  flex-direction: column;
  justify-content: flex-start;
}

.calendar-cell:hover {
  background-color: rgba(64, 158, 255, 0.1);
}

.calendar-cell.has-records {
  background-color: rgba(64, 158, 255, 0.05);
}

.calendar-cell.has-records:hover {
  background-color: rgba(64, 158, 255, 0.15);
  transform: scale(1.02);
}

.calendar-cell.selected-date {
  background: linear-gradient(135deg, rgba(64, 158, 255, 0.2), rgba(103, 194, 58, 0.2));
  border: 2px solid #409EFF;
  box-shadow: 0 2px 8px rgba(64, 158, 255, 0.3);
}

.date-number {
  font-weight: 500;
  color: #303133;
  margin-bottom: 4px;
}

.record-indicators {
  display: flex;
  flex-wrap: wrap;
  gap: 2px;
  margin-top: 4px;
}

.record-dot {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  flex-shrink: 0;
}

.record-dot.vaccination { background-color: #67C23A; }
.record-dot.deworming { background-color: #E6A23C; }
.record-dot.checkup { background-color: #409EFF; }
.record-dot.illness { background-color: #F56C6C; }
.record-dot.medication { background-color: #909399; }
.record-dot.allergy { background-color: #F56C6C; }
.record-dot.surgery { background-color: #F56C6C; }
.record-dot.other { background-color: #C0C4CC; }

.more-indicator {
  font-size: 10px;
  color: #909399;
  font-weight: 500;
}

/* 悬浮提示框样式 */
.records-tooltip {
  background: white;
  border-radius: 12px;
  box-shadow: 0 8px 32px rgba(0, 0, 0, 0.12);
  border: 1px solid #e5e7eb;
  padding: 0;
  min-width: 280px;
  max-width: 400px;
  z-index: 9999;
  animation: tooltipFadeIn 0.3s ease-out;
}

@keyframes tooltipFadeIn {
  from {
    opacity: 0;
    transform: translateX(-50%) translateY(-100%) scale(0.9);
  }
  to {
    opacity: 1;
    transform: translateX(-50%) translateY(-100%) scale(1);
  }
}

.tooltip-header {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 12px 16px;
  background: linear-gradient(135deg, #f8f9ff 0%, #f0f2ff 100%);
  border-radius: 12px 12px 0 0;
  border-bottom: 1px solid #e5e7eb;
  font-weight: 600;
  color: #303133;
  font-size: 14px;
}

.tooltip-header .el-icon {
  color: #409EFF;
  font-size: 16px;
}

.tooltip-content {
  padding: 12px 16px;
  max-height: 300px;
  overflow-y: auto;
}

.tooltip-record {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 6px 0;
  border-bottom: 1px solid #f5f7fa;
}

.tooltip-record:last-child {
  border-bottom: none;
}

.record-type-tag {
  flex-shrink: 0;
  font-size: 11px;
  font-weight: 600;
  border-radius: 6px;
}

.record-desc {
  flex: 1;
  font-size: 13px;
  color: #606266;
  line-height: 1.4;
}

.more-records-hint {
  text-align: center;
  color: #909399;
  font-size: 12px;
  font-style: italic;
  margin-top: 8px;
  padding-top: 8px;
  border-top: 1px solid #f5f7fa;
}

/* 提示框箭头 */
.records-tooltip::after {
  content: '';
  position: absolute;
  bottom: -8px;
  left: 50%;
  transform: translateX(-50%);
  width: 0;
  height: 0;
  border-left: 8px solid transparent;
  border-right: 8px solid transparent;
  border-top: 8px solid white;
  filter: drop-shadow(0 2px 4px rgba(0, 0, 0, 0.1));
}

/* 统计卡片面板 */
.stats-section {
  margin-bottom: 24px;
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
  gap: 20px;
}

.stat-card {
  border-radius: 12px;
  overflow: hidden;
  transition: all 0.3s ease;
  position: relative;
}

.stat-card::before {
  content: '';
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  height: 4px;
  background: linear-gradient(90deg, #409EFF, #67C23A, #E6A23C);
  opacity: 0;
  transition: opacity 0.3s ease;
}

.stat-card:hover {
  transform: translateY(-4px);
  box-shadow: 0 8px 25px rgba(64, 158, 255, 0.15);
}

.stat-card:hover::before {
  opacity: 1;
}

.stat-content {
  display: flex;
  align-items: center;
  padding: 24px;
  gap: 16px;
}

.stat-icon {
  width: 48px;
  height: 48px;
  border-radius: 12px;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 24px;
  color: white;
}

.total-records .stat-icon {
  background: linear-gradient(135deg, #409EFF, #67C23A);
}

.month-records .stat-icon {
  background: linear-gradient(135deg, #E6A23C, #F56C6C);
}

.pending-reminders .stat-icon {
  background: linear-gradient(135deg, #F56C6C, #FF6B9D);
}

.recent-activity .stat-icon {
  background: linear-gradient(135deg, #909399, #606266);
}

.stat-info {
  flex: 1;
}

.stat-label {
  display: block;
  font-size: 14px;
  color: #909399;
  margin-bottom: 4px;
  font-weight: 500;
}

.stat-value {
  display: block;
  font-size: 20px;
  font-weight: 700;
  color: #303133;
  margin-bottom: 2px;
}

.stat-date {
  font-size: 12px;
  color: #C0C4CC;
}

/* 筛选区域 */
.filter-section {
  margin-bottom: 24px;
}

.filter-section .el-card {
  border-radius: 12px;
  overflow: hidden;
}

.filter-content {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px 0;
  gap: 24px;
}

.filter-left {
  display: flex;
  align-items: center;
  gap: 24px;
}

.filter-right {
  display: flex;
  align-items: center;
  gap: 24px;
}

.filter-group, .view-controls {
  display: flex;
  align-items: center;
  gap: 12px;
}

.filter-label, .view-label {
  font-size: 14px;
  font-weight: 500;
  color: #606266;
  white-space: nowrap;
}

.filter-group .el-radio-group,
.view-controls .el-radio-group {
  display: flex;
  gap: 4px;
}

.filter-group .el-radio-button,
.view-controls .el-radio-button {
  margin: 0;
}

.filter-group .el-radio-button__inner,
.view-controls .el-radio-button__inner {
  border-radius: 8px;
  font-size: 13px;
  padding: 8px 16px;
  font-weight: 500;
  transition: all 0.3s ease;
  border: 1px solid #e5e7eb;
}

.filter-group .el-radio-button__inner:hover,
.view-controls .el-radio-button__inner:hover {
  border-color: #409EFF;
  box-shadow: 0 2px 8px rgba(64, 158, 255, 0.15);
}

.filter-group .el-radio-button.is-active .el-radio-button__inner,
.view-controls .el-radio-button.is-active .el-radio-button__inner {
  background: linear-gradient(135deg, #409EFF, #67C23A);
  border-color: #409EFF;
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
}

/* 记录展示区域 */
.records-section {
  margin-bottom: 24px;
}

/* 卡片视图 */
.cards-view {
  margin-bottom: 24px;
}

.records-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(350px, 1fr));
  gap: 20px;
}

.record-card {
  border-radius: 12px;
  overflow: hidden;
  transition: all 0.3s ease;
  cursor: pointer;
  position: relative;
}

.record-card::before {
  content: '';
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  height: 4px;
  background: linear-gradient(90deg, #409EFF, #67C23A, #E6A23C);
  opacity: 0;
  transition: opacity 0.3s ease;
}

.record-card:hover {
  transform: translateY(-4px);
  box-shadow: 0 8px 25px rgba(64, 158, 255, 0.15);
}

.record-card:hover::before {
  opacity: 1;
}

.record-card.selected {
  border: 2px solid #409EFF;
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
}

.record-card.selected::before {
  opacity: 1;
}

.record-content {
  padding: 20px;
}

.record-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 16px;
}

.record-type-badge .el-tag {
  font-size: 13px;
  font-weight: 600;
  padding: 6px 12px;
  border-radius: 8px;
}

.record-date {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 14px;
  color: #909399;
  font-weight: 500;
}

.record-date .el-icon {
  font-size: 16px;
}

.record-body {
  margin-bottom: 16px;
}

.record-description {
  font-size: 14px;
  color: #606266;
  line-height: 1.6;
  margin-bottom: 12px;
  min-height: 44px;
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}

.record-reminder {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 13px;
  color: #E6A23C;
  font-weight: 500;
  background: rgba(230, 162, 60, 0.1);
  padding: 6px 10px;
  border-radius: 6px;
}

.record-reminder .el-icon {
  font-size: 14px;
}

.record-actions {
  display: flex;
  justify-content: flex-end;
  gap: 8px;
}

/* 时间线视图 */
.timeline-view {
  margin-bottom: 24px;
}

.timeline-view .el-card {
  border-radius: 12px;
  overflow: hidden;
}

.timeline-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
}

.timeline-card {
  border: none;
  box-shadow: none;
  background: #f8f9fa;
  border-radius: 8px;
}

.timeline-content {
  padding: 16px;
}

.timeline-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 12px;
}

.timeline-actions {
  display: flex;
  gap: 8px;
}

.timeline-body p {
  margin: 0 0 12px 0;
  color: #606266;
  line-height: 1.6;
}

.timeline-reminder {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 13px;
  color: #E6A23C;
  font-weight: 500;
}

.timeline-reminder .el-icon {
  font-size: 14px;
}

/* 表格视图 */
.table-view {
  margin-bottom: 24px;
}

.table-view .el-card {
  border-radius: 12px;
  overflow: hidden;
}

.table-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.table-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
}

/* 表格样式 */
:deep(.el-table) {
  border-radius: 8px;
  overflow: hidden;
}

:deep(.el-table .even-row) {
  background-color: #fafafa;
}

:deep(.el-table .odd-row) {
  background-color: #ffffff;
}

:deep(.el-table th) {
  background-color: #f5f7fa;
  color: #606266;
  font-weight: 600;
}

.date-cell {
  display: flex;
  align-items: center;
  gap: 8px;
}

.date-icon {
  color: #909399;
  font-size: 16px;
}

.description-text {
  color: #606266;
  max-width: 200px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.reminder-text {
  display: flex;
  align-items: center;
  gap: 6px;
  color: #E6A23C;
  font-weight: 500;
}

.reminder-text .el-icon {
  font-size: 14px;
}

.action-buttons {
  display: flex;
  gap: 8px;
}

/* 对话框样式 */
:deep(.el-dialog) {
  border-radius: 12px;
  overflow: hidden;
}

:deep(.el-dialog__header) {
  background: linear-gradient(135deg, #f8f9ff 0%, #f0f2ff 100%);
  padding: 20px 24px;
}

:deep(.el-dialog__title) {
  font-weight: 600;
  color: #303133;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .health-records-view {
    padding: 16px;
  }

  .header-content {
    flex-direction: column;
    gap: 16px;
    align-items: stretch;
  }

  .header-actions {
    justify-content: center;
    flex-wrap: wrap;
  }

  .add-record-btn, .delete-batch-btn {
    padding: 10px 20px;
    font-size: 13px;
  }

  .btn-text {
    display: none;
  }

  .add-icon, .delete-icon {
    margin-right: 0;
  }

  .stats-grid {
    grid-template-columns: 1fr;
    gap: 16px;
  }

  .stat-content {
    padding: 20px;
  }

  .stat-value {
    font-size: 18px;
  }

  .filter-content {
    flex-direction: column;
    gap: 16px;
    align-items: stretch;
  }

  .filter-left, .filter-right {
    flex-direction: column;
    gap: 12px;
    align-items: stretch;
  }

  .filter-group, .view-controls {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }

  .filter-group .el-radio-group,
  .view-controls .el-radio-group {
    width: 100%;
    justify-content: space-between;
  }

  .records-grid {
    grid-template-columns: 1fr;
    gap: 16px;
  }

  .record-content {
    padding: 16px;
  }

  .calendar-header {
    flex-direction: column;
    gap: 12px;
    align-items: flex-start;
  }

  .calendar-title-section {
    width: 100%;
  }

  .calendar-controls {
    width: 100%;
    justify-content: space-between;
  }

  .date-navigation {
    flex-wrap: wrap;
    gap: 6px;
  }

  .year-selector, .month-selector {
    width: 70px;
  }

  .today-btn {
    padding: 6px 12px;
    font-size: 12px;
  }

  .today-btn .btn-text {
    display: none;
  }

  .records-tooltip {
    min-width: 250px;
    max-width: 300px;
  }

  .calendar-cell {
    min-height: 50px;
  }
}

@media (max-width: 480px) {
  .health-records-view {
    padding: 12px;
  }

  .page-title {
    font-size: 20px;
  }

  .stat-content {
    padding: 16px;
    gap: 12px;
  }

  .stat-icon {
    width: 40px;
    height: 40px;
    font-size: 20px;
  }

  .stat-value {
    font-size: 16px;
  }

  .add-record-btn, .delete-batch-btn {
    padding: 8px 16px;
    font-size: 12px;
    border-radius: 10px;
  }

  .header-actions {
    gap: 12px;
  }

  .record-header {
    flex-direction: column;
    gap: 8px;
    align-items: flex-start;
  }

  .filter-group .el-radio-button__inner,
  .view-controls .el-radio-button__inner {
    padding: 6px 12px;
    font-size: 12px;
  }

  .calendar-header {
    flex-direction: column;
    align-items: stretch;
    gap: 8px;
  }

  .calendar-controls {
    flex-direction: column;
    gap: 8px;
  }

  .date-navigation {
    justify-content: center;
  }

  .view-toggle {
    align-self: center;
  }

  .year-selector, .month-selector {
    width: 60px;
  }

  .today-btn {
    padding: 4px 8px;
    font-size: 11px;
  }

  .records-tooltip {
    min-width: 200px;
    max-width: 250px;
    font-size: 12px;
  }

  .tooltip-header {
    padding: 8px 12px;
    font-size: 12px;
  }

  .tooltip-content {
    padding: 8px 12px;
  }

  .tooltip-record {
    padding: 4px 0;
  }

  .record-type-tag {
    font-size: 10px;
  }

  .record-desc {
    font-size: 11px;
  }

  .calendar-cell {
    min-height: 40px;
    padding: 2px;
  }

  .date-number {
    font-size: 12px;
  }

  .record-dot {
    width: 4px;
    height: 4px;
  }

  .more-indicator {
    font-size: 8px;
  }
}
</style>