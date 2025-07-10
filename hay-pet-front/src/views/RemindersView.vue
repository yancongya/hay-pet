<template>
  <div class="reminders-view">
    <div v-if="!currentPetId" class="no-pet-selected">
      <el-empty description="请先在左侧选择一个宠物以查看或管理提醒事项" />
    </div>
    <div v-else>
      <!-- 页面标题栏 -->
      <PageHeaderBar
        title="提醒事项"
        subtitle="管理您的宠物提醒事项"
        add-button-text="添加提醒"
        @add-click="openAddDialog"
      />

      <!-- 统计信息卡片 - 移到标题栏下方 -->
      <div class="stats-section">
        <div class="stats-grid">
          <!-- 总提醒数量卡片 -->
          <el-card class="stat-card total-reminders" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Document /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">总提醒数</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 50%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 70%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ totalReminders }}</div>
                  <div class="stat-date">全部提醒</div>
                </template>
              </div>
            </div>
          </el-card>

          <!-- 待处理提醒卡片 -->
          <el-card class="stat-card pending-reminders" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Bell /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">待处理</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 60%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 40%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ pendingReminders }}</div>
                  <div class="stat-date">需要关注</div>
                </template>
              </div>
            </div>
          </el-card>

          <!-- 已完成提醒卡片 -->
          <el-card class="stat-card completed-reminders" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Check /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">已完成</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 55%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 75%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ completedReminders }}</div>
                  <div class="stat-date">完成率 {{ completionRate }}%</div>
                </template>
              </div>
            </div>
          </el-card>

          <!-- 时间维度切换卡片 - 可点击切换时间维度 -->
          <el-card
            class="stat-card time-dimension-switch clickable-stat-card"
            shadow="hover"
            @click="cyclePeriodDimension"
          >
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Calendar /></el-icon>
                <div class="cycle-indicator">
                  <el-icon><RefreshRight /></el-icon>
                </div>
              </div>
              <div class="stat-info">
                <div class="stat-label">{{ currentPeriodStatTitle }}</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 65%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 45%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ currentPeriodReminders }}</div>
                  <div class="stat-date">{{ currentPeriodTitle }}</div>
                </template>
              </div>
            </div>
          </el-card>
        </div>
      </div>

      <!-- 分类筛选面板 -->
      <div class="filter-section">
        <el-card shadow="hover">
          <div class="filter-content">
            <div class="filter-group">
              <div class="filter-header">
                <div class="filter-label-section">
                  <span class="filter-label">提醒分类：</span>
                  <span v-if="selectedCategories.length > 0" class="selected-count">
                    已选择 {{ selectedCategories.length }} 个分类
                  </span>
                </div>
                <div class="quick-add-hint">
                  <div v-if="quickForm.category" class="selected-category-hint">
                    💡 点击分类标签选择分类，然后输入信息进行快速添加
                  </div>
                  <div v-else-if="selectedCategories.length === 0" class="no-category-hint">
                    💡 点击分类标签选择分类，然后输入信息进行快速添加
                  </div>
                  <div v-else-if="selectedCategories.length > 1" class="multi-category-hint">
                    ⚠️ 请选择单个分类进行快速添加
                  </div>
                </div>
              </div>
              <div class="category-tags-container">
                <!-- 全部标签 -->
                <StandardTag
                  text="全部"
                  variant="primary"
                  :active="selectedCategories.length === 0"
                  :background-color="getAllTagBackground(selectedCategories.length === 0)"
                  :color="getAllTagColor(selectedCategories.length === 0)"
                  :border-color="getAllTagBorderColor(selectedCategories.length === 0)"
                  :editable="false"
                  :deletable="false"
                  :draggable="false"
                  :show-actions="false"
                  class="all-tag-standard"
                  @click="handleCategoryFilter('')"
                />

                <!-- 可拖拽的分类标签 -->
                <draggable
                  v-model="reminderCategories"
                  v-bind="dragOptions"
                  @start="onDragStart"
                  @end="onDragEnd"
                  item-key="id"
                  :key="reminderCategories.length"
                  class="draggable-container"
                  tag="div"
                >
                  <template #item="{ element: category }">
                    <div class="draggable-item">
                      <StandardTag
                        :text="category.label"
                        :variant="getTagVariant(category.color)"
                        :active="selectedCategories.includes(category.value)"
                        :editable="true"
                        :deletable="true"
                        :color="getTagTextColor(category.color, selectedCategories.includes(category.value))"
                        :background-color="getTagBackground(category.color, selectedCategories.includes(category.value))"
                        :border-color="getTagBorderColor(category.color, selectedCategories.includes(category.value))"
                        :class="{
                          'is-dragging': isDragging,
                          'multi-selected': selectedCategories.includes(category.value)
                        }"
                        @click="handleCategoryFilter(category.value)"
                        @edit="editCategory(category)"
                        @delete="deleteCategory(category.value)"
                      />
                    </div>
                  </template>
                </draggable>

                <!-- 添加分类按钮 -->
                <AddButton
                  @click="showAddCategoryDialog = true"
                  tooltip="添加新分类"
                  variant="primary"
                  size="md"
                  animation="rotate"
                />
              </div>
            </div>

            <!-- 快速添加区域 -->
            <div class="quick-add-section">
              <div class="quick-add-form">
                <el-input
                  v-model="quickForm.title"
                  placeholder="提醒标题"
                  class="quick-title-input"
                  size="default"
                  clearable
                  :disabled="!canQuickAdd"
                />
                <el-input
                  v-model="quickForm.notes"
                  placeholder="备注（可选）"
                  class="quick-notes-input"
                  size="default"
                  clearable
                  :disabled="!canQuickAdd"
                />
                <el-date-picker
                  v-model="quickForm.due_date"
                  type="datetime"
                  placeholder="选择提醒时间"
                  class="quick-date-picker"
                  size="default"
                  :disabled="!canQuickAdd"
                  :default-time="new Date(2000, 1, 1, 12, 0, 0)"
                />
                <el-select
                  v-model="quickForm.priority"
                  placeholder="优先级"
                  class="quick-priority-select"
                  size="default"
                  :disabled="!canQuickAdd"
                >
                  <el-option label="低" value="low" />
                  <el-option label="中" value="medium" />
                  <el-option label="高" value="high" />
                </el-select>
                <el-select
                  v-model="quickForm.cycle_type"
                  placeholder="循环设置"
                  class="quick-cycle-select"
                  size="default"
                  :disabled="!canQuickAdd"
                  clearable
                >
                  <el-option label="每日循环" value="daily" />
                  <el-option label="每周循环" value="weekly" />
                  <el-option label="每月循环" value="monthly" />
                  <el-option label="每年循环" value="yearly" />
                  <el-option label="自定义间隔" value="custom" />
                </el-select>
                <el-button
                  type="primary"
                  class="quick-add-btn"
                  :disabled="!canQuickSubmit"
                  :loading="quickSubmitting"
                  @click="submitQuickReminder"
                  size="default"
                >
                  <el-icon><Plus /></el-icon>
                  快速添加
                </el-button>
                <el-button
                  type="info"
                  class="detailed-entry-btn"
                  @click="openAddDialog"
                  size="default"
                  plain
                >
                  <el-icon><Edit /></el-icon>
                  详细设置
                </el-button>
              </div>
            </div>
          </div>
        </el-card>
      </div>

      <!-- 提醒日历面板 -->
      <el-card shadow="hover" class="calendar-card">
        <template #header>
          <div class="calendar-header">
            <span class="calendar-title">提醒日历</span>
            <div class="time-navigation">
              <el-button
                text
                size="small"
                @click="navigateToPrevious"
                class="nav-btn"
                :icon="ArrowLeft"
              />
              <el-tooltip
                content="左键选择时间，右键回到当前时期"
                placement="bottom"
              >
                <el-button
                  text
                  @click="showTimePickerDialog"
                  @contextmenu.prevent="jumpToCurrentPeriod"
                  class="period-title-btn"
                >
                  {{ currentPeriodTitle }}
                </el-button>
              </el-tooltip>
              <el-button
                text
                size="small"
                @click="navigateToNext"
                :disabled="!canNavigateToNext"
                class="nav-btn"
                :icon="ArrowRight"
              />
            </div>
          </div>
        </template>

        <CalendarViewPreset
          title="提醒日历"
          :records="reminders"
          :record-types="reminderCategories"
          :color-mapping="reminderColorMapping"
          :label-mapping="reminderLabelMapping"
          :show-stats="false"
          :initial-view="calendarViewFromTimeDimension"
          :initial-date="currentDate"
          :hide-view-toggle="true"
          :hide-header="true"
          :hide-navigation="true"
          record-id-field="id"
          record-type-field="category"
          record-date-field="due_date"
          record-desc-field="title"
          @date-click="handleCalendarDateClick"
          @date-dblclick="handleCalendarDateDoubleClick"
          @view-change="handleCalendarViewChange"
          @date-change="handleCalendarDateChange"
          @record-click="handleReminderClick"
          @record-edit="handleReminderEdit"
        />
      </el-card>

      <!-- 提醒事项展示面板 -->
      <div class="reminders-section">
        <el-card shadow="hover">
          <template #header>
            <div class="reminders-card-header">
              <span class="reminders-title">提醒事项</span>
              <div class="header-controls">
                <!-- 页面管理控制 -->
                <div class="page-management">
                  <span class="record-summary">
                    共 {{ totalRecords }} 条记录
                    <span class="page-info">
                      第 {{ currentPage }} 页，每页 {{ pageSize }} 条
                    </span>
                  </span>
                  <el-button
                    text
                    size="small"
                    @click="showPageSizeSettings"
                    class="page-size-btn"
                  >
                    设置每页条数
                  </el-button>
                </div>
                <!-- 视图切换 -->
                <EnhancedViewToggle
                  v-model="viewMode"
                  :options="viewModeOptions"
                  size="small"
                  @change="handleViewModeChange"
                />
              </div>
            </div>
          </template>

          <!-- 数据加载状态 -->
          <div v-if="loading" class="records-skeleton">
            <el-skeleton animated>
              <template #template>
                <div class="skeleton-records">
                  <div class="skeleton-records-header">
                    <el-skeleton-item variant="text" style="width: 15%;" />
                    <el-skeleton-item variant="text" style="width: 20%;" />
                    <el-skeleton-item variant="text" style="width: 25%;" />
                  </div>
                  <div v-for="i in 6" :key="i" class="skeleton-record-row">
                    <el-skeleton-item variant="circle" style="width: 20px; height: 20px;" />
                    <el-skeleton-item variant="text" style="width: 85%;" />
                    <el-skeleton-item variant="rect" style="width: 70px; height: 24px; border-radius: 12px;" />
                    <el-skeleton-item variant="text" style="width: 90%;" />
                    <el-skeleton-item variant="text" style="width: 60%;" />
                  </div>
                </div>
              </template>
            </el-skeleton>
          </div>

          <!-- 使用 RecordViewsPreset 组件 -->
          <RecordViewsPreset
            v-else
            :records="displayRecords"
            :view-mode="viewMode"
            :selected-records="selectedReminders"
            :color-mapping="reminderColorMapping"
            :label-mapping="reminderLabelMapping"
            :repeat-description-getter="getRepeatDescription"
            :taskModeDescriptionGetter="getTaskModeDescription"
            date-field="due_date"
            category-field="category"
            description-field="title"
            completed-field="is_completed"
            @edit="editReminder"
            @delete="handleDeleteReminder"
            @toggle-completion="toggleReminderStatus"
            @batch-complete="batchCompleteReminders"
            @batch-delete="batchDeleteReminders"
            @selection-change="handleSelectionChange"
            @view-mode-change="handleViewModeChange"
          >
            <template #empty-action>
              <el-button type="primary" @click="openAddDialog">
                <el-icon><Plus /></el-icon>
                添加第一条提醒
              </el-button>
            </template>
          </RecordViewsPreset>
        </el-card>
      </div>

      <!-- 悬浮提示框 -->
      <div
        v-if="showTooltip && tooltipReminders.length > 0"
        class="reminders-tooltip"
        :style="tooltipStyle"
      >
        <div class="tooltip-header">
          <el-icon><Calendar /></el-icon>
          {{ formatTooltipDate(tooltipDate) }}
        </div>
        <div class="tooltip-content">
          <div
            v-for="(reminder, index) in tooltipReminders.slice(0, 5)"
            :key="reminder.id"
            class="tooltip-reminder"
          >
            <StandardTag
              :text="getCategoryLabel(reminder.category)"
              :variant="getCategoryVariant(reminder.category)"
              size="xs"
              :editable="false"
              :deletable="false"
              :show-actions="false"
            />
            <span class="reminder-desc">
              {{ truncateDescription(reminder.title) }}
            </span>
          </div>
          <div
            v-if="tooltipReminders.length > 5"
            class="more-reminders-hint"
          >
            还有 {{ tooltipReminders.length - 5 }} 条提醒...
          </div>
        </div>
      </div>

      <!-- 添加/编辑提醒对话框 -->
      <el-dialog
        v-model="showAddDialog"
        :title="isEditMode ? '编辑提醒' : '添加提醒'"
        width="600px"
        @closed="resetCurrentReminder"
      >
        <el-form :model="currentReminder" label-width="100px" ref="reminderFormRef">
          <el-form-item label="标题" prop="title" :rules="[{ required: true, message: '请输入标题', trigger: 'blur' }]">
            <el-input v-model="currentReminder.title" placeholder="请输入提醒标题"></el-input>
          </el-form-item>

          <el-form-item label="分类" prop="category">
            <el-select v-model="currentReminder.category" placeholder="选择分类" style="width: 100%;">
              <el-option
                v-for="category in reminderCategories"
                :key="category.value"
                :label="category.label"
                :value="category.value"
              >
                <div style="display: flex; align-items: center; gap: 8px;">
                  <div
                    :style="{
                      width: '12px',
                      height: '12px',
                      borderRadius: '50%',
                      backgroundColor: category.color
                    }"
                  ></div>
                  <span>{{ category.label }}</span>
                </div>
              </el-option>
            </el-select>
          </el-form-item>

          <!-- 任务模式选择 -->
          <el-form-item label="任务模式" prop="task_mode">
            <el-radio-group v-model="currentReminder.task_mode" @change="handleTaskModeChange">
              <el-radio value="date">日期模式</el-radio>
              <el-radio value="cycle">循环模式</el-radio>
            </el-radio-group>
            <span class="form-help-text">
              日期模式：设置具体的截止日期；循环模式：设置重复执行的规则
            </span>
          </el-form-item>

          <!-- 日期模式设置 -->
          <el-form-item
            v-if="currentReminder.task_mode === 'date'"
            label="截止日期"
            prop="due_date"
          >
            <el-date-picker
              v-model="currentReminder.due_date"
              type="datetime"
              placeholder="选择日期时间"
              format="YYYY-MM-DD HH:mm:ss"
              value-format="YYYY-MM-DDTHH:mm:ss.SSSZ"
              style="width: 100%;"
              :clearable="false"
            ></el-date-picker>
            <span class="form-help-text">设置任务的截止日期和时间</span>
          </el-form-item>

          <!-- 循环模式设置 -->
          <div v-if="currentReminder.task_mode === 'cycle'">
            <el-form-item label="基准时间" prop="due_date">
              <el-date-picker
                v-model="currentReminder.due_date"
                type="datetime"
                placeholder="选择基准时间"
                format="YYYY-MM-DD HH:mm:ss"
                value-format="YYYY-MM-DDTHH:mm:ss.SSSZ"
                style="width: 100%;"
                :clearable="false"
              ></el-date-picker>
              <span class="form-help-text">设置循环任务的起始时间点</span>
            </el-form-item>

            <el-form-item label="循环规则" prop="repeat_type">
              <el-select v-model="currentReminder.repeat_type" placeholder="选择循环类型" style="width: 100%;" @change="handleRepeatTypeChange">
                <el-option label="每日循环" value="daily"></el-option>
                <el-option label="每周循环" value="weekly"></el-option>
                <el-option label="每月循环" value="monthly"></el-option>
                <el-option label="每年循环" value="yearly"></el-option>
                <el-option label="自定义间隔" value="custom"></el-option>
              </el-select>
            </el-form-item>

            <!-- 自定义循环间隔 -->
            <el-form-item
              v-if="currentReminder.repeat_type === 'custom'"
              label="循环间隔"
              prop="repeat_interval"
            >
              <el-input-number
                v-model="currentReminder.repeat_interval"
                :min="1"
                :max="365"
                placeholder="间隔天数"
                style="width: 100%;"
              />
              <span class="form-help-text">每 {{ currentReminder.repeat_interval || 1 }} 天循环一次</span>
            </el-form-item>
          </div>

          <el-form-item label="优先级" prop="priority">
            <el-select v-model="currentReminder.priority" placeholder="选择优先级" style="width: 100%;">
              <el-option label="高" value="高"></el-option>
              <el-option label="中" value="中"></el-option>
              <el-option label="低" value="低"></el-option>
            </el-select>
          </el-form-item>

          <el-form-item label="备注" prop="notes">
            <el-input
              type="textarea"
              :rows="3"
              v-model="currentReminder.notes"
              placeholder="请输入备注信息"
            ></el-input>
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showAddDialog = false">取消</el-button>
            <el-button type="primary" @click="saveReminder">保存</el-button>
          </span>
        </template>
      </el-dialog>

      <!-- 时间选择器对话框 -->
      <el-dialog
        v-model="showTimePicker"
        :title="getTimePickerTitle()"
        width="400px"
        :before-close="() => showTimePicker = false"
      >
        <div class="time-picker-content">
          <template v-if="timeDimension === 'month'">
            <el-date-picker
              v-model="tempSelectedDate"
              type="month"
              placeholder="选择月份"
              format="YYYY年MM月"
              value-format="YYYY-MM-DD"
              style="width: 100%"
            />
          </template>
          <template v-else-if="timeDimension === 'quarter'">
            <div class="quarter-picker">
              <el-select v-model="tempSelectedYear" placeholder="选择年份" style="width: 48%; margin-right: 4%">
                <el-option
                  v-for="year in getYearOptions()"
                  :key="year"
                  :label="`${year}年`"
                  :value="year"
                />
              </el-select>
              <el-select v-model="tempSelectedQuarter" placeholder="选择季度" style="width: 48%">
                <el-option label="第一季度" :value="1" />
                <el-option label="第二季度" :value="2" />
                <el-option label="第三季度" :value="3" />
                <el-option label="第四季度" :value="4" />
              </el-select>
            </div>
          </template>
          <template v-else-if="timeDimension === 'year'">
            <el-date-picker
              v-model="tempSelectedDate"
              type="year"
              placeholder="选择年份"
              format="YYYY年"
              value-format="YYYY-MM-DD"
              style="width: 100%"
            />
          </template>
        </div>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showTimePicker = false">取消</el-button>
            <el-button type="primary" @click="confirmTimeSelection">确定</el-button>
          </span>
        </template>
      </el-dialog>

      <!-- 添加/编辑分类对话框 -->
      <TypeManagementDialog
        v-model="showAddCategoryDialog"
        :is-edit-mode="isEditCategoryMode"
        type-label="分类"
        :data="newCategory"
        :predefined-colors="predefinedCategoryColors"
        @save="handleCategorySave"
        @cancel="handleCategoryCancel"
        @closed="resetCategoryDialog"
      />

      <!-- 页面大小设置对话框 -->
      <el-dialog
        v-model="showPageSizeDialog"
        title="设置每页显示条数"
        width="400px"
        :before-close="() => showPageSizeDialog = false"
      >
        <div class="page-size-setting">
          <p class="setting-description">设置表格视图每页显示的记录条数（5-50条）</p>
          <el-input-number
            v-model="tempPageSize"
            :min="5"
            :max="50"
            :step="5"
            size="large"
            style="width: 100%"
          />
          <div class="preset-sizes">
            <span class="preset-label">快速选择：</span>
            <el-button
              v-for="size in [10, 20, 30, 50]"
              :key="size"
              size="small"
              :type="tempPageSize === size ? 'primary' : 'default'"
              @click="tempPageSize = size"
            >
              {{ size }}条
            </el-button>
          </div>
        </div>
        <template #footer>
          <div class="dialog-footer">
            <el-button @click="showPageSizeDialog = false">取消</el-button>
            <el-button type="primary" @click="updatePageSize(tempPageSize)">确定</el-button>
          </div>
        </template>
      </el-dialog>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, onUnmounted, inject, computed, nextTick } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import {
  Plus, Delete, Edit, Calendar, Clock, Check, RefreshLeft, RefreshRight,
  Document, Bell, TrendCharts, ArrowLeft, ArrowRight
} from '@element-plus/icons-vue';
import draggable from 'vuedraggable';
import StandardTag from '@/components/common/StandardTag.vue';
import EnhancedViewToggle from '@/components/common/EnhancedViewToggle.vue';
import AddButton from '@/components/common/AddButton.vue';
import TypeManagementDialog from '@/components/common/TypeManagementDialog.vue';
import PageHeaderBar from '@/components/common/PageHeaderBar.vue';
import CalendarViewPreset from '@/components/presets/CalendarViewPreset.vue';
import RecordViewsPreset from '@/components/presets/RecordViewsPreset.vue';

