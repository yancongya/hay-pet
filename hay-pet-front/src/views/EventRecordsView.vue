<template>
  <div class="event-records-view">
    <div v-if="!currentPetId" class="no-pet-selected">
      <el-empty description="请先在左侧选择一个宠物以查看事件记录" />
    </div>
    <div v-else>
      <!-- 页面标题和操作按钮 -->
      <div class="page-header">
        <div class="header-content">
          <h2 class="page-title">事件记录</h2>
          <div class="header-actions">
            <el-button
              class="add-record-btn"
              type="primary"
              size="large"
              @click="openAddDialog"
            >
              <el-icon class="add-icon"><Plus /></el-icon>
              <span class="btn-text">添加事件记录</span>
            </el-button>
          </div>
        </div>
      </div>

      <!-- 日历面板 - 使用优化后的 CalendarViewPreset -->
      <div class="calendar-section">
        <CalendarViewPreset
          title="事件记录日历"
          :records="eventRecords"
          :record-types="recordTypes"
          :color-mapping="colorMapping"
          :label-mapping="labelMapping"
          :show-stats="false"
          record-id-field="id"
          record-type-field="record_type"
          record-date-field="originalDate"
          record-desc-field="description"
          @date-click="handleCalendarDateClick"
          @date-dblclick="handleCalendarDateDoubleClick"
          @view-change="handleCalendarViewChange"
          @date-change="handleCalendarDateChange"
          @record-click="handleRecordClick"
          @record-edit="handleRecordEdit"
        />
      </div>

      <!-- 日历导航组件 -->
      <div class="calendar-navigation-section">
        <el-card shadow="hover">
          <div class="navigation-content">
            <!-- 年月选择器 -->
            <div class="date-selectors">
              <el-date-picker
                v-model="selectedDate"
                type="month"
                placeholder="选择年月"
                format="YYYY年MM月"
                value-format="YYYY-MM"
                size="large"
                @change="handleDateChange"
                class="month-picker"
              />
            </div>

            <!-- 快速导航按钮 -->
            <div class="quick-nav">
              <el-button-group>
                <el-button @click="goToPreviousMonth" :icon="ArrowLeft">上月</el-button>
                <el-button @click="goToCurrentMonth">今天</el-button>
                <el-button @click="goToNextMonth" :icon="ArrowRight">下月</el-button>
              </el-button-group>
            </div>

            <!-- 视图切换 -->
            <div class="view-controls">
              <el-radio-group v-model="calendarView" size="large">
                <el-radio-button
                  v-for="option in calendarViewOptions"
                  :key="option.value"
                  :label="option.value"
                >
                  {{ option.label }}
                </el-radio-button>
              </el-radio-group>
            </div>
          </div>
        </el-card>
      </div>

      <!-- 筛选和视图切换面板 -->
      <div class="filter-section">
        <el-card shadow="hover">
          <div class="filter-content">
            <!-- 记录类型筛选 -->
            <div class="type-filter">
              <div class="filter-label">
                <el-icon><Filter /></el-icon>
                记录类型筛选
              </div>
              <div class="filter-tags">
                <StandardTag
                  v-for="type in recordTypes"
                  :key="type.value"
                  :label="type.label"
                  :color="type.color"
                  :selected="selectedRecordTypes.includes(type.value)"
                  @click="toggleRecordType(type.value)"
                  class="filter-tag"
                />
                <el-button
                  v-if="selectedRecordTypes.length > 0"
                  type="info"
                  text
                  @click="clearTypeFilter"
                  class="clear-filter-btn"
                >
                  <el-icon><Close /></el-icon>
                  清除筛选
                </el-button>
              </div>
            </div>

            <!-- 视图模式切换 -->
            <div class="view-mode-section">
              <EnhancedViewToggle
                v-model="viewMode"
                :options="viewModeOptions"
                @change="handleViewModeChange"
              />
            </div>

            <!-- 记录类型管理 -->
            <div class="type-management">
              <el-button
                type="primary"
                text
                @click="showTypeManagement = true"
                class="manage-types-btn"
              >
                <el-icon><Setting /></el-icon>
                管理记录类型
              </el-button>
            </div>
          </div>
        </el-card>
      </div>

      <!-- 统计信息面板 -->
      <div class="stats-section">
        <el-card shadow="hover">
          <template #header>
            <div class="stats-header">
              <span class="stats-title">
                <el-icon><TrendCharts /></el-icon>
                统计信息
              </span>
            </div>
          </template>
          <div class="stats-content">
            <div class="stats-grid">
              <div class="stat-item">
                <div class="stat-icon total">
                  <el-icon><Document /></el-icon>
                </div>
                <div class="stat-info">
                  <div class="stat-value">{{ eventRecords.length }}</div>
                  <div class="stat-label">总记录数</div>
                </div>
              </div>
              <div class="stat-item">
                <div class="stat-icon month">
                  <el-icon><Calendar /></el-icon>
                </div>
                <div class="stat-info">
                  <div class="stat-value">{{ currentMonthRecords.length }}</div>
                  <div class="stat-label">本月记录</div>
                </div>
              </div>
              <div class="stat-item">
                <div class="stat-icon pending">
                  <el-icon><Bell /></el-icon>
                </div>
                <div class="stat-info">
                  <div class="stat-value">{{ pendingReminders.length }}</div>
                  <div class="stat-label">待处理提醒</div>
                </div>
              </div>
              <div class="stat-item">
                <div class="stat-icon recent">
                  <el-icon><Clock /></el-icon>
                </div>
                <div class="stat-info">
                  <div class="stat-value">{{ recentRecords.length }}</div>
                  <div class="stat-label">最近7天</div>
                </div>
              </div>
            </div>
          </div>
        </el-card>
      </div>

      <!-- 记录展示面板 -->
      <div class="records-section">
        <el-card shadow="hover">
          <template #header>
            <div class="records-header">
              <span class="records-title">
                <el-icon><Document /></el-icon>
                事件记录列表
                <span class="record-count">({{ filteredRecords.length }})</span>
              </span>
              <div class="header-actions">
                <el-button
                  v-if="selectedRecords.length > 0"
                  type="danger"
                  @click="batchDeleteRecords"
                  class="batch-delete-btn"
                >
                  <el-icon><Delete /></el-icon>
                  批量删除 ({{ selectedRecords.length }})
                </el-button>
              </div>
            </div>
          </template>

          <!-- 日期筛选提示 -->
          <div v-if="isDateFiltered" class="date-filter-notice">
            <el-alert
              :title="`正在显示 ${selectedDateForFilter} 的记录`"
              type="info"
              show-icon
              :closable="false"
            >
              <template #default>
                <div class="filter-actions">
                  <span>找到 {{ filteredRecords.length }} 条记录</span>
                  <el-button type="primary" text @click="clearDateFilter">
                    <el-icon><Close /></el-icon>
                    清除日期筛选
                  </el-button>
                </div>
              </template>
            </el-alert>
          </div>


        <!-- 视图切换动画容器 -->
        <transition name="view-fade" mode="out-in">
          <!-- 卡片视图 -->
          <div v-if="viewMode === 'cards'" key="cards" class="cards-view">
            <div v-if="filteredRecords.length > 0" class="records-grid">
              <el-card
                v-for="record in filteredRecords"
                :key="record.id"
                class="record-card"
                :class="{
                  'selected': selectedRecords.includes(record),
                  'is-completed': record.is_completed
                }"
                :style="{ borderColor: record.is_completed ? '#d1d5db' : getRecordTypeColor(record.record_type) }"
                :data-record-id="record.id"
                @dblclick="editRecord(record)"
              >
                <div class="record-content">
                  <div class="record-header">
                    <div class="record-type-badge">
                      <el-tag :type="getRecordTypeTag(record.record_type)" size="large">
                        {{ getRecordTypeLabel(record.record_type) }}
                      </el-tag>
                    </div>
                    <div class="record-actions">
                      <el-checkbox
                        v-model="selectedRecords"
                        :label="record"
                        class="record-checkbox"
                        @click.stop
                      />
                      <el-dropdown trigger="click" @click.stop>
                        <el-button type="text" class="action-btn">
                          <el-icon><MoreFilled /></el-icon>
                        </el-button>
                        <template #dropdown>
                          <el-dropdown-menu>
                            <el-dropdown-item @click="editRecord(record)">
                              <el-icon><Edit /></el-icon>
                              编辑
                            </el-dropdown-item>
                            <el-dropdown-item @click="deleteRecord(record)" divided>
                              <el-icon><Delete /></el-icon>
                              删除
                            </el-dropdown-item>
                          </el-dropdown-menu>
                        </template>
                      </el-dropdown>
                    </div>
                  </div>
                  <div class="record-body">
                    <div class="record-description">{{ record.description }}</div>
                    <div class="record-meta">
                      <div class="record-date">
                        <el-icon><Calendar /></el-icon>
                        {{ record.date }}
                      </div>
                      <div v-if="record.next_due_date" class="next-due">
                        <el-icon><Bell /></el-icon>
                        下次: {{ record.next_due_date }}
                      </div>
                    </div>
                  </div>
                </div>
              </el-card>
            </div>
            <el-empty v-else description="暂无事件记录，快去添加吧！">
              <el-button type="primary" @click="openAddDialog">
                <el-icon><Plus /></el-icon>
                添加第一条记录
              </el-button>
            </el-empty>
          </div>

          <!-- 时间线视图 -->
          <div v-else-if="viewMode === 'timeline'" key="timeline" class="timeline-view">
            <div class="simple-timeline">
              <div v-if="filteredRecords.length > 0" class="timeline-container">
                <div
                  v-for="(group, date) in groupedRecords"
                  :key="date"
                  class="timeline-group"
                >
                  <!-- 日期分组头部 -->
                  <div class="group-header">
                    <div class="date-label">
                      <span class="date-text">{{ formatGroupDate(date) }}</span>
                      <span class="date-sub">{{ formatGroupDay(date) }}</span>
                    </div>
                  </div>

                  <!-- 该日期的记录列表 -->
                  <div class="group-items">
                    <div
                      v-for="(record, index) in group"
                      :key="record.id"
                      class="timeline-item"
                      :class="[
                        {
                          'has-reminder': record.next_due_date,
                          'is-completed': record.is_completed
                        }
                      ]"
                      :style="{ borderColor: record.is_completed ? '#d1d5db' : getRecordTypeColor(record.record_type) }"
                      @dblclick="editRecord(record)"
                    >
                      <!-- 左侧完成状态按钮 -->
                      <div class="item-completion-left">
                        <div
                          class="completion-button"
                          :class="{ 'is-completed': record.is_completed }"
                          @click.stop="toggleRecordCompletion(record)"
                          :title="record.is_completed ? '标记为未完成' : '标记为已完成'"
                        >
                          <el-icon v-if="record.is_completed" class="check-icon">
                            <Check />
                          </el-icon>
                        </div>
                      </div>

                      <!-- 主要内容区域 -->
                      <div class="item-content">
                        <div class="content-header">
                          <div class="item-category">
                            <span
                              class="category-dot"
                              :style="{ backgroundColor: getRecordTypeColor(record.record_type) }"
                            ></span>
                            <span class="category-name">{{ getRecordTypeLabel(record.record_type) }}</span>
                          </div>
                          <div class="item-time">{{ formatRecordTime(record.date) }}</div>
                        </div>

                        <div v-if="record.description" class="item-description">
                          {{ record.description }}
                        </div>
                      </div>

                      <!-- 右侧删除按钮 -->
                      <div class="item-actions-right">
                        <el-button
                          type="danger"
                          text
                          size="small"
                          @click.stop="deleteRecord(record.id)"
                          class="delete-button"
                          :title="'删除记录'"
                        >
                          <el-icon><Delete /></el-icon>
                        </el-button>
                      </div>
                    </div>
                  </div>
                </div>
              </div>

              <!-- 简化空状态 -->
              <div v-else class="simple-empty">
                <div class="empty-icon">
                  <el-icon><TrendCharts /></el-icon>
                </div>
                <div class="empty-text">
                  <h3>暂无事件记录</h3>
                  <p>开始记录您宠物的事件历程</p>
                </div>
                <el-button type="primary" @click="openAddDialog">
                  <el-icon><Plus /></el-icon>
                  添加记录
                </el-button>
              </div>
            </div>
          </div>

          <!-- 表格视图 -->
          <div v-else-if="viewMode === 'table'" key="table" class="table-view">
            <el-card shadow="hover">
              <template #header>
                <div class="table-header">
                  <span class="table-title">记录列表</span>
                  <div v-if="selectedRecords.length > 0" class="table-batch-actions">
                    <el-button
                      type="success"
                      size="small"
                      @click="batchCompleteRecords"
                    >
                      <el-icon><Check /></el-icon>
                      完成选中 ({{ selectedRecords.length }})
                    </el-button>
                    <el-button
                      type="danger"
                      size="small"
                      @click="batchDeleteRecords"
                    >
                      <el-icon><Delete /></el-icon>
                      删除选中 ({{ selectedRecords.length }})
                    </el-button>
                  </div>
                </div>
              </template>
              <el-table
                v-if="filteredRecords.length > 0"
                :data="filteredRecords"
                style="width: 100%"
                @selection-change="handleSelectionChange"
                :row-class-name="tableRowClassName"
                @row-dblclick="editRecord"
              >
                <el-table-column type="selection" width="55" align="center" />
                <el-table-column label="日期" width="160" align="center">
                  <template #default="{ row }">
                    <div class="date-cell">
                      <el-icon class="date-icon"><Calendar /></el-icon>
                      <span :title="formatFullDateTime(row.date)">{{ formatDate(row.date) }}</span>
                    </div>
                  </template>
                </el-table-column>
                <el-table-column label="类型" width="140" align="center">
                  <template #default="{ row }">
                    <el-tag
                      :type="getRecordTypeTag(row.record_type)"
                      size="large"
                      effect="light"
                    >
                      {{ getRecordTypeLabel(row.record_type) }}
                    </el-tag>
                  </template>
                </el-table-column>
                <el-table-column label="描述" min-width="200">
                  <template #default="{ row }">
                    <span class="description-text" :title="row.description">
                      {{ row.description || '无描述' }}
                    </span>
                  </template>
                </el-table-column>
                <el-table-column label="下次提醒" width="160" align="center">
                  <template #default="{ row }">
                    <span v-if="row.next_due_date" class="reminder-text">
                      <el-icon><Bell /></el-icon>
                      {{ formatDate(row.next_due_date) }}
                    </span>
                    <span v-else class="no-reminder">-</span>
                  </template>
                </el-table-column>
                <el-table-column label="操作" width="120" align="center">
                  <template #default="{ row }">
                    <div class="action-buttons">
                      <div
                        class="completion-button"
                        :class="{ 'is-completed': row.is_completed }"
                        @click.stop="toggleRecordCompletion(row)"
                        :title="row.is_completed ? '标记为未完成' : '标记为已完成'"
                      >
                        <el-icon v-if="row.is_completed" class="check-icon">
                          <Check />
                        </el-icon>
                      </div>
                      <div
                        class="delete-button"
                        @click.stop="deleteRecord(row.id)"
                        :title="'删除记录'"
                      >
                        <el-icon><Delete /></el-icon>
                      </div>
                    </div>
                  </template>
                </el-table-column>
              </el-table>
              <el-empty v-else description="暂无事件记录，快去添加吧！">
                <el-button type="primary" @click="openAddDialog">
                  <el-icon><Plus /></el-icon>
                  添加第一条记录
                </el-button>
              </el-empty>
            </el-card>
          </div>
        </transition>
        </el-card>
      </div>

      <!-- 添加/编辑记录对话框 -->
      <el-dialog v-model="showAddDialog" :title="isEditMode ? '编辑事件记录' : '添加事件记录'" width="500px">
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

      <!-- 记录类型管理对话框 -->
      <TypeManagementDialog
        v-model="showTypeManagement"
        title="管理事件记录类型"
        table-name="event_record_types"
        :predefined-types="predefinedEventRecordTypes"
        @types-updated="fetchRecordTypes"
      />
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, inject, watch, computed, nextTick } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { Plus, Delete, Edit, Calendar, Bell, Clock, Document, ArrowLeft, ArrowRight, Close, Check, TrendCharts, Monitor, Warning, Operation, Star, CircleCheck, Filter, Setting, MoreFilled } from '@element-plus/icons-vue';
import draggable from 'vuedraggable';
import StandardTag from '@/components/common/StandardTag.vue';
import EnhancedViewToggle from '@/components/common/EnhancedViewToggle.vue';
import TypeManagementDialog from '@/components/common/TypeManagementDialog.vue';
import CalendarViewPreset from '@/components/presets/CalendarViewPreset.vue';
import { gsap } from 'gsap';
import { useMotion } from '@vueuse/motion';

const supabase = inject('supabase');
const eventRecords = ref([]);
const selectedRecords = ref([]);
const showAddDialog = ref(false);
const isEditMode = ref(false);

// 新增的响应式数据
const selectedDate = ref(new Date());
const calendarView = ref('month');
const viewMode = ref('cards'); // cards, timeline, table
const selectedRecordTypes = ref([]); // 筛选的记录类型（多选）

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

// 记录类型管理
const recordTypes = ref([]);
const showTypeManagement = ref(false);

// 当前记录
const currentRecord = ref({
  id: null,
  date: '',
  record_type: '',
  description: '',
  notes: '',
  next_due_date: null,
  is_completed: false
});

const currentPetId = ref(localStorage.getItem('currentPetId'));

// 视图切换选项
const calendarViewOptions = [
  { value: 'month', label: '月视图' },
  { value: 'week', label: '周视图' },
  { value: 'year', label: '年视图' }
];

const viewModeOptions = [
  { value: 'cards', label: '卡片' },
  { value: 'timeline', label: '时间线' },
  { value: 'table', label: '表格' }
];

// 为 CalendarViewPreset 组件准备的映射
const colorMapping = computed(() => {
  const mapping = {};
  recordTypes.value.forEach(type => {
    mapping[type.value] = type.color;
  });
  return mapping;
});