const supabase = inject('supabase');
const reminders = ref([]);
const selectedReminders = ref([]);
const showAddDialog = ref(false);
const isEditMode = ref(false);
const viewMode = ref('cards');
const selectedCategories = ref([]);
const reminderCategories = ref([]);
const showAddCategoryDialog = ref(false);
const isEditCategoryMode = ref(false);
const loading = ref(false);

// 快速添加提醒表单
const quickForm = ref({
  title: '',
  notes: '',
  due_date: null,
  priority: 'medium',
  cycle_type: null,
  category: ''
});

const quickSubmitting = ref(false);

// 分页相关状态
const currentPage = ref(1);
const pageSize = ref(20); // 默认每页20条
const showPageSizeDialog = ref(false);
const tempPageSize = ref(20);

// 时间维度切换相关状态
const timeDimension = ref('month'); // 'month' | 'quarter' | 'year'
const currentDate = ref(new Date());

// 时间选择器相关状态
const showTimePicker = ref(false);
const tempSelectedDate = ref('');
const tempSelectedYear = ref(new Date().getFullYear());
const tempSelectedQuarter = ref(Math.floor(new Date().getMonth() / 3) + 1);

// 搜索和筛选相关
const searchKeyword = ref('');
const selectedPriorities = ref([]);
const dateRangeFilter = ref([]);
const statusFilter = ref('all'); // all, pending, completed, overdue
const showAdvancedFilters = ref(false);

// 日历视图相关
const selectedDate = ref(new Date());
const calendarView = ref('month');
const currentYear = ref(new Date().getFullYear());
const currentMonth = ref(new Date().getMonth());
const calendarRef = ref(null);

// 悬浮提示相关
const showTooltip = ref(false);
const tooltipDate = ref('');
const tooltipReminders = ref([]);
const tooltipStyle = ref({});
const tooltipTimer = ref(null);

// 拖拽排序相关
const isDragging = ref(false);
const dragOptions = {
  animation: 300,
  group: 'record-types',
  disabled: false,
  ghostClass: 'ghost'
};

const currentReminder = ref({
  id: null,
  title: '',
  due_date: '',
  priority: '中',
  notes: '',
  category: 'other',
  estimated_duration: 0,
  advance_notice: 0,
  is_completed: false,
  task_mode: 'date', // 新增：任务模式 ('date' | 'cycle')
  repeat_type: 'none',
  repeat_interval: 1,
  repeat_unit: 'days',
  repeat_end_type: 'never',
  repeat_count: 1,
  repeat_end_date: '',
  parent_reminder_id: null,
  next_cycle_date: null, // 新增：下次循环时间
  cycle_base_date: null // 新增：循环基准时间
});

const newCategory = ref({
  label: '',
  color: '#409EFF',
  icon: 'Bell',
  description: ''
});

// 预定义颜色
const predefinedCategoryColors = [
  '#409EFF', '#67C23A', '#E6A23C', '#F56C6C',
  '#909399', '#9C27B0', '#FF9800', '#4CAF50',
  '#2196F3', '#FF5722', '#795548', '#607D8B'
];

// 视图模式选项
const viewModeOptions = [
  { value: 'cards', label: '卡片视图', icon: 'Grid' },
  { value: 'timeline', label: '时间线视图', icon: 'Clock' },
  { value: 'table', label: '表格视图', icon: 'List' }
];

// 统计数据计算属性 - 基于时间维度过滤
const filteredRemindersByTime = computed(() => {
  const date = currentDate.value;
  return reminders.value.filter(reminder => {
    const reminderDate = new Date(reminder.due_date);

    switch (timeDimension.value) {
      case 'month':
        return reminderDate.getFullYear() === date.getFullYear() &&
               reminderDate.getMonth() === date.getMonth();
      case 'quarter':
        const reminderQuarter = Math.floor(reminderDate.getMonth() / 3);
        const currentQuarter = Math.floor(date.getMonth() / 3);
        return reminderDate.getFullYear() === date.getFullYear() &&
               reminderQuarter === currentQuarter;
      case 'year':
        return reminderDate.getFullYear() === date.getFullYear();
      default:
        return true;
    }
  });
});

const totalReminders = computed(() => filteredRemindersByTime.value.length);

const pendingReminders = computed(() =>
  filteredRemindersByTime.value.filter(r => !r.is_completed).length
);

const completedReminders = computed(() =>
  filteredRemindersByTime.value.filter(r => r.is_completed).length
);

const urgentReminders = computed(() =>
  filteredRemindersByTime.value.filter(r => !r.is_completed && isUrgent(r)).length
);

const overdueReminders = computed(() =>
  filteredRemindersByTime.value.filter(r => !r.is_completed && isOverdue(r)).length
);

const completionRate = computed(() => {
  const total = totalReminders.value;
  const completed = completedReminders.value;
  return total > 0 ? Math.round((completed / total) * 100) : 0;
});

// 时间维度相关计算属性
const currentPeriodTitle = computed(() => {
  const date = currentDate.value;
  switch (timeDimension.value) {
    case 'month':
      return `${date.getFullYear()}年${date.getMonth() + 1}月`;
    case 'quarter':
      const quarter = Math.floor(date.getMonth() / 3) + 1;
      return `${date.getFullYear()}年第${quarter}季度`;
    case 'year':
      return `${date.getFullYear()}年`;
    default:
      return '';
  }
});

const currentPeriodStatTitle = computed(() => {
  switch (timeDimension.value) {
    case 'month':
      return '本月提醒';
    case 'quarter':
      return '本季提醒';
    case 'year':
      return '本年提醒';
    default:
      return '当前提醒';
  }
});

const currentPeriodReminders = computed(() => {
  const date = currentDate.value;
  return reminders.value.filter(reminder => {
    const reminderDate = new Date(reminder.due_date);

    switch (timeDimension.value) {
      case 'month':
        return reminderDate.getFullYear() === date.getFullYear() &&
               reminderDate.getMonth() === date.getMonth();
      case 'quarter':
        const reminderQuarter = Math.floor(reminderDate.getMonth() / 3);
        const currentQuarter = Math.floor(date.getMonth() / 3);
        return reminderDate.getFullYear() === date.getFullYear() &&
               reminderQuarter === currentQuarter;
      case 'year':
        return reminderDate.getFullYear() === date.getFullYear();
      default:
        return true;
    }
  }).length;
});

// 将时间维度转换为日历视图模式
const calendarViewFromTimeDimension = computed(() => {
  switch (timeDimension.value) {
    case 'month':
      return 'month';
    case 'quarter':
      return 'quarter'; // 季度视图使用专门的季度视图显示
    case 'year':
      return 'year';
    default:
      return 'month';
  }
});

// 为 CalendarViewPreset 组件准备的映射
const reminderColorMapping = computed(() => {
  const mapping = {};
  reminderCategories.value.forEach(category => {
    mapping[category.value] = category.color;
  });
  return mapping;
});

const reminderLabelMapping = computed(() => {
  const mapping = {};
  reminderCategories.value.forEach(category => {
    mapping[category.value] = category.label;
  });
  return mapping;
});

// 快速添加相关计算属性
const canQuickAdd = computed(() => {
  return selectedCategories.value.length === 1;
});

const canQuickSubmit = computed(() => {
  return canQuickAdd.value && quickForm.value.title && quickForm.value.due_date;
});

// 计算属性
const isAllSelected = computed(() => {
  return reminders.value.length > 0 && selectedReminders.value.length === reminders.value.length;
});

const filteredReminders = computed(() => {
  let filtered = reminders.value;

  // 按分类筛选
  if (selectedCategories.value.length > 0) {
    filtered = filtered.filter(reminder =>
      selectedCategories.value.includes(reminder.category)
    );
  }

  // 关键词搜索
  if (searchKeyword.value.trim()) {
    const keyword = searchKeyword.value.trim().toLowerCase();
    filtered = filtered.filter(reminder =>
      reminder.title.toLowerCase().includes(keyword) ||
      (reminder.notes && reminder.notes.toLowerCase().includes(keyword))
    );
  }

  // 优先级筛选
  if (selectedPriorities.value.length > 0) {
    filtered = filtered.filter(reminder =>
      selectedPriorities.value.includes(reminder.priority)
    );
  }

  // 状态筛选
  if (statusFilter.value !== 'all') {
    switch (statusFilter.value) {
      case 'pending':
        filtered = filtered.filter(reminder => !reminder.is_completed);
        break;
      case 'completed':
        filtered = filtered.filter(reminder => reminder.is_completed);
        break;
      case 'overdue':
        filtered = filtered.filter(reminder => !reminder.is_completed && isOverdue(reminder));
        break;
      case 'urgent':
        filtered = filtered.filter(reminder => !reminder.is_completed && isUrgent(reminder));
        break;
    }
  }

  // 日期范围筛选
  if (dateRangeFilter.value && dateRangeFilter.value.length === 2) {
    const [startDate, endDate] = dateRangeFilter.value;
    filtered = filtered.filter(reminder => {
      const reminderDate = new Date(reminder.due_date);
      return reminderDate >= new Date(startDate) && reminderDate <= new Date(endDate);
    });
  }

  return filtered.sort((a, b) => {
    // 未完成的排在前面
    if (a.is_completed !== b.is_completed) {
      return a.is_completed ? 1 : -1;
    }
    // 按到期日期排序
    return new Date(a.due_date) - new Date(b.due_date);
  });
});

// 分页后的提醒事项（用于表格显示）
const paginatedReminders = computed(() => {
  const allRecords = filteredReminders.value;
  if (!allRecords.length) return [];

  const start = (currentPage.value - 1) * pageSize.value;
  const end = start + pageSize.value;
  return allRecords.slice(start, end);
});

// 总记录数
const totalRecords = computed(() => filteredReminders.value.length);

// 总页数
const totalPages = computed(() => Math.ceil(totalRecords.value / pageSize.value));

// 根据视图模式决定显示的记录
const displayRecords = computed(() => {
  // 所有视图都使用分页
  return paginatedReminders.value;
});

// 工具函数
const getWeekStart = (date) => {
  const d = new Date(date);
  const day = d.getDay();
  const diff = d.getDate() - day + (day === 0 ? -6 : 1); // 调整为周一开始
  return new Date(d.setDate(diff));
};

const isOverdue = (reminder) => {
  if (reminder.is_completed) return false;
  return new Date(reminder.due_date) < new Date();
};

const isUrgent = (reminder) => {
  if (reminder.is_completed) return false;
  const now = new Date();
  const dueDate = new Date(reminder.due_date);
  const diffHours = (dueDate - now) / (1000 * 60 * 60);
  return diffHours <= 24 && diffHours >= 0;
};

const getCategoryLabel = (categoryValue) => {
  const category = reminderCategories.value.find(c => c.value === categoryValue);
  return category ? category.label : '其他';
};

const getCategoryVariant = (categoryColor) => {
  // 根据颜色返回对应的变体
  const colorMap = {
    '#F56C6C': 'danger',
    '#E6A23C': 'warning',
    '#67C23A': 'success',
    '#409EFF': 'primary',
    '#9C27B0': 'info'
  };
  return colorMap[categoryColor] || 'info';
};

const getTagVariant = (color) => {
  return getCategoryVariant(color);
};

const getTagTextColor = (color, isActive) => {
  return isActive ? '#ffffff' : color;
};

const getTagBackground = (color, isActive) => {
  return isActive ? color : `${color}15`;
};

const getTagBorderColor = (color, isActive) => {
  return isActive ? color : `${color}30`;
};

const getAllTagBackground = (isActive) => {
  return isActive ? '#409EFF' : '#409EFF15';
};

const getAllTagColor = (isActive) => {
  return isActive ? '#ffffff' : '#409EFF';
};

const getAllTagBorderColor = (isActive) => {
  return isActive ? '#409EFF' : '#409EFF30';
};

// 新时间线相关方法
const groupedReminders = computed(() => {
  const groups = {};
  sortedReminders.value.forEach(reminder => {
    const date = reminder.due_date.split('T')[0]; // 只取日期部分
    if (!groups[date]) {
      groups[date] = [];
    }
    groups[date].push(reminder);
  });
  return groups;
});

const sortedReminders = computed(() => {
  return [...filteredReminders.value].sort((a, b) => {
    return new Date(a.due_date) - new Date(b.due_date);
  });
});

const getReminderDateRange = () => {
  if (filteredReminders.value.length === 0) return '';
  const dates = filteredReminders.value.map(r => new Date(r.due_date));
  const minDate = new Date(Math.min(...dates));
  const maxDate = new Date(Math.max(...dates));

  if (minDate.toDateString() === maxDate.toDateString()) {
    return minDate.toLocaleDateString('zh-CN');
  }

  return `${minDate.toLocaleDateString('zh-CN')} - ${maxDate.toLocaleDateString('zh-CN')}`;
};

const getActiveCategories = () => {
  const activeCategories = new Set(filteredReminders.value.map(r => r.category));
  return reminderCategories.value.filter(category => activeCategories.has(category.value));
};

const getCategoryCount = (categoryValue) => {
  return filteredReminders.value.filter(r => r.category === categoryValue).length;
};

const formatReminderGroupDate = (dateStr) => {
  const date = new Date(dateStr);
  const today = new Date();
  const yesterday = new Date(today);
  yesterday.setDate(yesterday.getDate() - 1);
  const tomorrow = new Date(today);
  tomorrow.setDate(tomorrow.getDate() + 1);

  if (date.toDateString() === today.toDateString()) {
    return '今天';
  } else if (date.toDateString() === yesterday.toDateString()) {
    return '昨天';
  } else if (date.toDateString() === tomorrow.toDateString()) {
    return '明天';
  } else {
    return date.toLocaleDateString('zh-CN', { month: 'long', day: 'numeric' });
  }
};

const formatReminderGroupDay = (dateStr) => {
  const date = new Date(dateStr);
  return date.toLocaleDateString('zh-CN', { weekday: 'long' });
};

const formatReminderTime = (dateStr) => {
  const date = new Date(dateStr);
  return date.toLocaleTimeString('zh-CN', {
    hour: '2-digit',
    minute: '2-digit',
    hour12: false
  });
};

const getCategoryColor = (categoryValue) => {
  const category = reminderCategories.value.find(c => c.value === categoryValue);
  return category ? category.color : '#909399';
};

const getReminderIcon = (reminder) => {
  if (reminder.is_completed) return 'Check';
  if (isOverdue(reminder)) return 'Warning';
  if (isUrgent(reminder)) return 'Bell';

  // 根据分类返回图标
  const iconMap = {
    'health': 'Monitor',
    'medication': 'Plus',
    'appointment': 'Calendar',
    'exercise': 'TrendCharts',
    'feeding': 'Document',
    'grooming': 'Star',
    'other': 'Document'
  };
  return iconMap[reminder.category] || 'Bell';
};

const viewReminderDetail = (reminder) => {
  // 这里可以添加查看详情的逻辑，暂时使用编辑功能
  editReminder(reminder);
};

// 时间维度切换函数
const cyclePeriodDimension = () => {
  const dimensions = ['month', 'quarter', 'year'];
  const currentIndex = dimensions.indexOf(timeDimension.value);
  const nextIndex = (currentIndex + 1) % dimensions.length;
  const nextDimension = dimensions[nextIndex];

  timeDimension.value = nextDimension;

  // 根据新的时间维度调整当前日期显示
  const now = new Date();
  switch (nextDimension) {
    case 'month':
      // 月视图：跳转到当前月
      currentDate.value = new Date(now.getFullYear(), now.getMonth(), 1);
      break;
    case 'quarter':
      // 季度视图：跳转到当前季度的第一个月，但使用年视图显示
      const currentQuarter = Math.floor(now.getMonth() / 3);
      const quarterStartMonth = currentQuarter * 3;
      currentDate.value = new Date(now.getFullYear(), quarterStartMonth, 1);
      break;
    case 'year':
      // 年视图：跳转到当前年
      currentDate.value = new Date(now.getFullYear(), 0, 1);
      break;
  }

  // 显示切换提示
  const dimensionNames = {
    month: '月',
    quarter: '季度',
    year: '年'
  };

  // 调试信息
  console.log('时间维度切换:', {
    dimension: nextDimension,
    currentDate: currentDate.value,
    totalReminders: totalReminders.value,
    currentPeriodReminders: currentPeriodReminders.value,
    calendarView: calendarViewFromTimeDimension.value
  });

  ElMessage({
    message: `已切换到${dimensionNames[nextDimension]}视图 (${currentPeriodReminders.value}条提醒)`,
    type: 'success',
    duration: 2000
  });
};

// 导航相关计算属性
const canNavigateToNext = computed(() => {
  const now = new Date();
  const current = currentDate.value;

  switch (timeDimension.value) {
    case 'month':
      return current.getFullYear() < now.getFullYear() ||
             (current.getFullYear() === now.getFullYear() && current.getMonth() < now.getMonth());
    case 'quarter':
      const currentQuarter = Math.floor(current.getMonth() / 3);
      const nowQuarter = Math.floor(now.getMonth() / 3);
      return current.getFullYear() < now.getFullYear() ||
             (current.getFullYear() === now.getFullYear() && currentQuarter < nowQuarter);
    case 'year':
      return current.getFullYear() < now.getFullYear();
    default:
      return false;
  }
});

// 时间导航方法
const navigateToPrevious = () => {
  const newDate = new Date(currentDate.value);

  switch (timeDimension.value) {
    case 'month':
      newDate.setMonth(newDate.getMonth() - 1);
      break;
    case 'quarter':
      newDate.setMonth(newDate.getMonth() - 3);
      break;
    case 'year':
      newDate.setFullYear(newDate.getFullYear() - 1);
      break;
  }

  currentDate.value = newDate;
  ElMessage({
    message: `已切换到${currentPeriodTitle.value}`,
    type: 'info',
    duration: 2000
  });
};

const navigateToNext = () => {
  const newDate = new Date(currentDate.value);

  switch (timeDimension.value) {
    case 'month':
      newDate.setMonth(newDate.getMonth() + 1);
      break;
    case 'quarter':
      newDate.setMonth(newDate.getMonth() + 3);
      break;
    case 'year':
      newDate.setFullYear(newDate.getFullYear() + 1);
      break;
  }

  currentDate.value = newDate;
  ElMessage({
    message: `已切换到${currentPeriodTitle.value}`,
    type: 'info',
    duration: 2000
  });
};

// 跳转到当前时期的方法
const jumpToCurrentPeriod = () => {
  const now = new Date();
  currentDate.value = now;

  // 显示跳转提示
  const dimensionNames = {
    month: '本月',
    quarter: '本季度',
    year: '本年'
  };

  ElMessage({
    message: `已跳转到${dimensionNames[timeDimension.value]}`,
    type: 'success',
    duration: 2000
  });
};

// 时间选择器相关方法
const showTimePickerDialog = () => {
  // 初始化临时选择的值
  const current = currentDate.value;

  if (timeDimension.value === 'month' || timeDimension.value === 'year') {
    tempSelectedDate.value = current.toISOString().split('T')[0];
  } else if (timeDimension.value === 'quarter') {
    tempSelectedYear.value = current.getFullYear();
    tempSelectedQuarter.value = Math.floor(current.getMonth() / 3) + 1;
  }

  showTimePicker.value = true;
};

const confirmTimeSelection = () => {
  let newDate;

  if (timeDimension.value === 'month' || timeDimension.value === 'year') {
    newDate = new Date(tempSelectedDate.value);
  } else if (timeDimension.value === 'quarter') {
    // 季度选择：设置为该季度的第一个月
    const quarterStartMonth = (tempSelectedQuarter.value - 1) * 3;
    newDate = new Date(tempSelectedYear.value, quarterStartMonth, 1);
  } else {
    newDate = new Date();
  }

  currentDate.value = newDate;
  showTimePicker.value = false;
  ElMessage({
    message: `已切换到${currentPeriodTitle.value}`,
    type: 'success',
    duration: 2000
  });
};

const getTimePickerTitle = () => {
  switch (timeDimension.value) {
    case 'month':
      return '选择月份';
    case 'quarter':
      return '选择季度';
    case 'year':
      return '选择年份';
    default:
      return '选择时间';
  }
};

const getYearOptions = () => {
  const currentYear = new Date().getFullYear();
  const years = [];
  for (let i = currentYear - 5; i <= currentYear + 2; i++) {
    years.push(i);
  }
  return years;
};