const labelMapping = computed(() => {
  const mapping = {};
  recordTypes.value.forEach(type => {
    mapping[type.value] = type.label;
  });
  return mapping;
});

// 计算属性
const filteredRecords = computed(() => {
  let records = eventRecords.value;

  // 按记录类型筛选
  if (selectedRecordTypes.value.length > 0) {
    records = records.filter(record =>
      selectedRecordTypes.value.includes(record.record_type)
    );
  }

  // 按日期筛选
  if (isDateFiltered.value && selectedDateForFilter.value) {
    records = records.filter(record =>
      record.originalDate === selectedDateForFilter.value
    );
  }

  return records;
});

// 统计相关计算属性
const currentMonthRecords = computed(() => {
  const now = new Date();
  const currentMonth = now.getMonth();
  const currentYear = now.getFullYear();

  return eventRecords.value.filter(record => {
    const recordDate = new Date(record.originalDate);
    return recordDate.getMonth() === currentMonth &&
           recordDate.getFullYear() === currentYear;
  });
});

const pendingReminders = computed(() => {
  const today = new Date().toISOString().split('T')[0];
  return eventRecords.value.filter(record =>
    record.next_due_date && record.next_due_date <= today && !record.is_completed
  );
});

const recentRecords = computed(() => {
  const sevenDaysAgo = new Date();
  sevenDaysAgo.setDate(sevenDaysAgo.getDate() - 7);
  const sevenDaysAgoStr = sevenDaysAgo.toISOString().split('T')[0];

  return eventRecords.value.filter(record =>
    record.originalDate >= sevenDaysAgoStr
  );
});

// 时间线视图的分组数据
const groupedRecords = computed(() => {
  const groups = {};
  filteredRecords.value.forEach(record => {
    const date = record.originalDate;
    if (!groups[date]) {
      groups[date] = [];
    }
    groups[date].push(record);
  });

  // 按日期排序
  const sortedGroups = {};
  Object.keys(groups).sort((a, b) => new Date(b) - new Date(a)).forEach(date => {
    sortedGroups[date] = groups[date].sort((a, b) => new Date(b.originalDate) - new Date(a.originalDate));
  });

  return sortedGroups;
});

// 预定义的事件记录类型
const predefinedEventRecordTypes = () => {
  return [
    { value: 'vaccination', label: '疫苗接种', color: '#67C23A', is_system: true, sort_order: 1 },
    { value: 'deworming', label: '驱虫', color: '#E6A23C', is_system: true, sort_order: 2 },
    { value: 'medical', label: '医疗检查', color: '#409EFF', is_system: true, sort_order: 3 },
    { value: 'grooming', label: '美容护理', color: '#F56C6C', is_system: true, sort_order: 4 },
    { value: 'training', label: '训练', color: '#909399', is_system: true, sort_order: 5 },
    { value: 'allergy', label: '过敏记录', color: '#FF5722', is_system: true, sort_order: 6 },
    { value: 'surgery', label: '手术记录', color: '#9C27B0', is_system: true, sort_order: 7 },
    { value: 'other', label: '其他', color: '#607D8B', is_system: true, sort_order: 8 },
  ];
};