// 事件处理
const handleSelectionChange = (selection) => {
  selectedReminders.value = selection;
};

const selectReminder = (reminder) => {
  const index = selectedReminders.value.findIndex(r => r.id === reminder.id);
  if (index > -1) {
    selectedReminders.value.splice(index, 1);
  } else {
    selectedReminders.value.push(reminder);
  }
};

const handleCategoryFilter = (categoryValue) => {
  if (categoryValue === '') {
    selectedCategories.value = [];
    quickForm.value.category = '';
  } else {
    const index = selectedCategories.value.indexOf(categoryValue);
    if (index > -1) {
      selectedCategories.value.splice(index, 1);
      // 如果取消选择的是快速表单中的分类，清空快速表单分类
      if (quickForm.value.category === categoryValue) {
        quickForm.value.category = '';
      }
    } else {
      selectedCategories.value.push(categoryValue);
      // 如果只选择了一个分类，设置为快速表单的分类
      if (selectedCategories.value.length === 1) {
        quickForm.value.category = categoryValue;
      } else {
        // 如果选择了多个分类，清空快速表单分类
        quickForm.value.category = '';
      }
    }
  }
};

const handleViewModeChange = (newMode) => {
  viewMode.value = newMode;
};

// 筛选相关方法
const clearAllFilters = () => {
  searchKeyword.value = '';
  selectedCategories.value = [];
  selectedPriorities.value = [];
  dateRangeFilter.value = [];
  statusFilter.value = 'all';
};

const setTodayFilter = () => {
  const today = new Date().toISOString().split('T')[0];
  dateRangeFilter.value = [today, today];
};

const setThisWeekFilter = () => {
  const today = new Date();
  const weekStart = getWeekStart(today);
  const weekEnd = new Date(weekStart);
  weekEnd.setDate(weekEnd.getDate() + 6);

  dateRangeFilter.value = [
    weekStart.toISOString().split('T')[0],
    weekEnd.toISOString().split('T')[0]
  ];
};

const setThisMonthFilter = () => {
  const today = new Date();
  const monthStart = new Date(today.getFullYear(), today.getMonth(), 1);
  const monthEnd = new Date(today.getFullYear(), today.getMonth() + 1, 0);

  dateRangeFilter.value = [
    monthStart.toISOString().split('T')[0],
    monthEnd.toISOString().split('T')[0]
  ];
};

// 任务模式切换处理
const handleTaskModeChange = (mode) => {
  if (mode === 'date') {
    // 切换到日期模式，清除循环设置
    currentReminder.value.repeat_type = 'none';
    currentReminder.value.repeat_interval = 1;
    // 如果没有设置日期，设置为当前时间
    if (!currentReminder.value.due_date) {
      currentReminder.value.due_date = new Date().toISOString();
    }
  } else if (mode === 'cycle') {
    // 切换到循环模式，设置默认循环类型
    currentReminder.value.repeat_type = 'daily';
    currentReminder.value.repeat_interval = 1;
    // 如果没有设置日期，设置为当前时间
    if (!currentReminder.value.due_date) {
      currentReminder.value.due_date = new Date().toISOString();
    }
  }
};

// 重复设置相关方法
const handleRepeatTypeChange = (type) => {
  if (type === 'none') {
    currentReminder.value.repeat_interval = 1;
  } else if (type === 'daily') {
    currentReminder.value.repeat_interval = 1;
  } else if (type === 'weekly') {
    currentReminder.value.repeat_interval = 7;
  } else if (type === 'monthly') {
    currentReminder.value.repeat_interval = 30;
  } else if (type === 'yearly') {
    currentReminder.value.repeat_interval = 365;
  }
};

// 获取任务模式描述
// 简单的日期格式化函数
const formatDate = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  if (isNaN(date.getTime())) return dateStr;

  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  return `${month}/${day}`;
};

const getTaskModeDescription = (reminder) => {
  if (reminder.task_mode === 'cycle') {
    // 循环模式显示循环信息
    if (!reminder.repeat_type || reminder.repeat_type === 'none') {
      return '循环模式';
    }

    const typeMap = {
      'daily': '每日循环',
      'weekly': '每周循环',
      'monthly': '每月循环',
      'yearly': '每年循环',
      'custom': `每${reminder.repeat_interval || 1}天循环`
    };

    return typeMap[reminder.repeat_type] || '循环提醒';
  } else {
    // 日期模式显示日期
    return reminder.due_date ? formatDate(reminder.due_date) : '日期模式';
  }
};

// 获取循环描述（保持向后兼容）
const getRepeatDescription = (reminder) => {
  if (!reminder.repeat_type || reminder.repeat_type === 'none') {
    return null; // 不循环时返回 null，不显示
  }

  const typeMap = {
    'daily': '每日循环',
    'weekly': '每周循环',
    'monthly': '每月循环',
    'yearly': '每年循环',
    'custom': `每${reminder.repeat_interval || 1}天循环`
  };

  return typeMap[reminder.repeat_type] || '循环提醒';
};

// 创建重复提醒实例
const createRepeatInstances = async (parentReminder) => {
  const instances = [];
  const startDate = new Date(parentReminder.due_date);
  let currentDate = new Date(startDate);

  // 根据重复结束类型确定创建多少个实例
  let maxInstances = 10; // 默认最多创建10个实例

  if (currentReminder.value.repeat_end_type === 'count') {
    maxInstances = Math.min(currentReminder.value.repeat_count - 1, 50); // 减1因为主提醒已经存在
  } else if (currentReminder.value.repeat_end_type === 'date') {
    const endDate = new Date(currentReminder.value.repeat_end_date);
    maxInstances = Math.min(calculateInstancesUntilDate(startDate, endDate, parentReminder.repeat_type, parentReminder.repeat_interval), 50);
  }

  for (let i = 0; i < maxInstances; i++) {
    // 计算下一个日期
    currentDate = getNextRepeatDate(currentDate, parentReminder.repeat_type, parentReminder.repeat_interval);

    // 如果有结束日期限制，检查是否超出
    if (currentReminder.value.repeat_end_type === 'date') {
      const endDate = new Date(currentReminder.value.repeat_end_date);
      if (currentDate > endDate) break;
    }

    // 创建重复实例
    const instance = {
      ...parentReminder,
      id: undefined, // 让数据库生成新ID
      due_date: currentDate.toISOString(),
      parent_reminder_id: parentReminder.id,
      created_at: undefined,
      updated_at: undefined
    };

    instances.push(instance);
  }

  // 批量插入重复实例
  if (instances.length > 0) {
    const { error } = await supabase
      .from('reminders')
      .insert(instances);

    if (error) {
      console.error('创建重复实例失败:', error);
      ElMessage.warning('主提醒创建成功，但部分重复实例创建失败');
    }
  }
};

// 计算下一个重复日期
const getNextRepeatDate = (currentDate, repeatType, repeatInterval) => {
  const nextDate = new Date(currentDate);

  switch (repeatType) {
    case 'daily':
      nextDate.setDate(nextDate.getDate() + repeatInterval);
      break;
    case 'weekly':
      nextDate.setDate(nextDate.getDate() + (repeatInterval * 7));
      break;
    case 'monthly':
      nextDate.setMonth(nextDate.getMonth() + repeatInterval);
      break;
    case 'yearly':
      nextDate.setFullYear(nextDate.getFullYear() + repeatInterval);
      break;
    case 'custom':
      if (currentReminder.value.repeat_unit === 'days') {
        nextDate.setDate(nextDate.getDate() + repeatInterval);
      } else if (currentReminder.value.repeat_unit === 'weeks') {
        nextDate.setDate(nextDate.getDate() + (repeatInterval * 7));
      } else if (currentReminder.value.repeat_unit === 'months') {
        nextDate.setMonth(nextDate.getMonth() + repeatInterval);
      }
      break;
  }

  return nextDate;
};

// 计算到指定日期的实例数量
const calculateInstancesUntilDate = (startDate, endDate, repeatType, repeatInterval) => {
  let count = 0;
  let currentDate = new Date(startDate);

  while (currentDate <= endDate && count < 50) { // 最多50个实例
    currentDate = getNextRepeatDate(currentDate, repeatType, repeatInterval);
    if (currentDate <= endDate) {
      count++;
    }
  }

  return count;
};

// 检查并重置循环任务
const checkAndResetCycleTasks = async () => {
  const now = new Date();
  const tasksToReset = [];

  reminders.value.forEach(reminder => {
    if (reminder.task_mode === 'cycle' &&
        reminder.is_completed &&
        reminder.next_cycle_date &&
        new Date(reminder.next_cycle_date) <= now) {
      tasksToReset.push(reminder);
    }
  });

  if (tasksToReset.length === 0) return;

  try {
    for (const task of tasksToReset) {
      const nextCycleDate = calculateNextCycleDate(task);

      const { error } = await supabase
        .from('reminders')
        .update({
          is_completed: false,
          next_cycle_date: nextCycleDate.toISOString(),
          updated_at: now.toISOString()
        })
        .eq('id', task.id);

      if (error) {
        console.error('重置循环任务失败:', error);
      } else {
        console.log(`循环任务已重置: ${task.title}`);
      }
    }

    // 重新加载数据
    await fetchReminders();
  } catch (error) {
    console.error('批量重置循环任务失败:', error);
  }
};

// 计算下次循环日期
const calculateNextCycleDate = (task) => {
  const currentDate = new Date(task.next_cycle_date || task.due_date);

  switch (task.repeat_type) {
    case 'daily':
      currentDate.setDate(currentDate.getDate() + (task.repeat_interval || 1));
      break;
    case 'weekly':
      currentDate.setDate(currentDate.getDate() + (task.repeat_interval || 1) * 7);
      break;
    case 'monthly':
      currentDate.setMonth(currentDate.getMonth() + (task.repeat_interval || 1));
      break;
    case 'yearly':
      currentDate.setFullYear(currentDate.getFullYear() + (task.repeat_interval || 1));
      break;
    case 'custom':
      currentDate.setDate(currentDate.getDate() + (task.repeat_interval || 1));
      break;
    default:
      currentDate.setDate(currentDate.getDate() + 1);
  }

  return currentDate;
};

// 日历视图相关方法
const yearOptions = computed(() => {
  const currentYear = new Date().getFullYear();
  const years = [];
  for (let i = currentYear - 5; i <= currentYear + 5; i++) {
    years.push(i);
  }
  return years;
});

const monthOptions = computed(() => {
  return [
    '1月', '2月', '3月', '4月', '5月', '6月',
    '7月', '8月', '9月', '10月', '11月', '12月'
  ];
});

const formatCurrentDate = (date) => {
  if (!date) return '';
  return new Date(date).toLocaleDateString('zh-CN', {
    year: 'numeric',
    month: 'long'
  });
};

const formatTooltipDate = (dateStr) => {
  if (!dateStr) return '';
  return new Date(dateStr).toLocaleDateString('zh-CN', {
    year: 'numeric',
    month: 'long',
    day: 'numeric'
  });
};

const getRemindersForDate = (dateStr) => {
  if (!dateStr) return [];
  const targetDate = new Date(dateStr).toDateString();
  return reminders.value.filter(reminder => {
    const reminderDate = new Date(reminder.due_date).toDateString();
    return reminderDate === targetDate;
  });
};

const getReminderCategoryClass = (record) => {
  const category = record.category || record.record_type;
  const categoryObj = reminderCategories.value.find(c => c.value === category);
  if (!categoryObj) return 'reminder-dot-default';

  const colorMap = {
    '#F56C6C': 'reminder-dot-danger',
    '#E6A23C': 'reminder-dot-warning',
    '#67C23A': 'reminder-dot-success',
    '#409EFF': 'reminder-dot-primary',
    '#9C27B0': 'reminder-dot-info'
  };

  return colorMap[categoryObj.color] || 'reminder-dot-default';
};

// CalendarViewPreset 组件需要的方法
const getReminderCategoryTag = (record) => {
  const category = record.category || record.record_type;
  const categoryObj = reminderCategories.value.find(c => c.value === category);
  if (!categoryObj) return 'info';

  const tagMap = {
    '#F56C6C': 'danger',
    '#E6A23C': 'warning',
    '#67C23A': 'success',
    '#409EFF': 'primary',
    '#9C27B0': 'info'
  };

  return tagMap[categoryObj.color] || 'info';
};

const getReminderCategoryLabel = (record) => {
  const category = record.category || record.record_type;
  const categoryObj = reminderCategories.value.find(c => c.value === category);
  return categoryObj ? categoryObj.label : '未分类';
};

const truncateReminderDescription = (reminder) => {
  const desc = reminder.title || reminder.notes || '';
  if (!desc) return '无描述';
  return desc.length > 20 ? desc.substring(0, 20) + '...' : desc;
};

// 日历事件处理方法
const handleCalendarDateClick = (data) => {
  selectedDate.value = new Date(data.date);
  // 可以在这里添加筛选当日提醒的逻辑
  if (data.records && data.records.length > 0) {
    console.log('当日提醒:', data.records);
  }
};

// 处理日历日期双击事件 - 新建提醒
const handleCalendarDateDoubleClick = (dateInfo) => {
  if (!currentPetId.value) {
    ElMessage.warning('请先选择一个宠物');
    return;
  }

  // 重置当前提醒并预设截止日期
  resetCurrentReminder();

  // 设置截止日期为双击的日期，时间设为当天的18:00
  const targetDate = new Date(dateInfo.date);
  targetDate.setHours(18, 0, 0, 0);
  currentReminder.value.due_date = targetDate;

  // 打开新建对话框
  isEditMode.value = false;
  showAddDialog.value = true;
};

const handleCalendarViewChange = (newView) => {
  console.log('日历视图切换:', newView);
};

const handleCalendarDateChange = (newDate) => {
  selectedDate.value = newDate;
  // 同步导航组件的当前日期
  currentDate.value = newDate;
};