// 方法
const fetchEventRecords = async () => {
  if (!currentPetId.value) {
    eventRecords.value = [];
    return;
  }
  try {
    const { data, error } = await supabase
      .from('event_records')
      .select('*')
      .eq('pet_id', currentPetId.value)
      .order('date', { ascending: false });
    if (error) throw error;
    eventRecords.value = data.map(record => ({
      ...record,
      // 保留原始日期用于比较和计算
      originalDate: record.date,
      originalNextDueDate: record.next_due_date,
      // 格式化日期用于显示
      date: formatDate(record.date),
      next_due_date: record.next_due_date ? formatDate(record.next_due_date) : null
    }));
  } catch (error) {
    console.error('获取事件记录失败:', error.message);
    ElMessage.error('获取事件记录失败: ' + error.message);
    eventRecords.value = [];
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
    pet_id: currentPetId.value,
    record_type: currentRecord.value.record_type,
    // 确保日期是 YYYY-MM-DD 格式，如果已经是此格式则不需要转换
    date: currentRecord.value.date instanceof Date ? currentRecord.value.date.toISOString().split('T')[0] : currentRecord.value.date,
    next_due_date: currentRecord.value.next_due_date instanceof Date ? currentRecord.value.next_due_date.toISOString().split('T')[0] : (currentRecord.value.next_due_date || null),
    description: currentRecord.value.notes // 将表单的 notes 映射到数据库的 description
  };

  // 如果是编辑模式，添加ID
  if (isEditMode.value) {
    recordToSave.id = currentRecord.value.id;
  }

  try {
    if (isEditMode.value) {
      const { error } = await supabase
        .from('event_records')
        .update(recordToSave)
        .eq('id', currentRecord.value.id);
      if (error) throw error;
      ElMessage.success('事件记录更新成功！');
    } else {
      // 新增记录时删除id字段，让数据库自动生成
      delete recordToSave.id;
      const { error } = await supabase
        .from('event_records')
        .insert([recordToSave]);
      if (error) throw error;
      ElMessage.success('事件记录添加成功！');
    }
    showAddDialog.value = false;
    fetchEventRecords();
  } catch (error) {
    console.error('保存事件记录失败:', error.message);
    ElMessage.error('保存事件记录失败: ' + error.message);
  }
};

const editRecord = (record) => {
  isEditMode.value = true;
  // 从 eventRecords 查找原始记录，因为 record 可能是格式化后的
  const originalRecord = eventRecords.value.find(r => r.id === record.id);
  if (originalRecord) {
      currentRecord.value = {
          ...originalRecord,
          // 使用原始日期，如果没有则解析格式化日期
          date: originalRecord.originalDate || (originalRecord.date ? originalRecord.date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3') : ''),
          next_due_date: originalRecord.originalNextDueDate || (originalRecord.next_due_date ? originalRecord.next_due_date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3') : null),
          notes: originalRecord.description // 将数据库的 description 映射回表单的 notes
      };
  } else {
      // Fallback if not found, though ideally it should always be found
      currentRecord.value = {
          ...record,
          date: record.originalDate || (record.date ? record.date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3') : ''),
          next_due_date: record.originalNextDueDate || (record.next_due_date ? record.next_due_date.replace(/(\d{4})年(\d{1,2})月(\d{1,2})日/, '$1-$2-$3') : null),
          notes: record.description
      };
  }
  showAddDialog.value = true;
};

const deleteRecord = async (id) => {
  try {
    await ElMessageBox.confirm('确定要删除这条事件记录吗？', '提示', {
      confirmButtonText: '确定',
      cancelButtonText: '取消',
      type: 'warning',
    });
    const { error } = await supabase
      .from('event_records')
      .delete()
      .eq('id', id);
    if (error) throw error;
    ElMessage.success('事件记录删除成功！');
    fetchEventRecords();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除事件记录失败:', error.message);
      ElMessage.error('删除事件记录失败: ' + error.message);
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

// 日期格式化方法
const formatDate = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  return date.toLocaleDateString('zh-CN', {
    year: 'numeric',
    month: 'long',
    day: 'numeric'
  });
};

const formatFullDateTime = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  return date.toLocaleString('zh-CN');
};

const formatGroupDate = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  return date.toLocaleDateString('zh-CN', {
    month: 'long',
    day: 'numeric'
  });
};

const formatGroupDay = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  const today = new Date();
  const yesterday = new Date(today);
  yesterday.setDate(yesterday.getDate() - 1);

  if (date.toDateString() === today.toDateString()) {
    return '今天';
  } else if (date.toDateString() === yesterday.toDateString()) {
    return '昨天';
  } else {
    return date.toLocaleDateString('zh-CN', { weekday: 'long' });
  }
};

const formatRecordTime = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  return date.toLocaleTimeString('zh-CN', {
    hour: '2-digit',
    minute: '2-digit'
  });
};

// 记录类型相关方法
const getRecordTypeLabel = (type) => {
  const recordType = recordTypes.value.find(t => t.value === type);
  return recordType ? recordType.label : type;
};

const getRecordTypeColor = (type) => {
  const recordType = recordTypes.value.find(t => t.value === type);
  return recordType ? recordType.color : '#909399';
};

const getRecordTypeTag = (type) => {
  const colorMap = {
    vaccination: 'success',
    deworming: 'warning',
    medical: 'primary',
    grooming: 'danger',
    training: 'info',
    allergy: 'danger',
    surgery: 'warning',
    other: 'info'
  };
  return colorMap[type] || 'info';
};

// 筛选相关方法
const toggleRecordType = (typeValue) => {
  const index = selectedRecordTypes.value.indexOf(typeValue);
  if (index > -1) {
    selectedRecordTypes.value.splice(index, 1);
  } else {
    selectedRecordTypes.value.push(typeValue);
  }
};

const clearTypeFilter = () => {
  selectedRecordTypes.value = [];
};

const clearDateFilter = () => {
  isDateFiltered.value = false;
  selectedDateForFilter.value = '';
};

// 视图切换方法
const handleViewModeChange = (mode) => {
  viewMode.value = mode;
};

// 日历相关方法
const handleDateChange = (date) => {
  selectedDate.value = new Date(date);
};

const goToPreviousMonth = () => {
  const newDate = new Date(selectedDate.value);
  newDate.setMonth(newDate.getMonth() - 1);
  selectedDate.value = newDate;
};

const goToCurrentMonth = () => {
  selectedDate.value = new Date();
};

const goToNextMonth = () => {
  const newDate = new Date(selectedDate.value);
  newDate.setMonth(newDate.getMonth() + 1);
  selectedDate.value = newDate;
};

// 日历事件处理
const handleCalendarDateClick = (dateStr, records) => {
  if (records && records.length > 0) {
    selectedDateForFilter.value = dateStr;
    isDateFiltered.value = true;
  }
};

const handleCalendarDateDoubleClick = (dateStr) => {
  // 双击日期添加新记录
  resetCurrentRecord();
  currentRecord.value.date = dateStr;
  isEditMode.value = false;
  showAddDialog.value = true;
};

const handleCalendarViewChange = (view) => {
  calendarView.value = view;
};

const handleCalendarDateChange = (date) => {
  selectedDate.value = new Date(date);
};

const handleRecordClick = (record) => {
  // 单击记录可以进行一些操作，比如显示详情
  console.log('Record clicked:', record);
};

const handleRecordEdit = (record) => {
  editRecord(record);
};

// 批量操作方法
const batchDeleteRecords = async () => {
  if (selectedRecords.value.length === 0) {
    ElMessage.warning('请先选择要删除的记录');
    return;
  }

  try {
    await ElMessageBox.confirm(
      `确定要删除选中的 ${selectedRecords.value.length} 条记录吗？`,
      '批量删除',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning',
      }
    );

    const ids = selectedRecords.value.map(record => record.id);
    const { error } = await supabase
      .from('event_records')
      .delete()
      .in('id', ids);

    if (error) throw error;

    ElMessage.success(`成功删除 ${selectedRecords.value.length} 条记录`);
    selectedRecords.value = [];
    fetchEventRecords();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('批量删除失败:', error.message);
      ElMessage.error('批量删除失败: ' + error.message);
    }
  }
};

const batchCompleteRecords = async () => {
  if (selectedRecords.value.length === 0) {
    ElMessage.warning('请先选择要完成的记录');
    return;
  }

  try {
    const ids = selectedRecords.value.map(record => record.id);
    const { error } = await supabase
      .from('event_records')
      .update({ is_completed: true })
      .in('id', ids);

    if (error) throw error;

    ElMessage.success(`成功完成 ${selectedRecords.value.length} 条记录`);
    selectedRecords.value = [];
    fetchEventRecords();
  } catch (error) {
    console.error('批量完成失败:', error.message);
    ElMessage.error('批量完成失败: ' + error.message);
  }
};

const toggleRecordCompletion = async (record) => {
  try {
    const { error } = await supabase
      .from('event_records')
      .update({ is_completed: !record.is_completed })
      .eq('id', record.id);

    if (error) throw error;

    ElMessage.success(record.is_completed ? '记录已标记为未完成' : '记录已标记为完成');
    fetchEventRecords();
  } catch (error) {
    console.error('更新记录状态失败:', error.message);
    ElMessage.error('更新记录状态失败: ' + error.message);
  }
};

// 表格相关方法
const handleSelectionChange = (selection) => {
  selectedRecords.value = selection;
};

const tableRowClassName = ({ row }) => {
  if (row.is_completed) {
    return 'completed-row';
  }
  return '';
};

// 记录类型管理
const fetchRecordTypes = async () => {
  try {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      recordTypes.value = predefinedEventRecordTypes();
      return;
    }

    const { data, error } = await supabase
      .from('event_record_types')
      .select('*')
      .or(`user_id.eq.${user.id},is_system.eq.true`)
      .order('sort_order', { ascending: true });

    if (error) throw error;

    if (data && data.length > 0) {
      // 过滤掉隐藏的类型
      recordTypes.value = data.filter(type => !type.is_hidden);
    } else {
      recordTypes.value = predefinedEventRecordTypes();
    }
  } catch (error) {
    console.error('获取记录类型失败:', error.message);
    recordTypes.value = predefinedEventRecordTypes();
  }
};

// 监听当前宠物变化
const handleCurrentPetChanged = (event) => {
  currentPetId.value = event.detail.petId;
  fetchEventRecords();
};

// 监听selectedDate变化，同步年月选择器
watch(selectedDate, (newDate) => {
  currentYear.value = newDate.getFullYear();
  currentMonth.value = newDate.getMonth();
}, { immediate: true });

// 生命周期
onMounted(() => {
  fetchRecordTypes();
  fetchEventRecords();
  window.addEventListener('currentPetChanged', handleCurrentPetChanged, { passive: true });
});