// 处理悬浮面板中的提醒点击事件
const handleReminderClick = (reminder) => {
  // 滚动到对应提醒的位置
  nextTick(() => {
    // 首先确保提醒在当前筛选结果中可见
    // 根据提醒的截止日期进行筛选
    const reminderDate = new Date(reminder.due_date);
    selectedDate.value = reminderDate;

    // 等待DOM更新后再滚动
    setTimeout(() => {
      const reminderElement = document.querySelector(`[data-reminder-id="${reminder.id}"]`);
      if (reminderElement) {
        reminderElement.scrollIntoView({ behavior: 'smooth', block: 'center' });
        // 添加高亮效果
        reminderElement.classList.add('highlight-reminder');
        setTimeout(() => {
          reminderElement.classList.remove('highlight-reminder');
        }, 2000);
      } else {
        // 如果找不到具体提醒元素，滚动到提醒区域
        const remindersSection = document.querySelector('.reminders-section');
        if (remindersSection) {
          remindersSection.scrollIntoView({ behavior: 'smooth' });
        }
      }
    }, 100);
  });
};

// 处理悬浮面板中的提醒双击编辑事件
const handleReminderEdit = (reminder) => {
  editReminder(reminder);
};

// 时间线视图相关方法

const getTimelineType = (reminder) => {
  if (reminder.is_completed) return 'success';
  if (isOverdue(reminder)) return 'danger';
  if (isUrgent(reminder)) return 'warning';
  return 'primary';
};

const getTimelineColor = (reminder) => {
  if (reminder.is_completed) return '#67C23A';
  if (isOverdue(reminder)) return '#F56C6C';
  if (isUrgent(reminder)) return '#E6A23C';
  return '#409EFF';
};

// 表格视图相关方法
const handleTableSelectionChange = (selection) => {
  selectedReminders.value = selection;
};

const getTableRowClassName = ({ row }) => {
  const classes = [];
  if (row.is_completed) classes.push('completed-row');
  if (isOverdue(row)) classes.push('overdue-row');
  if (isUrgent(row)) classes.push('urgent-row');
  return classes.join(' ');
};

const isSelectedDate = (dateStr) => {
  if (!dateStr || !selectedDate.value) return false;
  const targetDate = new Date(dateStr).toDateString();
  const currentDate = new Date(selectedDate.value).toDateString();
  return targetDate === currentDate;
};

const handleDateClick = (dateStr) => {
  selectedDate.value = new Date(dateStr);
  const remindersForDate = getRemindersForDate(dateStr);
  if (remindersForDate.length > 0) {
    // 可以在这里添加显示当日提醒的逻辑
    console.log('当日提醒:', remindersForDate);
  }
};

const handleDateHover = (dateStr, event) => {
  const remindersForDate = getRemindersForDate(dateStr);
  if (remindersForDate.length === 0) return;

  tooltipDate.value = dateStr;
  tooltipReminders.value = remindersForDate;

  // 计算提示框位置
  const rect = event.target.getBoundingClientRect();
  tooltipStyle.value = {
    position: 'fixed',
    left: `${rect.left + rect.width / 2}px`,
    top: `${rect.top - 10}px`,
    transform: 'translateX(-50%) translateY(-100%)',
    zIndex: 9999
  };

  showTooltip.value = true;
};

const handleDateLeave = () => {
  showTooltip.value = false;
  tooltipReminders.value = [];
};

const previousPeriod = () => {
  const newDate = new Date(selectedDate.value);
  newDate.setMonth(newDate.getMonth() - 1);
  selectedDate.value = newDate;
  currentYear.value = newDate.getFullYear();
  currentMonth.value = newDate.getMonth();
};

const nextPeriod = () => {
  const newDate = new Date(selectedDate.value);
  newDate.setMonth(newDate.getMonth() + 1);
  selectedDate.value = newDate;
  currentYear.value = newDate.getFullYear();
  currentMonth.value = newDate.getMonth();
};

const goToToday = () => {
  const today = new Date();
  selectedDate.value = today;
  currentYear.value = today.getFullYear();
  currentMonth.value = today.getMonth();
};

const handleYearChange = (year) => {
  const newDate = new Date(selectedDate.value);
  newDate.setFullYear(year);
  selectedDate.value = newDate;
};

const handleMonthChange = (month) => {
  const newDate = new Date(selectedDate.value);
  newDate.setMonth(month);
  selectedDate.value = newDate;
};

const truncateDescription = (text) => {
  if (!text) return '';
  return text.length > 20 ? text.substring(0, 20) + '...' : text;
};

// 数据加载方法
const loadReminderCategories = async () => {
  try {
    const { data, error } = await supabase
      .from('reminder_categories')
      .select('*')
      .order('sort_order', { ascending: true });

    if (error) throw error;
    reminderCategories.value = data || [];
  } catch (error) {
    console.error('加载分类失败:', error);
    ElMessage.error('加载分类失败');
  }
};

const batchCompleteReminders = async () => {
  if (selectedReminders.value.length === 0) return;

  try {
    const ids = selectedReminders.value.map(r => r.id);
    const { error } = await supabase
      .from('reminders')
      .update({ is_completed: true })
      .in('id', ids);

    if (error) throw error;

    // 局部更新完成状态
    ids.forEach(id => {
      const reminder = reminders.value.find(r => r.id === id);
      if (reminder) {
        reminder.is_completed = true;
      }
    });

    ElMessage.success(`成功完成 ${selectedReminders.value.length} 个提醒！`);
    selectedReminders.value = [];
  } catch (error) {
    console.error('批量完成提醒失败:', error.message);
    ElMessage.error('批量完成提醒失败: ' + error.message);
  }
};

// 处理分类保存
const handleCategorySave = async (formData) => {
  if (!formData.label) {
    ElMessage.error('请输入分类名称');
    return;
  }

  try {
    if (isEditCategoryMode.value) {
      // 编辑模式
      const { error } = await supabase
        .from('reminder_categories')
        .update({
          label: formData.label,
          color: formData.color,
          icon: formData.icon || 'Bell',
          description: formData.description
        })
        .eq('value', newCategory.value.value);

      if (error) throw error;
      ElMessage.success('分类更新成功！');
    } else {
      // 新增模式 - 获取当前最大的sort_order
      const { data: maxOrderData } = await supabase
        .from('reminder_categories')
        .select('sort_order')
        .order('sort_order', { ascending: false })
        .limit(1);

      const nextSortOrder = maxOrderData && maxOrderData.length > 0
        ? (maxOrderData[0].sort_order || 0) + 1
        : 1;

      const categoryData = {
        value: formData.label.toLowerCase().replace(/\s+/g, '_'),
        label: formData.label,
        color: formData.color,
        icon: formData.icon || 'Bell',
        description: formData.description,
        is_system: false,
        sort_order: nextSortOrder
      };

      const { error } = await supabase
        .from('reminder_categories')
        .insert(categoryData);

      if (error) throw error;
      ElMessage.success('分类添加成功！');
    }

    showAddCategoryDialog.value = false;
    isEditCategoryMode.value = false;
    resetCategoryDialog();
    loadReminderCategories();
  } catch (error) {
    console.error('保存分类失败:', error.message);
    ElMessage.error('保存分类失败: ' + error.message);
  }
};

// 处理分类取消
const handleCategoryCancel = () => {
  showAddCategoryDialog.value = false;
  resetCategoryDialog();
};

// 编辑分类
const editCategory = (category) => {
  newCategory.value = {
    label: category.label,
    color: category.color,
    icon: category.icon || 'Bell',
    description: category.description || '',
    value: category.value // 保留原始value用于更新
  };
  isEditCategoryMode.value = true;
  showAddCategoryDialog.value = true;
};

// 删除分类
const deleteCategory = async (categoryValue) => {
  try {
    await ElMessageBox.confirm('确定要删除这个分类吗？', '提示', {
      confirmButtonText: '确定',
      cancelButtonText: '取消',
      type: 'warning',
    });

    const { error } = await supabase
      .from('reminder_categories')
      .delete()
      .eq('value', categoryValue);

    if (error) throw error;

    ElMessage.success('分类删除成功！');

    // 如果当前选中的分类被删除，清除选择
    if (selectedCategories.value.includes(categoryValue)) {
      selectedCategories.value = selectedCategories.value.filter(val => val !== categoryValue);
    }

    loadReminderCategories();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除分类失败:', error.message);
      ElMessage.error('删除分类失败: ' + error.message);
    }
  }
};

// 颜色选择相关方法
// 选择预设颜色
const selectPresetCategoryColor = (color) => {
  newCategory.value.color = color;
};

// 处理颜色选择器变化
const handleCategoryColorPickerChange = (color) => {
  if (color) {
    newCategory.value.color = color;
  }
};

// 获取颜色名称（用于提示）
const getCategoryColorName = (color) => {
  const colorNames = {
    '#409EFF': '蓝色',
    '#67C23A': '绿色',
    '#E6A23C': '橙色',
    '#F56C6C': '红色',
    '#909399': '灰色',
    '#9C27B0': '紫色',
    '#FF9800': '琥珀色',
    '#4CAF50': '青绿色',
    '#2196F3': '天蓝色',
    '#FF5722': '深橙色',
    '#795548': '棕色',
    '#607D8B': '蓝灰色'
  };
  return colorNames[color] || '自定义颜色';
};

// 取消对话框
const cancelCategoryDialog = () => {
  showAddCategoryDialog.value = false;
  resetCategoryDialog();
};

// 重置分类对话框
const resetCategoryDialog = () => {
  isEditCategoryMode.value = false;
  newCategory.value = {
    label: '',
    color: '#409EFF',
    icon: 'Bell',
    description: ''
  };
};

const batchDeleteReminders = async () => {
  if (selectedReminders.value.length === 0) return;
  
  try {
    await ElMessageBox.confirm(`确定要删除选中的 ${selectedReminders.value.length} 个提醒吗？`, '批量删除', {
      confirmButtonText: '确定',
      cancelButtonText: '取消',
      type: 'warning',
    });
    
    const ids = selectedReminders.value.map(r => r.id);
    const { error } = await supabase
      .from('reminders')
      .delete()
      .in('id', ids);
    
    if (error) throw error;

    // 局部删除数据
    ids.forEach(id => {
      removeReminderFromList(id);
    });

    ElMessage.success(`成功删除 ${selectedReminders.value.length} 个提醒！`);
    selectedReminders.value = [];
  } catch (error) {
    if (error !== 'cancel') {
      console.error('批量删除提醒失败:', error.message);
      ElMessage.error('批量删除提醒失败: ' + error.message);
    }
  }
};

const formatDisplayDate = (dateTimeStr) => {
  if (!dateTimeStr) return '';
  const date = new Date(dateTimeStr);
  const now = new Date();
  const diffTime = date - now;
  const diffDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24));
  
  if (diffDays === 0) {
    return '今天 ' + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  } else if (diffDays === 1) {
    return '明天 ' + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  } else if (diffDays === -1) {
    return '昨天 ' + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  } else if (diffDays > 0 && diffDays <= 7) {
    return `${diffDays}天后 ` + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  } else if (diffDays < 0 && diffDays >= -7) {
    return `${Math.abs(diffDays)}天前 ` + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  } else {
    return date.toLocaleDateString('zh-CN') + ' ' + date.toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' });
  }
};

const formatFullDateTime = (dateTimeStr) => {
  if (!dateTimeStr) return '';
  return new Date(dateTimeStr).toLocaleString('zh-CN');
};

const currentPetId = ref(localStorage.getItem('currentPetId'));

const formatDateForDisplay = (dateTimeStr) => {
  if (!dateTimeStr) return '';
  return new Date(dateTimeStr).toLocaleString();
};

const formatDateForInput = (dateTimeStr) => {
  if (!dateTimeStr) return null;
  // 确保返回正确的ISO字符串格式给日期选择器
  return new Date(dateTimeStr).toISOString();
};

const fetchReminders = async () => {
  if (!currentPetId.value) {
    reminders.value = [];
    return;
  }

  loading.value = true;
  const startTime = Date.now();

  try {
    const { data, error } = await supabase
      .from('reminders')
      .select('*')
      .eq('pet_id', currentPetId.value)
      .order('due_date', { ascending: true });
    if (error) throw error;
    reminders.value = data.map(r => ({
        ...r,
        // due_date for display is handled in template or computed if needed
      }));

    // 确保最小加载时间，避免闪烁
    const elapsedTime = Date.now() - startTime;
    const minLoadingTime = 500; // 最小加载时间500ms

    if (elapsedTime < minLoadingTime) {
      await new Promise(resolve => setTimeout(resolve, minLoadingTime - elapsedTime));
    }
  } catch (error) {
    console.error('获取提醒事项失败:', error.message);
    ElMessage.error('获取提醒事项失败: ' + error.message);
    reminders.value = [];
  } finally {
    loading.value = false;
  }
};

const priorityTagType = (priority) => {
  if (priority === '高') return 'danger';
  if (priority === '中') return 'warning';
  return 'info'; // 低
};

const openAddDialog = () => {
  resetCurrentReminder();
  isEditMode.value = false;
  showAddDialog.value = true;
};