import { onBeforeUnmount } from 'vue';
onBeforeUnmount(() => {
  window.removeEventListener('currentPetChanged', handleCurrentPetChanged);
});
</script>

<style scoped>
/* 引入类型管理对话框样式 */
@import '@/styles/type-management-dialog.css';
.event-records-view {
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

.add-record-btn .add-icon {
  margin-right: 8px;
  font-size: 16px;
}

.btn-text {
  font-weight: 600;
}

/* 日历面板 */
.calendar-section {
  margin-bottom: 24px;
}

/* 日历导航 */
.calendar-navigation-section {
  margin-bottom: 24px;
}

.navigation-content {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px;
  gap: 16px;
  flex-wrap: wrap;
}

.date-selectors {
  display: flex;
  gap: 12px;
  align-items: center;
}

.month-picker {
  min-width: 180px;
}

.quick-nav {
  display: flex;
  gap: 8px;
}

.view-controls {
  display: flex;
  gap: 8px;
}

/* 筛选面板 */
.filter-section {
  margin-bottom: 24px;
}

.filter-content {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px;
  gap: 16px;
  flex-wrap: wrap;
}

.type-filter {
  display: flex;
  align-items: center;
  gap: 16px;
  flex: 1;
}

.filter-label {
  display: flex;
  align-items: center;
  gap: 8px;
  font-weight: 600;
  color: #606266;
  white-space: nowrap;
}

.filter-tags {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  align-items: center;
}

.filter-tag {
  cursor: pointer;
  transition: all 0.3s ease;
}

.clear-filter-btn {
  margin-left: 8px;
}

.view-mode-section {
  display: flex;
  align-items: center;
}

.type-management {
  display: flex;
  align-items: center;
}

.manage-types-btn {
  font-size: 14px;
}

/* 统计面板 */
.stats-section {
  margin-bottom: 24px;
}

.stats-header {
  display: flex;
  align-items: center;
  gap: 8px;
  font-weight: 600;
  color: #303133;
}

.stats-title {
  display: flex;
  align-items: center;
  gap: 8px;
}

.stats-content {
  padding: 0;
}

.stats-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
  gap: 16px;
}

.stat-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 16px;
  background: #f8f9fa;
  border-radius: 8px;
  transition: all 0.3s ease;
}

.stat-item:hover {
  background: #f0f2f5;
  transform: translateY(-2px);
}

.stat-icon {
  width: 40px;
  height: 40px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  color: white;
  font-size: 18px;
}

.stat-icon.total {
  background: linear-gradient(135deg, #409EFF, #36D1DC);
}

.stat-icon.month {
  background: linear-gradient(135deg, #67C23A, #85CE61);
}

.stat-icon.pending {
  background: linear-gradient(135deg, #E6A23C, #F7BA2A);
}

.stat-icon.recent {
  background: linear-gradient(135deg, #F56C6C, #F78989);
}

.stat-info {
  flex: 1;
}

.stat-value {
  font-size: 20px;
  font-weight: 600;
  color: #303133;
  margin-bottom: 4px;
}

.stat-label {
  font-size: 12px;
  color: #909399;
  font-weight: 500;
}

/* 记录展示面板 */
.records-section {
  margin-bottom: 24px;
}

.records-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-weight: 600;
  color: #303133;
}

.records-title {
  display: flex;
  align-items: center;
  gap: 8px;
}

.record-count {
  color: #909399;
  font-weight: 400;
  font-size: 14px;
}

.batch-delete-btn {
  background: linear-gradient(135deg, #F56C6C, #F78989);
  border: none;
  color: white;
  font-weight: 600;
}

/* 日期筛选提示 */
.date-filter-notice {
  margin-bottom: 16px;
}

.filter-actions {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

/* 视图切换动画 */
.view-fade-enter-active,
.view-fade-leave-active {
  transition: all 0.3s ease;
}

.view-fade-enter-from,
.view-fade-leave-to {
  opacity: 0;
  transform: translateY(20px);
}

/* 卡片视图样式 */
.cards-view {
  padding: 16px 0;
}

.records-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(320px, 1fr));
  gap: 16px;
}

.record-card {
  border-radius: 12px;
  border: 2px solid transparent;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  overflow: hidden;
  cursor: pointer;
}

.record-card:hover {
  transform: translateY(-4px);
  box-shadow: 0 8px 25px rgba(0, 0, 0, 0.15);
}

.record-card.selected {
  border-color: #409EFF;
  box-shadow: 0 4px 20px rgba(64, 158, 255, 0.3);
}

.record-card.is-completed {
  opacity: 0.7;
  background: #f8f9fa;
}

.record-content {
  padding: 16px;
}

.record-header {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  margin-bottom: 12px;
}

.record-type-badge {
  flex-shrink: 0;
}

.record-actions {
  display: flex;
  align-items: center;
  gap: 8px;
}

.record-checkbox {
  margin-right: 8px;
}

.action-btn {
  padding: 4px;
  border-radius: 6px;
  transition: all 0.3s ease;
}

.action-btn:hover {
  background: #f0f2f5;
  transform: scale(1.1);
}

.record-body {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.record-description {
  font-size: 14px;
  color: #303133;
  line-height: 1.5;
  word-break: break-word;
}

.record-meta {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-size: 12px;
  color: #909399;
  margin-top: 8px;
}

.record-date,
.next-due {
  display: flex;
  align-items: center;
  gap: 4px;
}

.next-due {
  color: #E6A23C;
  font-weight: 500;
}

/* 时间线视图样式 */
.timeline-view {
  padding: 16px 0;
}

.simple-timeline {
  position: relative;
}

.timeline-container {
  display: flex;
  flex-direction: column;
  gap: 24px;
}

.timeline-group {
  position: relative;
}

.group-header {
  margin-bottom: 16px;
  padding-left: 40px;
}

.date-label {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.date-text {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
}

.date-sub {
  font-size: 12px;
  color: #909399;
  font-weight: 500;
}

.group-items {
  display: flex;
  flex-direction: column;
  gap: 12px;
  position: relative;
  padding-left: 40px;
}

.group-items::before {
  content: '';
  position: absolute;
  left: 16px;
  top: 0;
  bottom: 0;
  width: 2px;
  background: linear-gradient(to bottom, #409EFF, #67C23A);
  border-radius: 1px;
}

.timeline-item {
  position: relative;
  background: white;
  border: 2px solid #e4e7ed;
  border-radius: 12px;
  padding: 16px;
  transition: all 0.3s ease;
  display: flex;
  align-items: center;
  gap: 16px;
  cursor: pointer;
}

.timeline-item::before {
  content: '';
  position: absolute;
  left: -28px;
  top: 50%;
  transform: translateY(-50%);
  width: 12px;
  height: 12px;
  border-radius: 50%;
  background: white;
  border: 3px solid #409EFF;
  z-index: 2;
}

.timeline-item:hover {
  transform: translateX(8px);
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.1);
}

.timeline-item.is-completed {
  opacity: 0.7;
  background: #f8f9fa;
}

.timeline-item.is-completed::before {
  background: #67C23A;
  border-color: #67C23A;
}

.item-completion-left {
  flex-shrink: 0;
}

.completion-button {
  width: 24px;
  height: 24px;
  border: 2px solid #dcdfe6;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.3s ease;
  background: white;
}

.completion-button:hover {
  border-color: #67C23A;
  transform: scale(1.1);
}

.completion-button.is-completed {
  background: #67C23A;
  border-color: #67C23A;
  color: white;
}

.check-icon {
  font-size: 14px;
}

.item-content {
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.content-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.item-category {
  display: flex;
  align-items: center;
  gap: 8px;
}

.category-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
}

.category-name {
  font-size: 14px;
  font-weight: 600;
  color: #303133;
}

.item-time {
  font-size: 12px;
  color: #909399;
  font-weight: 500;
}

.item-description {
  font-size: 14px;
  color: #606266;
  line-height: 1.5;
  word-break: break-word;
}

.item-actions-right {
  flex-shrink: 0;
}

.delete-button {
  padding: 4px;
  border-radius: 6px;
  transition: all 0.3s ease;
  color: #f56c6c;
}

.delete-button:hover {
  background: #fef0f0;
  transform: scale(1.1);
}

/* 简化空状态 */
.simple-empty {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: 60px 20px;
  text-align: center;
}

.empty-icon {
  font-size: 64px;
  color: #dcdfe6;
  margin-bottom: 16px;
}

.empty-text h3 {
  margin: 0 0 8px 0;
  font-size: 18px;
  color: #303133;
  font-weight: 600;
}

.empty-text p {
  margin: 0 0 24px 0;
  font-size: 14px;
  color: #909399;
}

/* 表格视图样式 */
.table-view {
  padding: 16px 0;
}

.table-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  font-weight: 600;
  color: #303133;
}

.table-title {
  display: flex;
  align-items: center;
  gap: 8px;
}

.table-batch-actions {
  display: flex;
  gap: 8px;
}

.date-cell {
  display: flex;
  align-items: center;
  gap: 8px;
}

.date-icon {
  color: #409EFF;
  font-size: 14px;
}

.description-text {
  display: block;
  max-width: 200px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.reminder-text {
  display: flex;
  align-items: center;
  gap: 4px;
  color: #E6A23C;
  font-weight: 500;
}

.no-reminder {
  color: #c0c4cc;
  font-style: italic;
}

.action-buttons {
  display: flex;
  align-items: center;
  gap: 8px;
  justify-content: center;
}

/* 表格行样式 */
:deep(.completed-row) {
  background-color: #f8f9fa;
  opacity: 0.7;
}

:deep(.completed-row td) {
  color: #909399;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .event-records-view {
    padding: 12px;
  }

  .header-content {
    flex-direction: column;
    gap: 16px;
    align-items: stretch;
  }

  .navigation-content {
    flex-direction: column;
    gap: 12px;
    align-items: stretch;
  }

  .filter-content {
    flex-direction: column;
    gap: 12px;
    align-items: stretch;
  }

  .stats-grid {
    grid-template-columns: repeat(2, 1fr);
  }

  .records-grid {
    grid-template-columns: 1fr;
  }

  .timeline-item {
    flex-direction: column;
    align-items: flex-start;
    gap: 12px;
  }

  .content-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }

  .record-meta {
    flex-direction: column;
    align-items: flex-start;
    gap: 4px;
  }
}

@media (max-width: 480px) {
  .stats-grid {
    grid-template-columns: 1fr;
  }

  .group-items {
    padding-left: 20px;
  }

  .group-header {
    padding-left: 20px;
  }

  .timeline-item::before {
    left: -12px;
    width: 8px;
    height: 8px;
  }
}
</style>