// 快速添加提醒方法
const submitQuickReminder = async () => {
  if (!canQuickSubmit.value || !currentPetId.value) {
    ElMessage.error('请填写完整信息并选择分类');
    return;
  }

  try {
    quickSubmitting.value = true;

    // 获取当前用户
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      throw new Error('用户未登录');
    }

    // 获取选中的分类
    const selectedCategory = selectedCategories.value[0];

    const reminderData = {
      user_id: user.id,
      pet_id: currentPetId.value,
      title: quickForm.value.title,
      notes: quickForm.value.notes || '',
      due_date: quickForm.value.due_date.toISOString(),
      priority: quickForm.value.priority,
      task_mode: quickForm.value.cycle_type ? 'cycle' : 'date',
      category: selectedCategory,
      is_completed: false,
      repeat_type: quickForm.value.cycle_type || 'none',
      repeat_interval: 1,
      parent_reminder_id: null,
      next_cycle_date: quickForm.value.cycle_type ? quickForm.value.due_date.toISOString() : null,
      cycle_base_date: quickForm.value.cycle_type ? quickForm.value.due_date.toISOString() : null
    };

    const { data, error } = await supabase
      .from('reminders')
      .insert([reminderData])
      .select();

    if (error) throw error;

    // 局部更新数据而不是重新获取所有数据
    if (data && data.length > 0) {
      reminders.value.unshift(data[0]);
    }

    ElMessage.success('快速添加成功');

    // 重置快速表单
    quickForm.value = {
      title: '',
      notes: '',
      due_date: null,
      priority: 'medium',
      cycle_type: null,
      category: selectedCategory // 保持分类选择
    };

  } catch (error) {
    console.error('快速添加失败:', error);
    ElMessage.error('快速添加失败: ' + (error.message || error));
  } finally {
    quickSubmitting.value = false;
  }
};

const saveReminder = async () => {
  if (!currentPetId.value) {
    ElMessage.error('请先选择一个宠物');
    return;
  }
  if (!currentReminder.value.title) {
    ElMessage.error('请输入提醒标题');
    return;
  }

  const reminderData = {
    title: currentReminder.value.title,
    notes: currentReminder.value.notes || null,
    due_date: currentReminder.value.due_date || null,
    priority: currentReminder.value.priority || '中',
    category: currentReminder.value.category || 'other',
    is_completed: currentReminder.value.is_completed || false,
    task_mode: currentReminder.value.task_mode || 'date',
    repeat_type: currentReminder.value.repeat_type || 'none',
    repeat_interval: currentReminder.value.repeat_interval || 1,
    parent_reminder_id: currentReminder.value.parent_reminder_id || null,
    next_cycle_date: currentReminder.value.task_mode === 'cycle' ? currentReminder.value.due_date : null,
    cycle_base_date: currentReminder.value.task_mode === 'cycle' ? currentReminder.value.due_date : null,
    pet_id: currentPetId.value
  };
  // Remove id if it's null (for insert)
  if (reminderData.id === null) {
    delete reminderData.id;
  }

  try {
    if (isEditMode.value) {
      const { data: updatedReminder, error } = await supabase
        .from('reminders')
        .update(reminderData)
        .eq('id', currentReminder.value.id)
        .select()
        .single();
      if (error) throw error;

      // 局部更新数据
      updateExistingReminder(updatedReminder);
      ElMessage.success('提醒更新成功！');
    } else {
      // 保存主提醒
      const { data: insertedReminder, error } = await supabase
        .from('reminders')
        .insert(reminderData)
        .select()
        .single();

      if (error) throw error;

      // 局部添加新数据
      insertNewReminder(insertedReminder);

      // 如果是重复提醒，创建后续的重复实例
      if (reminderData.repeat_type !== 'none') {
        await createRepeatInstances(insertedReminder);
        // 重复提醒创建后需要重新获取数据
        fetchReminders();
      }

      ElMessage.success('提醒添加成功！');
    }
    showAddDialog.value = false;
  } catch (error) {
    console.error('保存提醒失败:', error.message);
    ElMessage.error('保存提醒失败: ' + error.message);
  }
};

// 局部更新现有提醒
const updateExistingReminder = (updatedReminder) => {
  const index = reminders.value.findIndex(r => r.id === updatedReminder.id);
  if (index !== -1) {
    reminders.value[index] = updatedReminder;
  }
};

// 局部插入新提醒
const insertNewReminder = (newReminder) => {
  reminders.value.unshift(newReminder); // 添加到列表开头
  // 按截止日期重新排序
  reminders.value.sort((a, b) => new Date(a.due_date) - new Date(b.due_date));
};

// 局部删除提醒
const removeReminderFromList = (reminderId) => {
  const index = reminders.value.findIndex(r => r.id === reminderId);
  if (index !== -1) {
    reminders.value.splice(index, 1);
  }
};

const editReminder = (reminder) => {
  isEditMode.value = true;
  currentReminder.value = {
      ...reminder,
      due_date: formatDateForInput(reminder.due_date) // Ensure date picker gets correct format
    };
  showAddDialog.value = true;
};

const deleteReminder = async (id) => {
  try {
    await ElMessageBox.confirm('确定要删除此提醒吗？', '提示', {
      confirmButtonText: '确定',
      cancelButtonText: '取消',
      type: 'warning',
    });
    const { error } = await supabase
      .from('reminders')
      .delete()
      .eq('id', id);
    if (error) throw error;

    // 局部删除数据
    removeReminderFromList(id);
    ElMessage.success('提醒删除成功！');
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除提醒失败:', error.message);
      ElMessage.error('删除提醒失败: ' + error.message);
    }
  }
};

// 适配器方法：处理来自 RecordViewsPreset 组件的删除事件
const handleDeleteReminder = async (reminder) => {
  await deleteReminder(reminder.id);
};

const toggleReminderStatus = async (reminder) => {
  try {
    const newStatus = !reminder.is_completed;
    const { error } = await supabase
      .from('reminders')
      .update({ is_completed: newStatus })
      .eq('id', reminder.id);
    if (error) throw error;
    
    // 更新本地数据
    reminder.is_completed = newStatus;
    ElMessage.success(`提醒状态已更新为: ${newStatus ? '已完成' : '未完成'}`);
    
    // 触发首页数据刷新
    window.dispatchEvent(new CustomEvent('reminderStatusChanged'));
  } catch (error) {
    console.error('更新提醒状态失败:', error.message);
    ElMessage.error('更新提醒状态失败: ' + error.message);
  }
};

const resetCurrentReminder = () => {
  isEditMode.value = false;
  const now = new Date().toISOString();
  currentReminder.value = {
    id: null,
    title: '',
    due_date: now,
    priority: '中',
    notes: '',
    category: 'other',
    is_completed: false,
    task_mode: 'date', // 默认为日期模式
    repeat_type: 'none',
    repeat_interval: 1,
    parent_reminder_id: null,
    next_cycle_date: null,
    cycle_base_date: null
  };
};

// 拖拽事件处理
const onDragStart = () => {
  isDragging.value = true;
};

const onDragEnd = async (evt) => {
  isDragging.value = false;

  // 如果位置没有改变，不需要更新数据库
  if (evt.oldIndex === evt.newIndex) {
    return;
  }

  try {
    // 获取当前用户ID
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      ElMessage.error('用户未登录');
      return;
    }

    // 更新所有分类的排序
    const updates = reminderCategories.value.map((category, index) => ({
      id: category.id,
      sort_order: index + 1
    }));

    // 批量更新数据库
    for (const update of updates) {
      const { error } = await supabase
        .from('reminder_categories')
        .update({ sort_order: update.sort_order })
        .eq('id', update.id);

      if (error) throw error;
    }

    ElMessage.success('分类排序已保存');
  } catch (error) {
    console.error('保存分类排序失败:', error.message);
    ElMessage.error('保存分类排序失败: ' + error.message);
    // 重新获取数据以恢复原始顺序
    await loadReminderCategories();
  }
};

const handleCurrentPetChanged = (event) => {
  currentPetId.value = event.detail.petId;
  fetchReminders();
};

// 分页相关方法
const handlePageChange = (page) => {
  currentPage.value = page;
};

const handlePageSizeChange = (size) => {
  pageSize.value = size;
  currentPage.value = 1; // 重置到第一页
};

const showPageSizeSettings = () => {
  tempPageSize.value = pageSize.value; // 初始化临时值
  showPageSizeDialog.value = true;
};

const updatePageSize = (newSize) => {
  if (newSize >= 5 && newSize <= 50) {
    pageSize.value = newSize;
    currentPage.value = 1; // 重置到第一页
    showPageSizeDialog.value = false;
    showMessage(`已设置每页显示 ${newSize} 条记录`, 'success');
  } else {
    showMessage('每页显示条数必须在5-50之间', 'warning');
  }
};

// 显示消息提示
const showMessage = (message, type = 'info') => {
  ElMessage({
    message,
    type,
    duration: 2000
  });
};

// 定时器变量
let cycleCheckInterval = null;

onMounted(() => {
  // 使用 nextTick 确保组件完全挂载后再执行异步操作
  nextTick(async () => {
    try {
      await fetchReminders();
      await loadReminderCategories();

      // 检查并重置循环任务
      await checkAndResetCycleTasks();

      // 设置定期检查循环任务（每小时检查一次）
      cycleCheckInterval = setInterval(checkAndResetCycleTasks, 60 * 60 * 1000);

      // 初始化快速表单的默认日期为今天
      const today = new Date();
      today.setHours(12, 0, 0, 0); // 设置默认时间为中午12点
      quickForm.value.due_date = today;

      window.addEventListener('currentPetChanged', handleCurrentPetChanged, { passive: true });
    } catch (error) {
      console.error('提醒页面初始化失败:', error);
    }
  });
});

// 组件卸载时清除定时器
onUnmounted(() => {
  if (cycleCheckInterval) {
    clearInterval(cycleCheckInterval);
  }
});

import { onBeforeUnmount } from 'vue';
onBeforeUnmount(() => {
  window.removeEventListener('currentPetChanged', handleCurrentPetChanged);
});

</script>

<style scoped>
/* 引入类型管理对话框样式 */
@import '@/styles/type-management-dialog.css';
.reminders-view {
  padding: 20px;
  background: #f8f9fa;
  min-height: 100vh;
}

.no-pet-selected {
  display: flex;
  justify-content: center;
  align-items: center;
  height: 400px;
}

/* 页面头部样式现在由 PageHeaderBar 预设组件提供 */

.add-icon {
  font-size: 16px;
}

.btn-text {
  font-size: 14px;
}

/* 统计面板样式已移至预设样式系统 (stats-card-presets.css) */
.stats-section {
  margin-bottom: 24px;
}

/* 统计卡片网格布局 */
.stats-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
  gap: 20px;
  margin-bottom: 24px;
}

/* 统计卡片样式 */
.stat-card {
  border-radius: 12px;
  border: 1px solid #e4e7ed;
  transition: all 0.3s ease;
  overflow: hidden;
}

.stat-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 25px rgba(0, 0, 0, 0.1);
}

.stat-content {
  display: flex;
  align-items: center;
  padding: 20px;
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
  flex-shrink: 0;
}

.stat-info {
  flex: 1;
  min-width: 0;
}

.stat-label {
  font-size: 14px;
  color: #606266;
  margin-bottom: 8px;
  font-weight: 500;
}

.stat-value {
  font-size: 28px;
  font-weight: 600;
  color: #303133;
  line-height: 1;
  margin-bottom: 4px;
}

.stat-date {
  font-size: 12px;
  color: #909399;
}

/* 统计卡片主题色 */
.stat-card.total-reminders .stat-icon {
  background: linear-gradient(135deg, #409eff 0%, #66b1ff 100%);
}

.stat-card.pending-reminders .stat-icon {
  background: linear-gradient(135deg, #e6a23c 0%, #f0c78a 100%);
}

.stat-card.completed-reminders .stat-icon {
  background: linear-gradient(135deg, #67c23a 0%, #95d475 100%);
}

.stat-card.time-dimension-switch .stat-icon {
  background: linear-gradient(135deg, #909399 0%, #c0c4cc 100%);
  position: relative;
}

/* 可点击统计卡片样式 */
.clickable-stat-card {
  cursor: pointer;
  transition: all 0.3s ease;
}

.clickable-stat-card:hover {
  transform: translateY(-4px);
  box-shadow: 0 12px 30px rgba(0, 0, 0, 0.15);
}

.clickable-stat-card:active {
  transform: translateY(-2px);
  box-shadow: 0 8px 20px rgba(0, 0, 0, 0.12);
}

/* 循环指示器样式 */
.cycle-indicator {
  position: absolute;
  top: -2px;
  right: -2px;
  width: 16px;
  height: 16px;
  background: rgba(255, 255, 255, 0.9);
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 10px;
  color: #409eff;
  opacity: 0;
  transition: all 0.3s ease;
  transform: scale(0.8);
}

.clickable-stat-card:hover .cycle-indicator {
  opacity: 1;
  transform: scale(1);
}

/* 骨架屏样式 */
.stat-skeleton {
  padding: 4px 0;
}

.records-skeleton {
  background: white;
  border-radius: 12px;
  padding: 20px;
  border: 1px solid #e4e7ed;
}

.skeleton-records-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 20px;
  padding-bottom: 16px;
  border-bottom: 1px solid #f0f0f0;
}

.skeleton-record-row {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 16px 0;
  border-bottom: 1px solid #f8f9fa;
}

.skeleton-record-row:last-child {
  border-bottom: none;
}









/* 筛选区域 */
.filter-section {
  margin-bottom: 24px;
}

/* 快速添加区域 */
.quick-add-section {
  margin-top: 20px;
  padding-top: 20px;
  border-top: 1px solid #f0f0f0;
}

.quick-add-hint {
  font-size: 12px;
  color: #909399;
  min-height: 18px;
  white-space: nowrap;
}

.selected-category-hint {
  color: #67C23A;
}

.no-category-hint {
  color: #909399;
}

.multi-category-hint {
  color: #E6A23C;
}

.quick-notes-input {
  flex: 1.5;
  min-width: 120px;
}

.quick-add-form {
  display: flex;
  gap: 12px;
  align-items: center;
  flex-wrap: wrap;
}

.quick-title-input {
  flex: 2;
  min-width: 150px;
}

.quick-date-picker {
  flex: 1.5;
  min-width: 160px;
}

.quick-priority-select {
  flex: 0.8;
  min-width: 80px;
}

.quick-cycle-select {
  flex: 1;
  min-width: 120px;
}

.quick-add-btn {
  background: linear-gradient(135deg, #67C23A, #409EFF);
  border: none;
  border-radius: 6px;
  padding: 8px 16px;
  font-size: 14px;
  font-weight: 500;
  transition: all 0.3s ease;
  white-space: nowrap;
}

.quick-add-btn:hover:not(:disabled) {
  transform: translateY(-1px);
  box-shadow: 0 4px 12px rgba(103, 194, 58, 0.3);
}

.quick-add-btn:disabled {
  background: #c0c4cc;
  cursor: not-allowed;
}

.detailed-entry-btn {
  border-radius: 6px;
  padding: 8px 16px;
  font-size: 14px;
  font-weight: 500;
  transition: all 0.3s ease;
  white-space: nowrap;
}

.detailed-entry-btn:hover {
  transform: translateY(-1px);
  box-shadow: 0 3px 8px rgba(64, 158, 255, 0.2);
}

/* 响应式设计 */
@media (max-width: 1200px) {
  .quick-add-form {
    flex-wrap: wrap;
  }

  .quick-title-input,
  .quick-notes-input {
    flex: 1 1 200px;
  }

  .quick-date-picker {
    flex: 1 1 160px;
  }

  .quick-priority-select,
  .quick-mode-select {
    flex: 1 1 100px;
  }
}

@media (max-width: 768px) {
  .quick-add-form {
    flex-direction: column;
    align-items: stretch;
  }

  .quick-title-input,
  .quick-notes-input,
  .quick-date-picker,
  .quick-priority-select,
  .quick-mode-select,
  .quick-add-btn,
  .detailed-entry-btn {
    width: 100%;
    margin-bottom: 8px;
  }
}

/* 分类筛选面板头部 */
.filter-card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.filter-title {
  font-size: 16px;
  font-weight: 600;
  color: #303133;
}

/* 提醒事项面板头部 */
.reminders-card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.reminders-title {
  font-size: 16px;
  font-weight: 600;
  color: #303133;
}

.header-controls {
  display: flex;
  align-items: center;
  gap: 16px;
}

/* 页面管理控制 */
.page-management {
  display: flex;
  align-items: center;
  gap: 12px;
}

.record-summary {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 13px;
  color: #606266;
  font-weight: 500;
}

.page-info {
  color: #909399;
  font-size: 12px;
}

.page-size-btn {
  font-size: 12px;
  color: #606266;
  padding: 4px 8px;
  border-radius: 4px;
  transition: all 0.3s ease;
}

.page-size-btn:hover {
  background-color: #f5f7fa;
  color: #409eff;
}

.filter-content {
  padding: 20px;
}

.filter-left {
  width: 100%;
}

.filter-group {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.filter-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  flex-wrap: wrap;
  gap: 16px;
}

.filter-label-section {
  display: flex;
  align-items: center;
  gap: 12px;
}

.filter-label {
  font-size: 16px;
  font-weight: 500;
  color: #303133;
}

.selected-count {
  font-size: 14px;
  color: #909399;
  background: #f5f7fa;
  padding: 4px 8px;
  border-radius: 4px;
}

.category-tags-container {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  align-items: center;
}

.all-tag-standard {
  cursor: pointer;
  transition: all 0.3s ease;
}

.all-tag-standard:hover {
  transform: translateY(-1px);
}

/* 批量操作面板 */
.batch-actions-panel {
  margin-bottom: 20px;
}

.batch-actions-content {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 16px 20px;
}

.selected-info {
  font-size: 14px;
  color: #606266;
  font-weight: 500;
}

.batch-actions {
  display: flex;
  gap: 12px;
}

.complete-batch-btn,
.delete-batch-btn {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 16px;
  border-radius: 6px;
  font-size: 14px;
  transition: all 0.3s ease;
}

.complete-batch-btn:hover,
.delete-batch-btn:hover {
  transform: translateY(-1px);
}

/* 视图切换动画 */
.view-fade-enter-active,
.view-fade-leave-active {
  transition: all 0.3s ease;
}

.view-fade-enter-from {
  opacity: 0;
  transform: translateY(10px);
}

.view-fade-leave-to {
  opacity: 0;
  transform: translateY(-10px);
}



/* 页面大小设置对话框样式 */
.page-size-setting {
  padding: 20px 0;
}

.setting-description {
  margin-bottom: 20px;
  color: #606266;
  font-size: 14px;
  line-height: 1.5;
}

.preset-sizes {
  margin-top: 20px;
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}

.preset-label {
  font-size: 14px;
  color: #606266;
  margin-right: 8px;
}

/* 卡片视图 */
.cards-view {
  width: 100%;
}

.reminders-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(320px, 1fr));
  gap: 20px;
}

.reminder-card {
  border-radius: 12px;
  transition: all 0.3s ease;
  cursor: pointer;
  border: 2px solid;
}

.reminder-card:hover {
  transform: scale(1.02);
  box-shadow: 0 8px 25px rgba(0, 0, 0, 0.15);
}

.reminder-card.selected {
  box-shadow: 0 4px 20px rgba(64, 158, 255, 0.2);
}

.reminder-card.is-completed {
  background: #f8f9fa;
  opacity: 0.7;
}

.reminder-card.is-completed .reminder-title,
.reminder-card.is-completed .reminder-description {
  color: #999999;
}

.reminder-card.overdue {
  background: linear-gradient(135deg, #fff 0%, #fef0f0 100%);
}

.reminder-card.urgent {
  background: linear-gradient(135deg, #fff 0%, #fdf6ec 100%);
}

.reminder-content {
  padding: 20px;
}

.reminder-header {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  margin-bottom: 16px;
}

.reminder-category-badge {
  flex-shrink: 0;
}

.reminder-priority {
  flex-shrink: 0;
}

.reminder-body {
  margin-bottom: 16px;
}

.reminder-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
  margin: 0 0 8px 0;
  line-height: 1.4;
}

.reminder-description {
  font-size: 14px;
  color: #606266;
  line-height: 1.5;
  margin-bottom: 12px;
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}

.reminder-meta {
  display: flex;
  gap: 16px;
  align-items: center;
  flex-wrap: wrap;
}

.reminder-date,
.reminder-duration,
.reminder-repeat {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 13px;
  color: #909399;
}

.reminder-repeat {
  color: #67C23A;
  font-weight: 500;
}

.date-text {
  font-weight: 500;
}

.reminder-actions {
  display: flex;
  justify-content: flex-end;
  gap: 8px;
  padding-top: 12px;
  border-top: 1px solid #f0f0f0;
}

.reminder-actions .completion-button {
  width: 24px;
  height: 24px;
  border-radius: 50%;
  border: 2px solid #d1d5db;
  background: #ffffff;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.3s ease;
  position: relative;
}

.reminder-actions .completion-button:hover {
  border-color: #10b981;
  background: #f0fdf4;
  transform: scale(1.1);
}

.reminder-actions .completion-button.is-completed {
  border-color: #10b981;
  background: #ffffff;
}

.reminder-actions .completion-button.is-completed:hover {
  background: #f0fdf4;
  transform: scale(1.1);
}

.reminder-actions .check-icon {
  font-size: 14px;
  font-weight: bold;
  color: #10b981;
  animation: checkmark-appear 0.3s ease-in-out;
}

.reminder-actions .delete-button {
  width: 24px;
  height: 24px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all 0.2s ease;
  background: transparent;
  border: 2px solid #d1d5db;
  color: #6b7280;
  cursor: pointer;
}

.reminder-actions .delete-button:hover {
  background: #fef2f2;
  border-color: #dc2626;
  color: #dc2626;
}

/* 列表视图 */
.list-view {
  width: 100%;
}

.list-title {
  font-size: 16px;
  font-weight: 600;
  color: #303133;
}

.reminders-list {
  display: flex;
  flex-direction: column;
  gap: 1px;
}

.reminder-list-item {
  padding: 16px 20px;
  border-radius: 8px;
  transition: all 0.3s ease;
  cursor: pointer;
  border: 1px solid transparent;
  background: #fafafa;
}

.reminder-list-item:hover {
  background: #f0f9ff;
  border-color: #409EFF;
}

.reminder-list-item.selected {
  background: #e6f7ff;
  border-color: #409EFF;
}

.reminder-list-item.completed {
  opacity: 0.7;
}

.reminder-list-item.overdue {
  background: #fef0f0;
  border-color: #F56C6C;
}

.list-item-content {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 16px;
  padding: 16px 20px;
}

.list-item-main {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.list-item-header {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  margin-bottom: 0;
  gap: 12px;
}

.list-item-title {
  font-size: 16px;
  font-weight: 500;
  color: #303133;
  margin: 0;
  flex: 1;
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.list-item-badges {
  display: flex;
  gap: 8px;
  align-items: center;
  flex-shrink: 0;
}

.list-item-meta {
  display: flex;
  gap: 16px;
  align-items: center;
  font-size: 13px;
  color: #909399;
}

.list-item-date,
.list-item-duration {
  display: flex;
  align-items: center;
  gap: 4px;
}

.list-item-actions {
  display: flex;
  gap: 8px;
  align-items: flex-start;
  flex-shrink: 0;
  padding-top: 4px;
}

/* 对话框样式 */

.form-help-text {
  font-size: 12px;
  color: #909399;
  margin-left: 8px;
}

.dialog-footer {
  display: flex;
  justify-content: flex-end;
  gap: 12px;
}

/* 拖拽相关样式 - 与HealthRecordsView.vue保持完全一致 */
.draggable-container {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  align-items: center;
}

.draggable-tag {
  cursor: move;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
}

.draggable-tag.is-dragging {
  opacity: 0.8;
  transform: rotate(5deg) scale(1.05);
  z-index: 1000;
  box-shadow: 0 8px 25px rgba(0, 0, 0, 0.2);
}

.draggable-tag.is-dragging .tag-actions {
  display: none !important;
}

/* 拖拽状态样式 */
.is-dragging {
  transform: rotate(5deg) scale(1.05) !important;
  z-index: 1000 !important;
  box-shadow: 0 8px 25px rgba(0, 0, 0, 0.2) !important;
  cursor: grabbing !important;
}

/* 拖拽时的幽灵元素样式 */
.ghost {
  opacity: 0.5;
  background: linear-gradient(135deg, #c8ebfb 0%, #e3f2fd 100%) !important;
  border: 2px dashed #409EFF !important;
  transform: scale(0.95);
  color: #409EFF !important;
}

/* 拖拽时的占位符样式 */
.sortable-chosen {
  opacity: 0.8;
  transform: scale(1.05);
  box-shadow: 0 8px 25px rgba(64, 158, 255, 0.3);
  z-index: 999;
}

.sortable-drag {
  opacity: 0.8;
  transform: rotate(5deg) scale(1.05);
  z-index: 1000;
  box-shadow: 0 12px 30px rgba(0, 0, 0, 0.25);
}

/* 拖拽项目包装器 */
.draggable-item {
  display: inline-block;
  cursor: move;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
}

.draggable-item:hover {
  cursor: grab;
}

.draggable-item:active {
  cursor: grabbing;
}

/* 响应式设计 */
@media (max-width: 1200px) {
  .stats-grid {
    grid-template-columns: repeat(auto-fit, minmax(250px, 1fr));
    gap: 16px;
  }
}

@media (max-width: 768px) {
  .reminders-view {
    padding: 16px;
  }

  /* 页面头部响应式样式现在由 PageHeaderBar 预设组件提供 */

  .stats-grid {
    grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
    gap: 12px;
    margin-bottom: 20px;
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
    font-size: 24px;
  }

  .filter-header {
    flex-direction: column;
    align-items: stretch;
    gap: 12px;
  }

  .reminders-grid {
    grid-template-columns: 1fr;
  }



  .batch-actions-content {
    flex-direction: column;
    gap: 12px;
    align-items: stretch;
  }

  .list-item-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }

  .list-item-content {
    flex-direction: column;
    align-items: stretch;
    gap: 12px;
  }

  .list-item-actions {
    justify-content: center;
  }
}

@media (max-width: 480px) {
  .reminders-view {
    padding: 12px;
  }

  .stats-grid {
    grid-template-columns: 1fr;
    gap: 12px;
    margin-bottom: 16px;
  }

  .stat-content {
    padding: 14px;
    gap: 10px;
  }

  .stat-icon {
    width: 36px;
    height: 36px;
    font-size: 18px;
  }

  .stat-value {
    font-size: 22px;
  }

  .stat-label {
    font-size: 13px;
  }

  .stat-date {
    font-size: 11px;
  }

  .category-tags-container {
    gap: 8px;
  }

  .reminder-meta {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }
}

/* 日历视图样式 */
.calendar-view {
  width: 100%;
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
  padding: 20px;
  background: linear-gradient(135deg, #f8f9ff 0%, #f0f2ff 100%);
  border-bottom: 1px solid #e5e7eb;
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
}

.calendar-controls {
  display: flex;
  align-items: center;
  gap: 16px;
  flex-wrap: wrap;
}

.navigation-buttons {
  display: flex;
  align-items: center;
  gap: 8px;
}

.nav-btn {
  width: 32px;
  height: 32px;
  border-radius: 50%;
  transition: all 0.3s ease;
}

.nav-btn:hover {
  transform: scale(1.1);
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
}

.today-btn {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 8px 16px;
  border-radius: 20px;
  background: linear-gradient(135deg, #67C23A, #85CE61);
  border: none;
  color: white;
  font-weight: 500;
  transition: all 0.3s ease;
}

.today-btn:hover {
  background: #85CE61;
  border-color: #85CE61;
}

.today-text {
  margin-left: 4px;
}

.date-selectors {
  display: flex;
  align-items: center;
  gap: 8px;
}

.year-selector,
.month-selector {
  width: 80px;
}

.calendar-content {
  padding: 20px;
}

.reminders-calendar {
  margin-top: 16px;
}

/* 隐藏Element Plus日历的默认导航按钮 */
.reminders-calendar :deep(.el-calendar__header) {
  display: none;
}

.reminders-calendar :deep(.el-calendar__body) {
  padding: 0;
}

.calendar-cell {
  position: relative;
  width: 100%;
  height: 80px;
  padding: 8px;
  cursor: pointer;
  transition: all 0.3s ease;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: flex-start;
  gap: 4px;
  border-radius: 6px;
}

.calendar-cell:hover {
  background: #f0f9ff;
  transform: scale(1.02);
}

.calendar-cell.has-reminders {
  background: linear-gradient(135deg, #fff 0%, #f8f9ff 100%);
  border: 1px solid #e1ecff;
}

.calendar-cell.selected-date {
  background: linear-gradient(135deg, #409EFF, #66b3ff);
  color: white;
}

.date-number {
  font-size: 16px;
  font-weight: 600;
  color: #303133;
  margin-bottom: 4px;
}

.calendar-cell.selected-date .date-number {
  color: white;
}

.reminder-indicators {
  display: flex;
  flex-wrap: wrap;
  gap: 2px;
  justify-content: center;
  max-width: 100%;
}

.reminder-dot {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  flex-shrink: 0;
}

.reminder-dot-primary {
  background: #409EFF;
}

.reminder-dot-success {
  background: #67C23A;
}

.reminder-dot-warning {
  background: #E6A23C;
}

.reminder-dot-danger {
  background: #F56C6C;
}

.reminder-dot-info {
  background: #9C27B0;
}

.reminder-dot-default {
  background: #909399;
}

.more-indicator {
  font-size: 10px;
  color: #909399;
  font-weight: 500;
  margin-left: 2px;
}

/* 提示框样式 */
.reminders-tooltip {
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
  padding: 16px 20px 12px;
  border-bottom: 1px solid #f5f7fa;
  font-weight: 600;
  color: #303133;
  background: linear-gradient(135deg, #f8f9ff 0%, #f0f2ff 100%);
  border-radius: 12px 12px 0 0;
}

.tooltip-content {
  padding: 12px 20px 16px;
  max-height: 300px;
  overflow-y: auto;
}

.tooltip-reminder {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px 0;
  border-bottom: 1px solid #f5f7fa;
}

.tooltip-reminder:last-child {
  border-bottom: none;
}

.reminder-desc {
  font-size: 14px;
  color: #606266;
  flex: 1;
}

.more-reminders-hint {
  text-align: center;
  color: #909399;
  font-size: 12px;
  font-style: italic;
  margin-top: 8px;
  padding-top: 8px;
  border-top: 1px solid #f5f7fa;
}

/* 时间线视图样式 */
.timeline-view {
  width: 100%;
}

.timeline-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
}

.timeline-card {
  margin-bottom: 0;
  border-radius: 8px;
  transition: all 0.3s ease;
}

.timeline-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 24px rgba(0, 0, 0, 0.1);
}

.timeline-content {
  padding: 16px;
}

.timeline-header {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  margin-bottom: 12px;
  flex-wrap: wrap;
  gap: 8px;
}

.timeline-title {
  font-size: 16px;
  font-weight: 600;
  color: #303133;
  margin: 0;
  flex: 1;
}

.timeline-badges {
  display: flex;
  gap: 6px;
  flex-wrap: wrap;
}

.timeline-body {
  margin-bottom: 16px;
}

.timeline-description {
  color: #606266;
  font-size: 14px;
  line-height: 1.5;
  margin: 0 0 12px 0;
}

.timeline-meta {
  display: flex;
  gap: 16px;
  flex-wrap: wrap;
  font-size: 13px;
  color: #909399;
}

.timeline-duration,
.timeline-repeat {
  display: flex;
  align-items: center;
  gap: 4px;
}

.timeline-actions {
  display: flex;
  gap: 8px;
  flex-wrap: wrap;
}

/* 表格视图样式 */
.table-view {
  width: 100%;
}

.table-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
}

.table-title-cell {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}

.completed-text {
  text-decoration: line-through;
  color: #909399;
}

.status-tag {
  margin-left: 8px;
}

.table-date-cell {
  display: flex;
  align-items: center;
  gap: 6px;
  font-size: 13px;
}

.table-notes {
  color: #606266;
  font-size: 13px;
  max-width: 200px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.table-actions {
  display: flex;
  gap: 4px;
}

.text-muted {
  color: #c0c4cc;
  font-style: italic;
}

/* 表格行样式 */
:deep(.completed-row) {
  background-color: #f0f9ff;
}

:deep(.overdue-row) {
  background-color: #fef0f0;
}

:deep(.urgent-row) {
  background-color: #fdf6ec;
}

:deep(.completed-row:hover) {
  background-color: #e1f3ff !important;
}

:deep(.overdue-row:hover) {
  background-color: #fde2e2 !important;
}

:deep(.urgent-row:hover) {
  background-color: #faecd8 !important;
}

/* 简约时间线样式 */
.simple-timeline {
  background: #ffffff;
  border-radius: 12px;
  border: 1px solid #e5e7eb;
  overflow: hidden;
}

.timeline-container {
  padding: 24px;
}

/* 日期分组 */
.timeline-group {
  margin-bottom: 32px;
}

.timeline-group:last-child {
  margin-bottom: 0;
}

.group-header {
  margin-bottom: 16px;
  padding-bottom: 8px;
  border-bottom: 1px solid #f3f4f6;
}

.date-label {
  display: flex;
  align-items: baseline;
  gap: 8px;
}

.date-text {
  font-size: 16px;
  font-weight: 600;
  color: #374151;
}

.date-sub {
  font-size: 13px;
  color: #6b7280;
}

/* 时间线项目 */
.group-items {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.timeline-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 16px;
  background: #fafbfc;
  border: 1px solid #e5e7eb;
  border-radius: 8px;
  transition: all 0.2s ease;
  cursor: pointer;
  min-height: 60px;
}

.timeline-item:hover {
  background: #ffffff;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
  cursor: pointer;
}

.timeline-item.is-completed {
  opacity: 0.6;
  background: #f0f9ff;
}

.timeline-item.is-overdue {
  border-left: 3px solid #ef4444;
  background: #fef2f2;
}

.timeline-item.is-urgent {
  border-left: 3px solid #f59e0b;
  background: #fffbeb;
}

.timeline-item.is-completed {
  background: #f8f9fa;
  opacity: 0.7;
}

.timeline-item.is-completed .item-description,
.timeline-item.is-completed .category-name {
  color: #999999;
}

/* 左侧完成状态按钮 */
.item-completion-left {
  display: flex;
  align-items: center;
  flex-shrink: 0;
  margin-right: 12px;
}

/* 主要内容 */
.item-content {
  flex: 1;
  min-width: 0;
  padding: 0 8px;
}

.content-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 8px;
}

.item-time {
  font-size: 12px;
  color: #6b7280;
  font-weight: 500;
  font-family: 'SF Mono', 'Monaco', 'Consolas', monospace;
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
  color: #374151;
  font-weight: 600;
}

.item-description {
  font-size: 13px;
  color: #6b7280;
  line-height: 1.5;
}

.completion-button {
  width: 24px;
  height: 24px;
  border-radius: 50%;
  border: 2px solid #d1d5db;
  background: #ffffff;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.3s ease;
  position: relative;
}

.completion-button:hover {
  border-color: #10b981;
  background: #f0fdf4;
  transform: scale(1.1);
}

.completion-button.is-completed {
  border-color: #10b981;
  background: #ffffff;
}

.completion-button.is-completed:hover {
  background: #f0fdf4;
  transform: scale(1.1);
}

.check-icon {
  font-size: 14px;
  font-weight: bold;
  color: #10b981;
  animation: checkmark-appear 0.3s ease-in-out;
}

@keyframes checkmark-appear {
  0% {
    opacity: 0;
    transform: scale(0.3);
  }
  50% {
    opacity: 1;
    transform: scale(1.2);
  }
  100% {
    opacity: 1;
    transform: scale(1);
  }
}

/* 右侧删除按钮 */
.item-actions-right {
  display: flex;
  align-items: center;
  flex-shrink: 0;
  margin-left: 12px;
}

.delete-button {
  width: 24px;
  height: 24px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all 0.2s ease;
  background: transparent;
  border: 2px solid #d1d5db;
  color: #6b7280;
}

.delete-button:hover {
  background: #fef2f2;
  border-color: #dc2626;
  color: #dc2626;
}

/* 状态指示器 */
.status-indicators {
  display: flex;
  align-items: center;
  justify-content: center;
}

.status-overdue,
.status-urgent {
  position: relative;
}

.pulse-dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  animation: pulse 2s infinite;
}

.status-overdue .pulse-dot {
  background: #ef4444;
}

.status-urgent .pulse-dot {
  background: #f59e0b;
}

@keyframes pulse {
  0%, 100% { opacity: 1; }
  50% { opacity: 0.3; }
}

/* 简化空状态 */
.simple-empty {
  padding: 60px 24px;
  text-align: center;
  background: #fafbfc;
}

.empty-icon {
  font-size: 48px;
  color: #d1d5db;
  margin-bottom: 16px;
}

.empty-text h3 {
  font-size: 18px;
  font-weight: 600;
  color: #374151;
  margin: 0 0 8px 0;
}

.empty-text p {
  font-size: 14px;
  color: #6b7280;
  margin: 0 0 24px 0;
}



/* 响应式设计 */
@media (max-width: 768px) {
  .simple-timeline {
    border-radius: 8px;
    margin: 0 -8px;
  }

  .timeline-container {
    padding: 16px;
  }

  .timeline-group {
    margin-bottom: 24px;
  }

  .group-header {
    margin-bottom: 12px;
  }

  .date-text {
    font-size: 15px;
  }

  .date-sub {
    font-size: 12px;
  }

  .group-items {
    gap: 8px;
  }

  .timeline-item {
    padding: 12px;
    gap: 12px;
  }

  .item-time {
    min-width: 50px;
  }

  .time-text {
    font-size: 12px;
  }

  .time-dot {
    width: 6px;
    height: 6px;
  }

  .content-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }

  .item-title {
    font-size: 14px;
  }

  .item-actions {
    opacity: 1;
    width: 100%;
    justify-content: flex-end;
  }

  .item-description {
    font-size: 13px;
  }

  .item-meta {
    gap: 12px;
    font-size: 11px;
  }

  .item-completion {
    margin-left: 8px;
    gap: 6px;
  }

  .completion-button {
    width: 20px;
    height: 20px;
  }

  .check-icon {
    font-size: 10px;
  }

  .simple-empty {
    padding: 40px 16px;
  }

  .empty-icon {
    font-size: 40px;
  }

  .empty-text h3 {
    font-size: 16px;
  }

  .empty-text p {
    font-size: 13px;
  }

  /* 旧时间线响应式 */
  .timeline-header {
    flex-direction: column;
    align-items: flex-start;
  }

  .timeline-badges {
    width: 100%;
  }

  .timeline-meta {
    flex-direction: column;
    gap: 8px;
  }

  .timeline-actions {
    width: 100%;
    justify-content: flex-start;
  }

  .table-actions {
    flex-direction: column;
    gap: 2px;
  }
}

/* 日历卡片样式 */
.calendar-card {
  margin-bottom: 24px;
}

.calendar-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 16px;
  min-height: 48px;
}

.calendar-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
}

/* 图表卡片头部样式 */
.chart-card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 16px;
  min-height: 48px;
  padding: 4px 0;
}

.header-left {
  flex: 0 0 auto;
  display: flex;
  align-items: center;
  gap: 12px;
}

.header-right {
  flex: 0 0 auto;
  display: flex;
  align-items: center;
  gap: 16px;
}

.chart-title {
  font-size: 16px;
  font-weight: 600;
  color: #303133;
}

/* 时间导航组件样式 */
.time-navigation {
  display: flex;
  align-items: center;
  gap: 2px;
  background: #f8f9fa;
  border-radius: 20px;
  padding: 2px;
  border: 1px solid #e9ecef;
  box-shadow: 0 1px 4px rgba(0, 0, 0, 0.05);
}

.nav-btn {
  width: 32px;
  height: 32px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  color: #606266;
  background: transparent;
  border: none;
}

.nav-btn:hover:not(:disabled) {
  background: #409EFF;
  color: white;
  transform: scale(1.05);
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
}

.nav-btn:disabled {
  color: #c0c4cc;
  cursor: not-allowed;
  opacity: 0.5;
}

.period-title-btn {
  font-size: 14px;
  color: #303133;
  background: white;
  padding: 6px 16px;
  border-radius: 16px;
  border: 1px solid #e9ecef;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  font-weight: 500;
  min-width: 120px;
  box-shadow: 0 1px 3px rgba(0, 0, 0, 0.1);
  margin: 0 2px;
}

.period-title-btn:hover {
  background: #f8f9fa;
  border-color: #409EFF;
  color: #409EFF;
  transform: translateY(-1px);
  box-shadow: 0 2px 8px rgba(64, 158, 255, 0.2);
}

.period-title-btn:active {
  transform: translateY(0);
  box-shadow: 0 1px 3px rgba(0, 0, 0, 0.1);
}

/* 时间选择器对话框样式 */
.time-picker-content {
  padding: 16px 0;
}

.quarter-picker {
  display: flex;
  gap: 8px;
  align-items: center;
}

/* 响应式样式 */
@media (max-width: 768px) {
  .calendar-header {
    flex-direction: column;
    gap: 12px;
    align-items: stretch;
  }

  .calendar-title {
    text-align: center;
  }

  .chart-card-header {
    flex-direction: column;
    gap: 12px;
    align-items: stretch;
  }

  .header-left,
  .header-right {
    justify-content: center;
  }

  .time-navigation {
    justify-content: center;
  }

  .period-title-btn {
    min-width: 100px;
    font-size: 13px;
  }
}

@media (max-width: 480px) {
  .nav-btn {
    width: 28px;
    height: 28px;
  }

  .period-title-btn {
    min-width: 80px;
    font-size: 12px;
    padding: 4px 12px;
  }

  .time-navigation {
    gap: 1px;
    padding: 1px;
  }
}
</style>