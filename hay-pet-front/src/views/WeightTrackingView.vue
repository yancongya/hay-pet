<template>
  <div class="weight-tracking-view">
    <div v-if="!currentPetId" class="no-pet-selected">
      <el-empty description="请先在左侧选择一个宠物以查看或记录体重"></el-empty>
    </div>
    <div v-else>
      <!-- 页面标题和操作按钮 - 使用预设组件 -->
      <PageHeaderBar
        title="体重追踪"
        subtitle="管理您的宠物体重记录"
        add-button-text="添加体重记录"
        header-class="page-header--success"
        @add-click="openAddDialog"
      >
        <template #actions>
          <!-- AI分析配置按钮 -->
          <el-button
            v-if="weightRecords.length > 0"
            type="success"
            @click="handleOpenAiConfigPanel"
            class="ai-analysis-btn"
            size="large"
          >
            <el-icon><DataAnalysis /></el-icon>
            AI智能分析
          </el-button>



          <!-- 默认添加按钮 -->
          <el-button
            class="add-btn"
            type="primary"
            size="large"
            @click="openAddDialog"
          >
            <el-icon class="add-icon">
              <Plus />
            </el-icon>
            <span class="btn-text">添加体重记录</span>
          </el-button>
        </template>
      </PageHeaderBar>

      <!-- 统计信息卡片 - 移到标题栏下方 -->
      <div class="stats-section">
        <div class="stats-grid">
          <!-- 当前时间段记录次数卡片 -->
          <el-card class="stat-card current-period-count" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><DataAnalysis /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">{{ currentPeriodStatTitle }}</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 50%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 70%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ filteredWeightRecords.length }}</div>
                  <div class="stat-date">{{ currentPeriodTitle }}</div>
                </template>
              </div>
            </div>
          </el-card>

          <!-- 最新体重卡片 -->
          <el-card class="stat-card latest-weight" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><ScaleToOriginal /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">最新体重</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 65%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 45%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ latestWeight }}</div>
                  <div class="stat-date">{{ formatDate(latestWeightRecord?.date || latestWeightRecord?.created_at) }}</div>
                </template>
              </div>
            </div>
          </el-card>

          <!-- 平均体重卡片 -->
          <el-card class="stat-card average-weight" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><User /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">平均体重</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 55%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 75%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ averageWeight }}</div>
                  <div class="stat-date">当前时间段</div>
                </template>
              </div>
            </div>
          </el-card>

          <!-- 上次称重卡片 -->
          <el-card class="stat-card last-weighing" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Timer /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">上次称重</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 60%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 50%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ lastWeighingTime }}</div>
                  <div class="stat-date">距离现在</div>
                </template>
              </div>
            </div>
          </el-card>

          <!-- 总体变化卡片 -->
          <el-card class="stat-card total-weight-change" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><ArrowUp /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">总体变化</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 70%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 45%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value" :class="{
                    'weight-increase': totalWeightChange.trend === 'up',
                    'weight-decrease': totalWeightChange.trend === 'down',
                    'weight-stable': totalWeightChange.trend === 'stable'
                  }">{{ totalWeightChange.value }}</div>
                  <div class="stat-date">首次至今</div>
                </template>
              </div>
            </div>
          </el-card>

          <!-- 体重变化对比卡片 - 可点击切换时间维度 -->
          <el-card
            class="stat-card weight-change-comparison clickable-stat-card"
            shadow="hover"
            @click="cyclePeriodDimension"
          >
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><TrendCharts /></el-icon>
                <div class="cycle-indicator">
                  <el-icon><RefreshRight /></el-icon>
                </div>
              </div>
              <div class="stat-info">
                <div class="stat-label">体重变化</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 75%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 55%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value" :class="{
                    'weight-increase': weightChangeComparison.trend === 'up',
                    'weight-decrease': weightChangeComparison.trend === 'down',
                    'weight-stable': weightChangeComparison.trend === 'stable'
                  }">{{ weightChangeComparison.value }}</div>
                  <div class="stat-date">{{ weightChangeComparison.period }}</div>
                  <div class="cycle-hint">点击切换时间维度</div>
                </template>
              </div>
            </div>
          </el-card>
        </div>
      </div>

      <!-- 体重概览卡片 -->
      <div class="weight-overview-section">
        <el-card class="weight-chart-card" shadow="hover">
          <template #header>
            <div class="chart-card-header">
              <!-- 左侧：标题区域 -->
              <div class="header-left">
                <span class="chart-title">体重变化趋势</span>
              </div>

              <!-- 右侧：控制区域 -->
              <div class="header-right">
                <!-- 时间导航组件 -->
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
            </div>
          </template>
          <div class="chart-content">
            <!-- 图表加载状态 -->
            <div v-if="loading" class="chart-skeleton">
              <el-skeleton animated>
                <template #template>
                  <div class="skeleton-chart">
                    <el-skeleton-item variant="text" style="width: 30%; margin: 0 auto 20px;" />
                    <div class="skeleton-chart-area">
                      <el-skeleton-item variant="rect" style="width: 100%; height: 300px;" />
                    </div>
                  </div>
                </template>
              </el-skeleton>
            </div>
            <!-- 实际图表 -->
            <v-chart
              v-else
              ref="chartRef"
              class="weight-chart"
              :option="chartOption"
              :key="`chart-${timeDimension}-${currentPeriodTitle}-${filteredWeightRecords.length}`"
              autoresize
              @click="handleChartClick"
              @dblclick="handleChartDoubleClick"
            />
          </div>
        </el-card>
      </div>

      <!-- 体重记录表格 -->
      <div class="weight-records-section">
        <el-card shadow="hover">
          <template #header>
            <div class="table-header">
              <span class="table-title">历史记录</span>
              <div class="table-actions">
                <!-- 导出导入按钮组 -->
                <div class="export-import-group">
                  <el-button
                    type="primary"
                    size="small"
                    @click="showExportDialog = true"
                    :disabled="weightRecords.length === 0"
                  >
                    <el-icon><Download /></el-icon>
                    <span class="btn-text">导出</span>
                  </el-button>
                  <el-button
                    type="success"
                    size="small"
                    @click="showImportDialog = true"
                  >
                    <el-icon><Upload /></el-icon>
                    <span class="btn-text">导入</span>
                  </el-button>
                </div>

                <!-- 批量删除按钮 -->
                <el-button
                  v-if="selectedRecords.length > 0"
                  class="delete-batch-btn"
                  type="danger"
                  size="small"
                  @click="batchDeleteRecords"
                >
                  <el-icon class="delete-icon"><Delete /></el-icon>
                  <span class="btn-text">删除选中 ({{ selectedRecords.length }})</span>
                </el-button>
              </div>
            </div>
          </template>

          <!-- 表格加载状态 -->
          <div v-if="loading" class="table-skeleton">
            <el-skeleton animated>
              <template #template>
                <div class="skeleton-table">
                  <div class="skeleton-table-header">
                    <el-skeleton-item variant="text" style="width: 8%;" />
                    <el-skeleton-item variant="text" style="width: 20%;" />
                    <el-skeleton-item variant="text" style="width: 18%;" />
                    <el-skeleton-item variant="text" style="width: 39%;" />
                    <el-skeleton-item variant="text" style="width: 15%;" />
                  </div>
                  <div v-for="i in 6" :key="i" class="skeleton-table-row">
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

          <!-- 记录信息显示 -->
          <div v-if="!loading && weightRecords.length > 0" class="table-info">
            <span class="record-summary">
              体重记录
              <span class="record-count">
                共 {{ totalRecords }} 条记录
              </span>
              <span class="page-info">
                第 {{ currentPage }} 页，每页 {{ pageSize }} 条
              </span>
            </span>
          </div>

          <!-- 实际表格 -->
          <el-table
            ref="tableRef"
            v-if="!loading && weightRecords.length > 0"
            :data="sortedWeightRecords"
            style="width: 100%"
            @selection-change="handleSelectionChange"
            :row-class-name="tableRowClassName"
          >
            <el-table-column type="selection" width="55" />
            <el-table-column label="日期" width="180">
              <template #header>
                <div class="column-header">
                  <span>日期</span>
                  <div class="sort-buttons">
                    <el-button 
                      link 
                      size="small" 
                      :type="sortConfig.field === 'date' && sortConfig.order === 'asc' ? 'primary' : 'info'"
                      @click="handleSort('date', 'asc')"
                      title="按日期升序排列（旧到新）"
                    >
                      <el-icon><ArrowUp /></el-icon>
                    </el-button>
                    <el-button 
                      link 
                      size="small" 
                      :type="sortConfig.field === 'date' && sortConfig.order === 'desc' ? 'primary' : 'info'"
                      @click="handleSort('date', 'desc')"
                      title="按日期降序排列（新到旧）"
                    >
                      <el-icon><ArrowDown /></el-icon>
                    </el-button>
                  </div>
                </div>
              </template>
              <template #default="{ row }">
                <div class="date-cell">
                  <el-icon class="date-icon"><Calendar /></el-icon>
                  <span :title="formatFullDateTime(row.date || row.created_at)">{{ formatDate(row.date || row.created_at) }}</span>
                </div>
              </template>
            </el-table-column>
            <el-table-column label="体重" width="180">
              <template #header>
                <div class="column-header">
                  <span>体重</span>
                  <div class="sort-buttons">
                    <el-button 
                      link 
                      size="small" 
                      :type="sortConfig.field === 'weight' && sortConfig.order === 'asc' ? 'primary' : 'info'"
                      @click="handleSort('weight', 'asc')"
                      title="按体重升序排列（轻到重）"
                    >
                      <el-icon><ArrowUp /></el-icon>
                    </el-button>
                    <el-button 
                      link 
                      size="small" 
                      :type="sortConfig.field === 'weight' && sortConfig.order === 'desc' ? 'primary' : 'info'"
                      @click="handleSort('weight', 'desc')"
                      title="按体重降序排列（重到轻）"
                    >
                      <el-icon><ArrowDown /></el-icon>
                    </el-button>
                  </div>
                </div>
              </template>
              <template #default="{ row }">
                <div class="weight-cell">
                  <el-tag type="primary" size="large" class="weight-tag">{{ formatWeight(row.weight) }}</el-tag>
                </div>
              </template>
            </el-table-column>
            <el-table-column label="备注">
              <template #default="{ row }">
                <span class="notes-text">{{ row.notes || '-' }}</span>
              </template>
            </el-table-column>
            <el-table-column label="图片" width="120" align="center" header-align="center">
              <template #default="{ row }">
                <div class="table-images-container">
                  <div v-if="getWeightRecordImages(row).length > 0" class="table-images-grid">
                    <PhotoProvider>
                      <div
                        v-for="(imageUrl, index) in getWeightRecordImages(row)"
                        :key="index"
                        class="table-image-item"
                      >
                        <el-tooltip
                          effect="dark"
                          content="点击查看大图"
                          placement="top"
                          :show-after="500"
                          popper-class="image-preview-tooltip"
                        >
                          <div class="table-thumbnail">
                            <PhotoConsumer
                              :src="imageUrl"
                              :intro="`体重记录图片 ${index + 1}`"
                            >
                              <img
                                :src="imageUrl"
                                alt="体重记录图片"
                                class="table-thumbnail"
                                @error="handleImageError"
                                @load="handleImageLoad"
                              />
                            </PhotoConsumer>
                          </div>
                        </el-tooltip>
                      </div>
                    </PhotoProvider>
                  </div>
                  <span v-else class="no-image">-</span>
                </div>
              </template>
            </el-table-column>
            <el-table-column label="操作" width="150">
              <template #default="{ row }">
                <div class="action-buttons">
                  <el-button type="primary" link @click="openEditDialog(row)">
                    <el-icon><Edit /></el-icon>
                  </el-button>
                  <el-button type="danger" link @click="deleteRecord(row)">
                    <el-icon><Delete /></el-icon>
                  </el-button>
                </div>
              </template>
            </el-table-column>
          </el-table>

          <!-- 分页组件 -->
          <div v-if="!loading && totalRecords > 0" class="pagination-container">
            <el-pagination
              v-model:current-page="currentPage"
              v-model:page-size="pageSize"
              :page-sizes="[5, 10, 20, 30, 50]"
              :total="totalRecords"
              layout="total, sizes, prev, pager, next, jumper"
              @current-change="handlePageChange"
              @size-change="handlePageSizeChange"
              class="table-pagination"
            />
          </div>

          <el-empty v-else-if="!loading && weightRecords.length === 0" description="还没有体重记录，快去添加吧！">
            <el-button type="primary" @click="openAddDialog">
              <el-icon><Plus /></el-icon>
              添加第一条记录
            </el-button>
          </el-empty>
        </el-card>
      </div>



      <!-- 添加/编辑体重记录对话框 -->
      <el-dialog v-model="showDialog" :title="isEditing ? '编辑体重记录' : '添加体重记录'" width="500px" @closed="resetForm">
        <el-form :model="weightForm" label-width="80px" :rules="rules" ref="formRef">
          <el-form-item label="体重" prop="weight">
            <div class="weight-input-group">
              <el-input-number v-model="weightForm.weight" :precision="1" :step="0.1" :min="0" style="width: 180px" />
              <span class="unit-label">{{ weightUnitDisplay }}</span>
            </div>
          </el-form-item>
          <el-form-item label="日期" prop="date">
            <el-date-picker
              v-model="weightForm.date"
              type="datetime"
              placeholder="选择日期和时间"
              format="YYYY-MM-DD HH:mm"
              value-format="YYYY-MM-DD HH:mm:ss"
              style="width: 100%"
            />
          </el-form-item>
          <el-form-item label="备注" prop="notes">
            <el-input v-model="weightForm.notes" type="textarea" :rows="3" placeholder="输入备注信息（可选）" />
          </el-form-item>
          <el-form-item label="图片" prop="image">
            <div class="unified-image-upload">
              <!-- 统一的图片容器网格 -->
              <div class="unified-images-grid">
                <!-- 已上传的图片 -->
                <PhotoProvider>
                  <div
                    v-for="(image, index) in weightForm.images"
                    :key="index"
                    class="unified-image-slot"
                  >
                    <PhotoConsumer
                      :src="image.preview || image.url"
                      :intro="`体重记录图片 ${index + 1} - ${image.file?.name || '已上传图片'}`"
                    >
                      <div class="unified-image-container">
                        <img
                          :src="image.preview || image.url"
                          alt="预览图"
                          class="unified-preview-image"
                          @error="handleImageError"
                          @load="handleImageLoad"
                        />
                        <!-- 加载状态 -->
                        <div v-if="image.uploading" class="unified-loading-overlay">
                          <el-icon class="is-loading"><Loading /></el-icon>
                        </div>
                      </div>
                    </PhotoConsumer>
                    <!-- 图片信息和操作区域 -->
                    <div class="unified-image-info">
                      <div class="unified-image-name" :title="image.file?.name || '已上传图片'">
                        {{ (image.file?.name || '已上传图片').length > 12 ?
                           (image.file?.name || '已上传图片').substring(0, 12) + '...' :
                           (image.file?.name || '已上传图片') }}
                      </div>
                      <el-button
                        type="danger"
                        size="small"
                        circle
                        class="unified-delete-btn"
                        @click="removeWeightImage(index)"
                        :disabled="image.uploading"
                      >
                        <el-icon><Close /></el-icon>
                      </el-button>
                    </div>
                  </div>
                </PhotoProvider>

                <!-- 空白上传槽位 -->
                <div
                  v-for="emptyIndex in Math.max(0, 3 - weightForm.images.length)"
                  :key="`empty-${emptyIndex}`"
                  class="unified-image-slot empty-slot"
                >
                  <div class="unified-upload-container" @click="triggerWeightImageUpload">
                    <el-icon class="unified-upload-icon"><Plus /></el-icon>
                    <div class="unified-upload-text">上传图片</div>
                  </div>
                  <div class="unified-upload-info">
                    <div class="unified-upload-hint">
                      JPG、PNG、WebP
                    </div>
                  </div>
                </div>
              </div>

              <!-- 隐藏的文件输入 -->
              <input
                ref="weightImageUploadRef"
                type="file"
                accept="image/jpeg,image/jpg,image/png,image/webp"
                multiple
                style="display: none"
                @change="handleWeightImageUpload"
              />
            </div>
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showDialog = false">取消</el-button>
            <el-button type="primary" @click="submitForm" :loading="submitting">确定</el-button>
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
                <el-option label="第1季度" :value="1" />
                <el-option label="第2季度" :value="2" />
                <el-option label="第3季度" :value="3" />
                <el-option label="第4季度" :value="4" />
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
          <div class="dialog-footer">
            <el-button @click="showTimePicker = false">取消</el-button>
            <el-button type="primary" @click="confirmTimeSelection">确定</el-button>
          </div>
        </template>
      </el-dialog>

      <!-- 导出对话框 -->
      <ExportDialog
        v-model="showExportDialog"
        :records="weightRecords"
        :pet-info="currentPetInfo"
        @exported="handleExportSuccess"
      />

      <!-- 导入对话框 -->
      <ImportDialog
        v-model="showImportDialog"
        :pet-id="currentPetId"
        @imported="handleImportSuccess"
      />

      <!-- AI分析配置面板 -->
      <Transition name="panel-fade" appear>
        <div
          v-if="aiConfigPanelInitialized"
          class="ai-config-overlay"
          :class="{ 'panel-hidden': !showAiConfigPanel }"
          @click.self="handleAiConfigPanelClose"
        >
          <Transition name="panel-scale" appear>
            <div v-show="showAiConfigPanel" class="ai-config-container">
              <AiAnalysisConfigPanel
                ref="aiConfigPanelRef"
                :pet-info="currentPetInfo"
                :weight-records="weightRecords"
                :visible="showAiConfigPanel"
                analysis-type="weight"
                @close="handleAiConfigPanelClose"
                @open-settings="handleOpenSettings"
                @open-history="handleOpenHistory"
                @start-analysis="handleStartAnalysis"
              />
            </div>
          </Transition>
        </div>
      </Transition>



      <!-- AI分析结果面板 -->
      <Transition name="panel-fade" appear>
        <div v-if="showAiAnalysisDialog" class="analysis-report-panel">
          <Transition name="panel-scale" appear>
            <div v-if="showAiAnalysisDialog" class="analysis-report-container">
              <ProfessionalAnalysisReport
                ref="professionalAnalysisReportRef"
                :pet-info="currentPetInfo"
                :analysis-text="getAnalysisText(aiAnalysisResult)"
                :metadata="getAnalysisMetadata(aiAnalysisResult)"
                :prompt-data="aiAnalysisPromptData"
                :is-streaming="aiAnalyzing"
                :typing-speed="0"
                :saving-report="savingReport"
                analysis-type="weight"
                report-title="AI体重分析报告"
                report-subtitle="宠物体重健康评估与建议"
                @close="handleAnalysisReportClose"
                @save="saveAnalysisReport"
                @export="exportAiAnalysis"
              />
            </div>
          </Transition>
        </div>
      </Transition>

      <!-- AI分析历史记录管理面板 -->
      <Transition name="panel-fade" appear>
        <div
          v-if="showAnalysisHistoryManager"
          class="history-overlay"
          @click.self="showAnalysisHistoryManager = false"
        >
          <Transition name="panel-scale" appear>
            <div v-if="showAnalysisHistoryManager" class="history-container">
              <AnalysisHistoryManager
                initial-filter="weight"
                @close="showAnalysisHistoryManager = false"
              />
            </div>
          </Transition>
        </div>
      </Transition>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, computed, onMounted, watch, nextTick } from 'vue';
import { useRouter } from 'vue-router';
import { ElMessage, ElMessageBox } from 'element-plus';
import { Plus, Delete, Edit, ScaleToOriginal, TrendCharts, DataAnalysis, Calendar, ArrowUp, ArrowDown, ArrowLeft, ArrowRight, RefreshRight, User, Timer, Download, Upload, DocumentAdd, Document, Loading, Close, UploadFilled } from '@element-plus/icons-vue';
import PageHeaderBar from '@/components/common/PageHeaderBar.vue';
import ExportDialog from '@/components/export/ExportDialog.vue';
import ImportDialog from '@/components/export/ImportDialog.vue';
import AiAnalysisConfigPanel from '@/components/ai/AiAnalysisConfigPanel.vue';
import AnalysisHistoryManager from '@/components/ai/AnalysisHistoryManager.vue';
import StreamingText from '@/components/common/StreamingText.vue';
import ProfessionalAnalysisReport from '@/components/ai/ProfessionalAnalysisReport.vue';
import AnalysisReportService from '@/services/analysisReportService.js';
import VChart from 'vue-echarts';
import { PhotoProvider, PhotoConsumer } from 'vue3-photo-preview';
import { usePetStore } from '@/stores/pet';
import { supabase } from '@/utils/supabase';
import { formatWeight as utilFormatWeight, globalSettings, convertWeight, loadSettings } from '@/utils/settings';
import { storageManager } from '@/services/storage';
import { RecordImageAdapter } from '@/services/weightImageAdapter';



const petStore = usePetStore();
const router = useRouter();

const weightRecords = ref<any[]>([]);
const selectedRecords = ref<any[]>([]);
const showDialog = ref(false);
const isEditing = ref(false);
const loading = ref(true); // 初始状态为加载中
const submitting = ref(false);
const formRef = ref();
const weightImageUploadRef = ref();

// 导出导入对话框状态
const showExportDialog = ref(false);
const showImportDialog = ref(false);

// 时间维度切换相关状态
const timeDimension = ref<'month' | 'quarter' | 'year'>('month');
const currentDate = ref(new Date());

// 时间选择器相关状态
const showTimePicker = ref(false);
const tempSelectedDate = ref('');
const tempSelectedYear = ref(new Date().getFullYear());
const tempSelectedQuarter = ref(Math.floor(new Date().getMonth() / 3) + 1);

// 选中的日期（用于图表点击定位）
const selectedDate = ref('');
const selectedDateType = ref<'day' | 'month'>('day');

// 分页相关状态
const currentPage = ref(1);
const pageSize = ref(20); // 默认每页20条
const showPageSizeDialog = ref(false);
const tempPageSize = ref(20);





// 排序配置
const sortConfig = ref({
  field: 'date' as 'date' | 'weight',
  order: 'desc' as 'asc' | 'desc'
});

const weightForm = ref({
  weight: null as number | null,
  date: '',
  notes: '',
  images: [] as any[]
});

const editingRecord = ref<any>(null);

// AI分析相关状态
const aiAnalyzing = ref(false);
const aiAnalysisResult = ref(null);
const aiAnalysisPromptData = ref({});
const showAiAnalysisDialog = ref(false);
const showAiConfigPanel = ref(false);
const showAnalysisHistoryManager = ref(false);
const aiConfigPanelRef = ref();
const professionalAnalysisReportRef = ref();
const aiModelReady = ref(false);
const savingReport = ref(false);
// 跟踪是否从配置面板启动的分析，用于决定关闭报告面板时是否恢复配置面板
const analysisStartedFromConfig = ref(false);
// 跟踪配置面板是否已经初始化过，用于保持状态
const aiConfigPanelInitialized = ref(false);

const currentPetId = computed(() => {
  // 优先使用petStore中的currentPetId，如果没有则从localStorage获取
  return petStore.currentPetId || localStorage.getItem('currentPetId');
});

// 当前宠物信息
const currentPetInfo = computed(() => {
  if (!currentPetId.value) return {};
  return petStore.pets.find(pet => pet.id === currentPetId.value) || {};
});

// 当前时间段标题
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

// 是否可以导航到下一个时间段
const canNavigateToNext = computed(() => {
  const now = new Date();
  const current = currentDate.value;

  switch (timeDimension.value) {
    case 'month':
      return current.getFullYear() < now.getFullYear() ||
             (current.getFullYear() === now.getFullYear() && current.getMonth() < now.getMonth());
    case 'quarter':
      const currentQuarter = Math.floor(current.getMonth() / 3) + 1;
      const nowQuarter = Math.floor(now.getMonth() / 3) + 1;
      return current.getFullYear() < now.getFullYear() ||
             (current.getFullYear() === now.getFullYear() && currentQuarter < nowQuarter);
    case 'year':
      return current.getFullYear() < now.getFullYear();
    default:
      return false;
  }
});





// 计算当前时间段的范围
const currentPeriodRange = computed(() => {
  const now = new Date(currentDate.value);
  let startDate: Date, endDate: Date;

  switch (timeDimension.value) {
    case 'month':
      // 当前月
      startDate = new Date(now.getFullYear(), now.getMonth(), 1);
      endDate = new Date(now.getFullYear(), now.getMonth() + 1, 0);
      break;
    case 'quarter':
      // 当前季度
      const currentQuarter = Math.floor(now.getMonth() / 3);
      startDate = new Date(now.getFullYear(), currentQuarter * 3, 1);
      endDate = new Date(now.getFullYear(), currentQuarter * 3 + 3, 0);
      break;
    case 'year':
      // 当前年
      startDate = new Date(now.getFullYear(), 0, 1);
      endDate = new Date(now.getFullYear(), 11, 31);
      break;
    default:
      // 默认返回当前月
      startDate = new Date(now.getFullYear(), now.getMonth(), 1);
      endDate = new Date(now.getFullYear(), now.getMonth() + 1, 0);
  }

  return {
    start: startDate,
    end: endDate
  };
});

// 筛选当前时间段的数据
// 筛选当前时间段的数据（用于图表）
const filteredWeightRecords = computed(() => {
  const { start, end } = currentPeriodRange.value;

  return weightRecords.value.filter(record => {
    const recordDate = new Date(record.date || record.created_at);
    return recordDate >= start && recordDate <= end;
  });
});

// 显示在表格中的数据（在时间段基础上再按selectedDate筛选）
const displayedWeightRecords = computed(() => {
  let filtered = filteredWeightRecords.value;

  // 如果有选中的日期，进一步筛选
  if (selectedDate.value) {
    filtered = filtered.filter(record => {
      const recordDate = new Date(record.date || record.created_at);

      if (selectedDateType.value === 'day') {
        // 按日筛选：比较年月日
        const targetDate = new Date(selectedDate.value);
        return recordDate.getFullYear() === targetDate.getFullYear() &&
               recordDate.getMonth() === targetDate.getMonth() &&
               recordDate.getDate() === targetDate.getDate();
      } else {
        // 按月筛选：比较年月
        const [year, month] = selectedDate.value.split('/');
        return recordDate.getFullYear() === parseInt(year) &&
               recordDate.getMonth() === parseInt(month) - 1; // 月份从0开始
      }
    });
  }

  return filtered;
});
const weightUnitDisplay = computed(() => {
  console.log('当前体重单位设置:', globalSettings.weightUnit);
  return globalSettings.weightUnit || 'kg';
});

// 所有排序后的体重记录（基于显示的记录，不分页）
const allSortedWeightRecords = computed(() => {
  if (!displayedWeightRecords.value.length) return [];

  const records = [...displayedWeightRecords.value];

  return records.sort((a, b) => {
    let valueA, valueB;

    if (sortConfig.value.field === 'date') {
      valueA = new Date(a.date || a.created_at).getTime();
      valueB = new Date(b.date || b.created_at).getTime();
    } else {
      valueA = a.weight;
      valueB = b.weight;
    }

    if (sortConfig.value.order === 'asc') {
      return valueA - valueB;
    } else {
      return valueB - valueA;
    }
  });
});

// 分页后的体重记录（用于表格显示）
const sortedWeightRecords = computed(() => {
  const allRecords = allSortedWeightRecords.value;
  if (!allRecords.length) return [];

  const start = (currentPage.value - 1) * pageSize.value;
  const end = start + pageSize.value;
  return allRecords.slice(start, end);
});

// 总记录数
const totalRecords = computed(() => allSortedWeightRecords.value.length);



// 计算属性 - 基于筛选后的数据
const latestWeightRecord = computed(() => {
  if (!filteredWeightRecords.value.length) return null;
  return filteredWeightRecords.value
    .sort((a, b) => new Date(b.date || b.created_at).getTime() - new Date(a.date || a.created_at).getTime())[0];
});

const latestWeight = computed(() => {
  if (!latestWeightRecord.value) return '未记录';
  return formatWeight(latestWeightRecord.value.weight);
});

const latestWeightValue = computed(() => {
  if (!latestWeightRecord.value) return null;
  return convertWeight(latestWeightRecord.value.weight, 'g', 'kg').toFixed(1);
});

const weightTrend = computed(() => {
  if (filteredWeightRecords.value.length < 2) return '数据不足';

  const sorted = [...filteredWeightRecords.value]
    .sort((a, b) => new Date(a.date || a.created_at).getTime() - new Date(b.date || b.created_at).getTime());

  const latest = sorted[sorted.length - 1]?.weight;
  const previous = sorted[sorted.length - 2]?.weight;

  if (!latest || !previous) return '数据不足';

  const diff = latest - previous;
  if (Math.abs(diff) < 0.1) return '稳定';
  return diff > 0 ? '上升' : '下降';
});

const weightTrendClass = computed(() => {
  const trend = weightTrend.value;
  if (trend === '上升') return 'trend-up';
  if (trend === '下降') return 'trend-down';
  return 'trend-stable';
});

const weightTrendDescription = computed(() => {
  if (filteredWeightRecords.value.length < 2) return '需要更多数据';

  const sorted = [...filteredWeightRecords.value]
    .sort((a, b) => new Date(a.date || a.created_at).getTime() - new Date(b.date || b.created_at).getTime());

  const latest = sorted[sorted.length - 1]?.weight;
  const previous = sorted[sorted.length - 2]?.weight;

  if (!latest || !previous) return '数据异常';

  const diff = Math.abs(latest - previous);
  const convertedDiff = convertWeight(diff, 'g', globalSettings.weightUnit);
  return `变化 ${convertedDiff.toFixed(1)} ${globalSettings.weightUnit}`;
});

const weightRange = computed(() => {
  if (!filteredWeightRecords.value.length) return '无数据';

  const weights = filteredWeightRecords.value.map(r => r.weight);
  const max = Math.max(...weights);
  const min = Math.min(...weights);

  return `${formatWeight(min)} - ${formatWeight(max)}`;
});

// 平均体重
const averageWeight = computed(() => {
  if (!filteredWeightRecords.value.length) return '无数据';

  const weights = filteredWeightRecords.value.map(r => r.weight);
  const sum = weights.reduce((acc, weight) => acc + weight, 0);
  const average = sum / weights.length;

  // 对平均值进行四舍五入，避免显示过多小数位
  const roundedAverage = Math.round(average);

  return formatWeight(roundedAverage);
});

// 上次称重时间
const lastWeighingTime = computed(() => {
  if (!latestWeightRecord.value) return '未记录';

  const lastDate = new Date(latestWeightRecord.value.date || latestWeightRecord.value.created_at);
  const now = new Date();
  const diffTime = now.getTime() - lastDate.getTime();
  const diffDays = Math.floor(diffTime / (1000 * 60 * 60 * 24));

  if (diffDays === 0) return '今天';
  if (diffDays === 1) return '昨天';
  if (diffDays < 7) return `${diffDays}天前`;
  if (diffDays < 30) return `${Math.floor(diffDays / 7)}周前`;
  return `${Math.floor(diffDays / 30)}个月前`;
});

// 总体变化（首次记录到最新记录的差值）
const totalWeightChange = computed(() => {
  if (!weightRecords.value.length) return { value: '无数据', trend: 'stable' };
  if (weightRecords.value.length < 2) return { value: '数据不足', trend: 'stable' };

  // 获取所有记录并按时间排序
  const sortedRecords = [...weightRecords.value].sort((a, b) =>
    new Date(a.date || a.created_at).getTime() - new Date(b.date || b.created_at).getTime()
  );

  const firstRecord = sortedRecords[0];
  const latestRecord = sortedRecords[sortedRecords.length - 1];

  // 计算差值
  const difference = latestRecord.weight - firstRecord.weight;
  const convertedDiff = convertWeight(Math.abs(difference), 'g', globalSettings.weightUnit);

  let trend: 'up' | 'down' | 'stable';
  let value: string;

  // 当体重变化很小时（小于100g），用克为单位显示更精确
  const shouldUseGrams = Math.abs(difference) < 100;

  if (difference > 0) {
    trend = 'up';
    if (shouldUseGrams) {
      value = `+${Math.abs(difference).toFixed(0)}g`;
    } else {
      value = `+${convertedDiff.toFixed(1)} ${globalSettings.weightUnit}`;
    }
  } else if (difference < 0) {
    trend = 'down';
    if (shouldUseGrams) {
      value = `-${Math.abs(difference).toFixed(0)}g`;
    } else {
      value = `-${convertedDiff.toFixed(1)} ${globalSettings.weightUnit}`;
    }
  } else {
    trend = 'stable';
    value = `0g`;
  }

  return { value, trend };
});

// 当前时间段统计标题
const currentPeriodStatTitle = computed(() => {
  switch (timeDimension.value) {
    case 'month':
      return '本月记录次数';
    case 'quarter':
      return '本季度记录次数';
    case 'year':
      return '本年记录次数';
    default:
      return '当前记录次数';
  }
});

// 获取上一个时间段的数据
const getPreviousPeriodData = () => {
  const now = new Date(currentDate.value);
  let startDate: Date, endDate: Date;

  switch (timeDimension.value) {
    case 'month':
      // 上个月
      startDate = new Date(now.getFullYear(), now.getMonth() - 1, 1);
      endDate = new Date(now.getFullYear(), now.getMonth(), 0);
      break;
    case 'quarter':
      // 上个季度
      const currentQuarter = Math.floor(now.getMonth() / 3);
      const prevQuarter = currentQuarter - 1;
      if (prevQuarter < 0) {
        // 去年第四季度
        startDate = new Date(now.getFullYear() - 1, 9, 1);
        endDate = new Date(now.getFullYear() - 1, 11, 31);
      } else {
        startDate = new Date(now.getFullYear(), prevQuarter * 3, 1);
        endDate = new Date(now.getFullYear(), prevQuarter * 3 + 3, 0);
      }
      break;
    case 'year':
      // 去年
      startDate = new Date(now.getFullYear() - 1, 0, 1);
      endDate = new Date(now.getFullYear() - 1, 11, 31);
      break;
    default:
      return [];
  }

  return weightRecords.value.filter(record => {
    const recordDate = new Date(record.date || record.created_at);
    return recordDate >= startDate && recordDate <= endDate;
  });
};

// 体重变化对比
const weightChangeComparison = computed(() => {
  const currentPeriodRecords = filteredWeightRecords.value;
  const previousPeriodRecords = getPreviousPeriodData();

  // 获取时间段描述
  const getPeriodDescription = () => {
    switch (timeDimension.value) {
      case 'month':
        return '较上月';
      case 'quarter':
        return '较上季度';
      case 'year':
        return '较去年';
      default:
        return '较上期';
    }
  };

  if (currentPeriodRecords.length === 0) {
    return { value: '无数据', trend: 'stable', period: getPeriodDescription() };
  }

  if (previousPeriodRecords.length === 0) {
    return { value: '无对比', trend: 'stable', period: getPeriodDescription() };
  }

  // 获取当前时间段最新的体重记录
  const currentSorted = [...currentPeriodRecords].sort((a, b) =>
    new Date(b.date || b.created_at).getTime() - new Date(a.date || a.created_at).getTime()
  );
  const currentLatestWeight = currentSorted[0].weight;

  // 获取上个时间段最后的体重记录
  const previousSorted = [...previousPeriodRecords].sort((a, b) =>
    new Date(b.date || b.created_at).getTime() - new Date(a.date || a.created_at).getTime()
  );
  const previousLatestWeight = previousSorted[0].weight;

  // 计算差值（当前时间段最新记录 - 上个时间段最后记录）
  const difference = currentLatestWeight - previousLatestWeight;
  const convertedDiff = convertWeight(Math.abs(difference), 'g', globalSettings.weightUnit);



  let trend: 'up' | 'down' | 'stable';
  let value: string;

  // 直接显示体重变化数据，不使用"稳定"等总结文本
  if (difference > 0) {
    trend = 'up';
    value = `+${convertedDiff.toFixed(1)} ${globalSettings.weightUnit}`;
  } else if (difference < 0) {
    trend = 'down';
    value = `-${convertedDiff.toFixed(1)} ${globalSettings.weightUnit}`;
  } else {
    // 完全相等的情况，显示0变化
    trend = 'stable';
    value = `0.0 ${globalSettings.weightUnit}`;
  }

  return { value, trend, period: getPeriodDescription() };
});

// 生成图表数据的函数
const generateChartData = () => {
  const { start, end } = currentPeriodRange.value;
  const records = filteredWeightRecords.value;

  if (!records.length) {
    return { labels: [], data: [] };
  }

  switch (timeDimension.value) {
    case 'month':
      return generateMonthData(start, end, records);
    case 'quarter':
      return generateQuarterData(start, end, records);
    case 'year':
      return generateYearData(start, end, records);
    default:
      return { labels: [], data: [] };
  }
};

// 生成月视图数据（每天）
const generateMonthData = (start: Date, end: Date, records: any[]) => {
  const labels: string[] = [];
  const data: (number | null)[] = [];

  // 获取当月的天数
  const year = start.getFullYear();
  const month = start.getMonth();
  const daysInMonth = new Date(year, month + 1, 0).getDate();

  // 获取所有历史数据，按时间排序
  const allRecords = weightRecords.value
    .sort((a, b) => new Date(a.date || a.created_at).getTime() - new Date(b.date || b.created_at).getTime());

  let lastKnownWeight: number | null = null;

  // 为当月每一天生成数据
  for (let day = 1; day <= daysInMonth; day++) {
    const currentDate = new Date(year, month, day);
    labels.push(`${day}日`);

    // 查找当天的记录（取最后一条记录）
    const dayRecords = records.filter(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate.getDate() === day &&
             recordDate.getMonth() === month &&
             recordDate.getFullYear() === year;
    });

    if (dayRecords.length > 0) {
      // 如果有多条记录，取最后一条
      const latestRecord = dayRecords.sort((a, b) =>
        new Date(b.date || b.created_at).getTime() - new Date(a.date || a.created_at).getTime()
      )[0];
      const convertedWeight = convertWeight(latestRecord.weight, 'g', globalSettings.weightUnit);
      data.push(convertedWeight);
      lastKnownWeight = convertedWeight;
    } else {
      // 如果当天没有记录，查找最近的历史数据
      const currentDayDate = new Date(year, month, day);
      const previousRecords = allRecords.filter(record => {
        const recordDate = new Date(record.date || record.created_at);
        return recordDate < currentDayDate;
      });

      if (previousRecords.length > 0) {
        // 使用最近的历史数据
        const latestRecord = previousRecords[previousRecords.length - 1];
        const convertedWeight = convertWeight(latestRecord.weight, 'g', globalSettings.weightUnit);
        data.push(convertedWeight);
        lastKnownWeight = convertedWeight;
      } else if (lastKnownWeight !== null) {
        // 如果没有历史数据但有之前的已知数据，使用之前的数据
        data.push(lastKnownWeight);
      } else {
        // 完全没有数据的情况
        data.push(null);
      }
    }
  }

  return { labels, data };
};

// 生成季度视图数据（每月）
const generateQuarterData = (start: Date, end: Date, records: any[]) => {
  const labels: string[] = [];
  const data: (number | null)[] = [];
  const startMonth = start.getMonth();
  const endMonth = end.getMonth();
  const year = start.getFullYear();

  // 找到第一个有记录的月份的数据作为基准
  let baselineWeight: number | null = null;

  for (let month = startMonth; month <= endMonth; month++) {
    const monthRecords = records.filter(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate.getMonth() === month && recordDate.getFullYear() === year;
    });

    if (monthRecords.length > 0 && baselineWeight === null) {
      const avgWeight = monthRecords.reduce((sum, record) => sum + record.weight, 0) / monthRecords.length;
      baselineWeight = convertWeight(avgWeight, 'g', globalSettings.weightUnit);
      break;
    }
  }

  for (let month = startMonth; month <= endMonth; month++) {
    labels.push(`${month + 1}月`);

    // 查找当月的记录
    const monthRecords = records.filter(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate.getMonth() === month && recordDate.getFullYear() === year;
    });

    if (monthRecords.length > 0) {
      // 计算当月平均体重
      const avgWeight = monthRecords.reduce((sum, record) => sum + record.weight, 0) / monthRecords.length;
      const convertedWeight = convertWeight(avgWeight, 'g', globalSettings.weightUnit);
      data.push(convertedWeight);
    } else {
      // 没有当月数据，如果还没有找到基准值则使用null，否则使用基准值
      data.push(baselineWeight);
    }
  }

  return { labels, data };
};

// 生成年视图数据（每月）
const generateYearData = (start: Date, end: Date, records: any[]) => {
  const labels: string[] = [];
  const data: (number | null)[] = [];
  const year = start.getFullYear();

  // 找到第一个有记录的月份的数据作为基准
  let baselineWeight: number | null = null;

  for (let month = 0; month < 12; month++) {
    const monthRecords = records.filter(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate.getMonth() === month && recordDate.getFullYear() === year;
    });

    if (monthRecords.length > 0 && baselineWeight === null) {
      const avgWeight = monthRecords.reduce((sum, record) => sum + record.weight, 0) / monthRecords.length;
      baselineWeight = convertWeight(avgWeight, 'g', globalSettings.weightUnit);
      break;
    }
  }

  for (let month = 0; month < 12; month++) {
    labels.push(`${month + 1}月`);

    // 查找当月的记录
    const monthRecords = records.filter(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate.getMonth() === month && recordDate.getFullYear() === year;
    });

    if (monthRecords.length > 0) {
      // 计算当月平均体重
      const avgWeight = monthRecords.reduce((sum, record) => sum + record.weight, 0) / monthRecords.length;
      const convertedWeight = convertWeight(avgWeight, 'g', globalSettings.weightUnit);
      data.push(convertedWeight);
    } else {
      // 没有当月数据，如果还没有找到基准值则使用null，否则使用基准值
      data.push(baselineWeight);
    }
  }

  return { labels, data };
};

// ECharts图表配置
const chartOption = computed(() => {
  if (!filteredWeightRecords.value.length) {
    return {
      title: {
        text: '暂无数据',
        left: 'center',
        top: 'middle',
        textStyle: {
          fontSize: 16,
          color: '#909399'
        }
      }
    };
  }

  // 根据时间维度生成图表数据
  const chartData = generateChartData();

  return {
    title: {
      text: '体重变化趋势',
      left: 'center',
      top: 20,
      textStyle: {
        fontSize: 18,
        fontWeight: '600',
        color: '#303133'
      }
    },
    tooltip: {
      trigger: 'axis',
      backgroundColor: 'rgba(0, 0, 0, 0.8)',
      borderColor: '#67C23A',
      borderWidth: 1,
      textStyle: {
        color: '#ffffff'
      },
      formatter: (params: any) => {
        const point = params[0];
        const currentWeight = parseFloat(point.value);

        // 查找前一个数据点来计算变化
        const currentIndex = chartData.labels.findIndex(label => label === point.name);
        let changeText = '';

        if (currentIndex > 0 && chartData.data[currentIndex - 1] !== null) {
          const previousWeight = parseFloat(String(chartData.data[currentIndex - 1]));
          const change = currentWeight - previousWeight;
          const changeIcon = change > 0 ? '📈' : change < 0 ? '📉' : '➡️';
          const changeColor = change > 0 ? '#F56C6C' : change < 0 ? '#67C23A' : '#909399';
          changeText = `<div style="color: ${changeColor};">${changeIcon} 变化: ${change > 0 ? '+' : ''}${change.toFixed(1)} ${globalSettings.weightUnit}</div>`;
        }

        // 根据时间维度生成不同的提示信息
        let interactionHint = '';
        if (timeDimension.value === 'month') {
          interactionHint = '💡 单击定位记录 | 双击查看详情';
        } else {
          interactionHint = '💡 单击定位记录 | 双击切换到月视图';
        }

        return `<div style="padding: 8px;">
          <div style="margin-bottom: 8px; font-weight: 600; font-size: 14px;">${point.name}</div>
          <div style="color: #67C23A; margin-bottom: 4px;">🏋️ 体重: ${currentWeight.toFixed(1)} ${globalSettings.weightUnit}</div>
          ${changeText}
          <div style="color: #909399; font-size: 12px; margin-top: 6px; border-top: 1px solid #333; padding-top: 4px;">${interactionHint}</div>
        </div>`;
      }
    },
    grid: {
      left: '10%',
      right: '5%',
      bottom: '15%',
      top: '25%',
      containLabel: false
    },
    xAxis: {
      type: 'category',
      data: chartData.labels,
      axisLine: {
        lineStyle: {
          color: '#E4E7ED'
        }
      },
      axisTick: {
        show: false
      },
      axisLabel: {
        fontSize: 12,
        color: '#909399',
        margin: 12
      }
    },
    yAxis: {
      type: 'value',
      name: `体重 (${globalSettings.weightUnit})`,
      nameLocation: 'middle',
      nameGap: 50,
      nameTextStyle: {
        fontSize: 14,
        color: '#606266',
        fontWeight: '500'
      },
      axisLine: {
        show: false
      },
      axisTick: {
        show: false
      },
      splitLine: {
        lineStyle: {
          color: '#F2F6FC',
          type: 'dashed'
        }
      },
      axisLabel: {
        fontSize: 12,
        color: '#909399',
        formatter: (value: number) => `${value.toFixed(1)}`
      }
    },
    series: [
      {
        name: `体重 (${globalSettings.weightUnit})`,
        type: 'line',
        data: chartData.data,
        smooth: true,
        symbol: 'circle',
        symbolSize: 8,
        connectNulls: true,
        lineStyle: {
          width: 4,
          color: {
            type: 'linear',
            x: 0,
            y: 0,
            x2: 1,
            y2: 0,
            colorStops: [
              { offset: 0, color: '#67C23A' },
              { offset: 0.5, color: '#409EFF' },
              { offset: 1, color: '#E6A23C' }
            ]
          },
          shadowColor: 'rgba(103, 194, 58, 0.4)',
          shadowBlur: 12,
          shadowOffsetY: 4
        },
        itemStyle: {
          color: '#67C23A',
          borderColor: '#ffffff',
          borderWidth: 3,
          shadowColor: 'rgba(103, 194, 58, 0.5)',
          shadowBlur: 10
        },
        areaStyle: {
          color: {
            type: 'linear',
            x: 0,
            y: 0,
            x2: 0,
            y2: 1,
            colorStops: [
              {
                offset: 0,
                color: 'rgba(103, 194, 58, 0.3)'
              },
              {
                offset: 0.3,
                color: 'rgba(64, 158, 255, 0.2)'
              },
              {
                offset: 0.7,
                color: 'rgba(230, 162, 60, 0.1)'
              },
              {
                offset: 1,
                color: 'rgba(103, 194, 58, 0.02)'
              }
            ]
          }
        },
        emphasis: {
          focus: 'series',
          itemStyle: {
            shadowBlur: 20,
            shadowColor: 'rgba(103, 194, 58, 0.8)',
            scale: 1.3,
            borderWidth: 4,
            borderColor: '#ffffff'
          },
          lineStyle: {
            width: 6,
            shadowBlur: 15,
            shadowColor: 'rgba(103, 194, 58, 0.6)'
          }
        },
        animationDuration: 2000,
        animationEasing: 'cubicOut'
      }
    ]
  };
});

// 表单验证规则
const rules = {
  weight: [
    { required: true, message: '请输入体重', trigger: 'blur' },
    {
      validator: (rule: any, value: any, callback: any) => {
        if (value === null || value === undefined || value === '') {
          callback(new Error('请输入体重'));
        } else if (typeof value !== 'number' || value <= 0) {
          callback(new Error('体重必须大于0'));
        } else {
          callback();
        }
      },
      trigger: 'blur'
    }
  ],
  date: [
    { required: true, message: '请选择日期', trigger: 'change' }
  ]
};

// 方法
function formatWeight(weight: number): string {
  return utilFormatWeight(weight);
}

function formatDate(date: string): string {
  const dateObj = new Date(date);
  
  // 表格中始终显示完整的日期时间格式
  return dateObj.toLocaleDateString('zh-CN', {
    year: 'numeric',
    month: 'numeric',
    day: 'numeric'
  });
}

function formatFullDateTime(date: string): string {
  return new Date(date).toLocaleString('zh-CN');
}

function tableRowClassName({ rowIndex }: { rowIndex: number }): string {
  return rowIndex % 2 === 0 ? 'even-row' : 'odd-row';
}

async function fetchWeightRecords() {
  if (!currentPetId.value) {
    console.log('当前没有选中的宠物，清空体重记录');
    weightRecords.value = [];
    return;
  }

  loading.value = true;
  const startTime = Date.now();

  try {
    const { data, error } = await supabase
      .from('weight_records')
      .select('*')
      .eq('pet_id', currentPetId.value)
      .order('date', { ascending: false });

    if (error) throw error;

    const newRecords = data || [];

    // 只有在成功获取数据时才更新记录
    weightRecords.value = newRecords;

    // 确保最小加载时间，避免闪烁
    const elapsedTime = Date.now() - startTime;
    const minLoadingTime = 500; // 最小加载时间500ms

    if (elapsedTime < minLoadingTime) {
      await new Promise(resolve => setTimeout(resolve, minLoadingTime - elapsedTime));
    }
  } catch (error) {
    console.error('获取体重记录失败:', error);
    ElMessage.error('获取体重记录失败');
    // 发生错误时不清空现有数据，保护用户数据
  } finally {
    loading.value = false;
  }
}

function openAddDialog() {
  isEditing.value = false;
  editingRecord.value = null;
  weightForm.value = {
    weight: null,
    date: new Date().toISOString().slice(0, 19),
    notes: '',
    images: []
  };
  showDialog.value = true;
}

function openEditDialog(record: any) {
  isEditing.value = true;
  editingRecord.value = record;

  // 使用RecordImageAdapter处理图片数据
  let images = [];
  try {
    const adapterImages = RecordImageAdapter.getImages(record, 'weight');
    images = adapterImages.map(img => ({
      preview: img.url,
      url: img.url,
      path: img.path,
      storage: img.storage,
      migrated: img.migrated,
      needsUrlGeneration: img.needsUrlGeneration,
      uploading: false,
      progress: 100
    }));

    // 异步处理S3图片URL
    processEditDialogS3Images(images);
  } catch (error) {
    console.error('使用适配器获取图片失败，降级到原有逻辑:', error);

    // 降级到原有逻辑
    // 处理主图片
    if (record.s3_image_path) {
      images.push({
        preview: record.s3_image_path,
        url: record.s3_image_path,
        uploading: false,
        progress: 100,
        isS3: true,
        path: record.s3_image_path
      });
    } else if (record.image_url) {
      images.push({
        preview: record.image_url,
        url: record.image_url,
        uploading: false,
        progress: 100
      });
    }

    // 处理额外图片
    const additionalImages = record.s3_additional_images || record.additional_images;
    if (additionalImages) {
      try {
        const additionalUrls = JSON.parse(additionalImages);
        if (Array.isArray(additionalUrls)) {
          additionalUrls.forEach(path => {
            if (record.s3_additional_images) {
              images.push({
                preview: path,
                url: path,
                uploading: false,
                progress: 100,
                isS3: true,
                path: path
              });
            } else {
              images.push({
                preview: path,
                url: path,
                uploading: false,
                progress: 100
              });
            }
          });
        }
      } catch (error) {
        console.error('解析额外图片数据失败:', error);
      }
    }

    // 异步处理S3图片URL
    processEditDialogS3Images(images);
  }

  weightForm.value = {
    weight: convertWeight(record.weight, 'g', globalSettings.weightUnit),
    date: record.date || record.created_at,
    notes: record.notes || '',
    images: images
  };
  showDialog.value = true;
}

function resetForm() {
  if (formRef.value) {
    formRef.value.resetFields();
  }
  weightForm.value = {
    weight: null,
    date: '',
    notes: '',
    images: []
  };
  isEditing.value = false;
  editingRecord.value = null;
}

// 图片上传相关方法
function triggerWeightImageUpload() {
  if (weightForm.value.images.length >= 3) {
    ElMessage.warning('最多只能上传3张图片');
    return;
  }
  weightImageUploadRef.value?.click();
}

function removeWeightImage(index: number) {
  weightForm.value.images.splice(index, 1);
}

// 生成文件唯一ID
function generateFileId(file: File): string {
  return `${file.name}_${file.size}_${file.lastModified}`;
}

async function handleWeightImageUpload(event: Event) {
  const target = event.target as HTMLInputElement;
  const files = target.files;
  if (!files || files.length === 0) return;

  // 检查总数量限制
  const remainingSlots = 3 - weightForm.value.images.length;
  if (remainingSlots <= 0) {
    ElMessage.warning('最多只能上传3张图片');
    target.value = '';
    return;
  }

  // 处理文件
  const filesToProcess = Array.from(files).slice(0, remainingSlots).map(file => ({
    raw: file,
    uid: Date.now() + Math.random()
  }));

  // 验证文件
  const validFiles = [];
  for (const fileItem of filesToProcess) {
    const file = fileItem.raw;

    // 检查文件类型
    if (!['image/jpeg', 'image/jpg', 'image/png', 'image/webp'].includes(file.type)) {
      ElMessage.error(`文件 ${file.name} 格式不支持，请选择 JPG、PNG 或 WebP 格式的图片`);
      continue;
    }

    // 检查文件大小 (10MB)
    if (file.size > 10 * 1024 * 1024) {
      ElMessage.error(`文件 ${file.name} 大小超过10MB限制`);
      continue;
    }

    // 检查重复文件
    const fileId = generateFileId(file);
    const isDuplicate = weightForm.value.images.some(img =>
      img.fileId === fileId || (img.file && generateFileId(img.file) === fileId)
    );

    if (isDuplicate) {
      ElMessage.warning(`文件 ${file.name} 已存在，跳过重复上传`);
      continue;
    }

    validFiles.push(fileItem);
  }

  // 处理有效文件
  validFiles.forEach(fileItem => {
    const reader = new FileReader();
    reader.onload = (e) => {
      if (!e.target?.result) return;

      const fileId = generateFileId(fileItem.raw);
      const imageData = {
        file: fileItem.raw,
        preview: e.target.result as string,
        uploading: false,
        progress: 0,
        fileId: fileId
      };

      weightForm.value.images.push(imageData);
    };
    reader.readAsDataURL(fileItem.raw);
  });

  // 清空input
  target.value = '';
}

// 上传单张图片到存储
async function uploadWeightImageToStorage(file: File, userId: string) {
  if (!file) return null;

  try {
    // 使用StorageManager上传文件
    let preferredStrategy = 'supabase'; // 默认策略

    // 检查可用的存储策略
    const availableStrategies = storageManager.getAvailableStrategies();
    console.log('体重记录图片上传 - 可用的存储策略:', availableStrategies);

    if (availableStrategies.includes('binfen')) {
      preferredStrategy = 'binfen';
      console.log('选择缤纷云S3存储策略');
    } else if (availableStrategies.includes('123pan')) {
      preferredStrategy = '123pan';
      console.log('选择123云盘存储策略');
    } else {
      console.log('使用默认Supabase存储策略');
    }

    const uploadOptions = {
      userId: userId,
      prefix: 'weight-records',
      strategy: preferredStrategy
    };

    const uploadResult = await storageManager.upload(file, uploadOptions);
    console.log('体重记录图片上传结果:', uploadResult);
    console.log('上传结果URL类型:', typeof uploadResult.url, '值:', uploadResult.url);
    console.log('上传结果策略:', uploadResult.strategy, '存储类型:', uploadResult.storage_type);

    // 确保URL是完整的URL
    let finalUrl = uploadResult.url;
    console.log('原始上传结果URL:', finalUrl);

    if (finalUrl && !finalUrl.startsWith('http')) {
      console.log('检测到相对路径，尝试构建完整URL');
      // 如果是相对路径，需要根据存储类型构建完整URL
      if (uploadResult.storage_type === 'supabase' || uploadResult.strategy === 'supabase') {
        // Supabase存储的URL处理
        console.log('使用Supabase存储，构建公共URL');
        const { data } = supabase.storage.from('images').getPublicUrl(finalUrl);
        finalUrl = data.publicUrl;
        console.log('构建的Supabase公共URL:', finalUrl);
      } else if (uploadResult.storage_type === 'binfen_s3' || uploadResult.strategy === 'binfen') {
        // 缤纷云S3存储的URL处理
        const config = globalSettings?.storage?.binfenS3;
        if (config && config.endpoint && config.bucket) {
          const cleanEndpoint = config.endpoint.replace(/\/$/, '');
          const cleanPath = finalUrl.replace(/^\//, '');
          finalUrl = `${cleanEndpoint}/${config.bucket}/${cleanPath}`;
        } else {
          console.warn('缺少S3配置信息，无法构建URL');
        }
      } else {
        console.warn('收到相对路径URL，但存储类型未知:', uploadResult.storage_type, uploadResult.strategy);
      }
    }

    console.log('最终URL:', finalUrl);
    return {
      url: finalUrl,
      path: uploadResult.path,
      storage_type: uploadResult.storage_type || uploadResult.strategy,
      file_id: uploadResult.fileId
    };
  } catch (error) {
    console.error('体重记录图片上传失败:', error);
    throw error;
  }
}

async function submitForm() {
  if (!formRef.value) return;

  try {
    await formRef.value.validate();
    submitting.value = true;

    console.log('提交表单数据:', weightForm.value);
    console.log('体重字段类型:', typeof weightForm.value.weight, '值:', weightForm.value.weight);
    console.log('当前体重单位设置:', globalSettings.weightUnit);

    const weightInGrams = convertWeight(weightForm.value.weight!, globalSettings.weightUnit, 'g');
    console.log('转换后的体重(克):', weightInGrams);

    // 准备图片数据
    let imageData = {
      storage_type: 'supabase',
      image_url: null as string | null,
      additional_images: null as string | null,
      s3_image_path: null as string | null,
      s3_additional_images: null as string | null
    };

    // 如果有图片需要上传
    if (weightForm.value.images.length > 0) {
      // 获取用户ID，优先从petStore获取，如果没有则从supabase获取
      let userId = petStore.currentUser?.id;

      if (!userId) {
        // 尝试从supabase获取当前用户
        const { data: { user } } = await supabase.auth.getUser();
        userId = user?.id;
      }

      if (!userId) {
        throw new Error('用户未登录，无法上传图片');
      }

      const uploadResults = [];

      // 上传所有图片
      for (let i = 0; i < weightForm.value.images.length; i++) {
        const image = weightForm.value.images[i];
        if (image.file) {
          try {
            image.uploading = true;
            const result = await uploadWeightImageToStorage(image.file, userId);
            if (result) {
              uploadResults.push(result);
            }
            image.uploading = false;
          } catch (error) {
            console.error(`第${i + 1}张图片上传失败:`, error);
            image.uploading = false;
            // 继续上传其他图片
          }
        }
      }

      // 处理上传结果
      if (uploadResults.length > 0) {
        console.log('所有图片上传结果:', uploadResults);
        const firstResult = uploadResults[0];
        imageData.storage_type = firstResult.storage_type;

        if (firstResult.storage_type === 'binfen_s3') {
          imageData.s3_image_path = firstResult.path;
          if (uploadResults.length > 1) {
            imageData.s3_additional_images = JSON.stringify(uploadResults.slice(1).map(r => r.path));
          }
        } else {
          imageData.image_url = firstResult.url;
          if (uploadResults.length > 1) {
            imageData.additional_images = JSON.stringify(uploadResults.slice(1).map(r => r.url));
          }
        }
        console.log('最终图片数据:', imageData);
      }
    }

    if (isEditing.value && editingRecord.value) {
      const { error } = await supabase
        .from('weight_records')
        .update({
          weight: weightInGrams,
          date: weightForm.value.date,
          notes: weightForm.value.notes,
          ...imageData
        })
        .eq('id', editingRecord.value.id);

      if (error) throw error;
      ElMessage.success('体重记录更新成功');
    } else {
      const { error } = await supabase
        .from('weight_records')
        .insert({
          pet_id: currentPetId.value,
          weight: weightInGrams,
          date: weightForm.value.date,
          notes: weightForm.value.notes,
          ...imageData
        });

      if (error) throw error;
      ElMessage.success('体重记录添加成功');
    }

    showDialog.value = false;
    await fetchWeightRecords();
  } catch (error) {
    console.error('保存体重记录失败:', error);
    ElMessage.error('保存体重记录失败');
  } finally {
    submitting.value = false;
  }
}

async function deleteRecord(record: any) {
  try {
    await ElMessageBox.confirm('确定要删除这条体重记录吗？', '确认删除', {
      type: 'warning'
    });
    
    const { error } = await supabase
      .from('weight_records')
      .delete()
      .eq('id', record.id);
    
    if (error) throw error;
    
    ElMessage.success('删除成功');
    await fetchWeightRecords();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除体重记录失败:', error);
      ElMessage.error('删除失败');
    }
  }
}

// 图片URL缓存
const imageUrlCache = ref(new Map());

// 将S3路径转换为预签名URL
async function convertS3PathToUrl(path: string): Promise<string> {
  if (!path) return '';

  // 如果已经是完整URL，直接返回
  if (path.startsWith('http')) {
    return path;
  }

  try {
    // 尝试使用StorageManager获取预签名URL
    const realUrl = await storageManager.getUrl(path, 'binfen');
    return realUrl;
  } catch (storageError) {
    console.warn('StorageManager获取URL失败，尝试手动构建:', storageError);

    // 降级使用手动构建的公共URL
    const config = globalSettings?.storage?.binfenS3;
    if (config && config.endpoint && config.bucket) {
      let cleanEndpoint = config.endpoint.replace(/\/$/, '');

      // 确保endpoint包含协议
      if (!cleanEndpoint.startsWith('http://') && !cleanEndpoint.startsWith('https://')) {
        cleanEndpoint = `https://${cleanEndpoint}`;
      }

      const cleanPath = path.replace(/^\//, '');
      const fallbackUrl = `${cleanEndpoint}/${config.bucket}/${cleanPath}`;
      console.log('使用降级URL:', fallbackUrl);
      return fallbackUrl;
    }

    console.warn('缺少S3配置，无法转换路径为URL:', path);
    return path;
  }
}

// 获取记录的所有图片URL（同步版本，用于模板）
function getWeightRecordImages(record: any): string[] {
  const cacheKey = record.id;

  // 如果缓存中有，直接返回
  if (imageUrlCache.value.has(cacheKey)) {
    return imageUrlCache.value.get(cacheKey);
  }

  const images: string[] = [];

  // 处理主图片 - 先返回占位符，异步获取真实URL
  if (record.s3_image_path) {
    images.push(record.s3_image_path); // 先用路径作为占位符
    // 异步获取真实URL
    processS3ImageUrl(record, record.s3_image_path, 0);
  } else if (record.image_url) {
    images.push(record.image_url);
  }

  // 处理额外图片
  const additionalImages = record.s3_additional_images || record.additional_images;
  if (additionalImages) {
    try {
      const additionalUrls = JSON.parse(additionalImages);
      if (Array.isArray(additionalUrls)) {
        additionalUrls.forEach((path, index) => {
          if (record.s3_additional_images) {
            // S3路径，先用路径作为占位符，异步获取真实URL
            images.push(path);
            processS3ImageUrl(record, path, index + 1);
          } else {
            // Supabase URL，直接使用
            images.push(path);
          }
        });
      }
    } catch (error) {
      console.error('解析额外图片数据失败:', error);
    }
  }

  // 缓存结果
  imageUrlCache.value.set(cacheKey, images);
  return images;
}

// 异步处理S3图片URL
async function processS3ImageUrl(record: any, path: string, index: number) {
  try {
    const realUrl = await convertS3PathToUrl(path);
    const cacheKey = record.id;

    // 更新缓存中的URL
    if (imageUrlCache.value.has(cacheKey)) {
      const urls = imageUrlCache.value.get(cacheKey);
      if (urls && urls[index] === path) {
        urls[index] = realUrl;
        imageUrlCache.value.set(cacheKey, [...urls]); // 触发响应式更新
      }
    }
  } catch (error) {
    console.error('处理S3图片URL失败:', error);
  }
}

// 异步处理编辑对话框中的S3图片URL
async function processEditDialogS3Images(images: any[]) {
  for (let i = 0; i < images.length; i++) {
    const image = images[i];

    // 检查是否需要处理S3图片URL
    if ((image.storage === 'binfen_s3' || image.isS3) && image.path && image.needsUrlGeneration !== false) {
      try {
        const realUrl = await convertS3PathToUrl(image.path);

        // 更新图片URL - 使用响应式更新
        Object.assign(image, {
          preview: realUrl,
          url: realUrl
        });

        // 强制触发响应式更新
        weightForm.value.images = [...weightForm.value.images];
      } catch (error) {
        console.error('编辑对话框处理S3图片URL失败:', error);

        // 降级使用手动构建的URL
        try {
          const fallbackUrl = RecordImageAdapter.generateS3Url(image.path);

          // 使用响应式更新
          Object.assign(image, {
            preview: fallbackUrl,
            url: fallbackUrl
          });

          // 强制触发响应式更新
          weightForm.value.images = [...weightForm.value.images];
        } catch (fallbackError) {
          console.error('编辑对话框降级URL生成失败:', fallbackError);
        }
      }
    }
  }
}



// 图片加载错误处理
function handleImageError(event: Event) {
  const img = event.target as HTMLImageElement;
  console.warn('图片加载失败:', img.src);
  // 可以设置默认图片或隐藏图片
  img.style.display = 'none';
}

// 图片加载成功处理
function handleImageLoad(event: Event) {
  const img = event.target as HTMLImageElement;
  img.style.display = 'block';
}

function handleSelectionChange(selection: any[]) {
  selectedRecords.value = selection;
}

// 处理排序
function handleSort(field: 'date' | 'weight', order: 'asc' | 'desc') {
  sortConfig.value = { field, order };
}

// 循环切换时间维度
const cyclePeriodDimension = () => {
  const dimensions = ['month', 'quarter', 'year'] as const;
  const currentIndex = dimensions.indexOf(timeDimension.value);
  const nextIndex = (currentIndex + 1) % dimensions.length;
  const nextDimension = dimensions[nextIndex];

  timeDimension.value = nextDimension;

  // 显示切换提示
  const dimensionNames = {
    month: '月',
    quarter: '季度',
    year: '年'
  };

  showMessage(`已切换到${dimensionNames[nextDimension]}视图`, 'success');
};

// 显示消息提示
const showMessage = (message: string, type: 'success' | 'info' | 'warning' | 'error' = 'info') => {
  ElMessage({
    message,
    type,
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

  showMessage(`已跳转到${dimensionNames[timeDimension.value]}`, 'success');
};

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
  showMessage(`已切换到${currentPeriodTitle.value}`, 'info');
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
  showMessage(`已切换到${currentPeriodTitle.value}`, 'info');
};

// 图表点击事件处理
const chartRef = ref();
const tableRef = ref();

const handleChartClick = (params: any) => {
  // 检查参数结构
  if (!params || !params.name) {
    return;
  }

  // 根据点击的日期标签定位到对应记录
  filterByDate(params.name);
};

// 图表双击事件处理
const handleChartDoubleClick = (params: any) => {
  // 检查参数结构和数据有效性
  if (!params || !params.name || params.value === null || params.value === undefined) {
    showMessage('该时间点没有记录数据', 'warning');
    return;
  }

  // 检查是否为有效的数据点（非基准值填充）
  if (!isValidDataPoint(params)) {
    showMessage('该数据点为基准值，无法导航', 'warning');
    return;
  }

  // 添加视觉反馈
  addChartClickFeedback(params);

  // 根据当前时间维度执行不同的导航逻辑
  switch (timeDimension.value) {
    case 'month':
      // 月视图：双击数据点跳转到该日期的记录详情
      handleMonthViewDoubleClick(params);
      break;
    case 'quarter':
      // 季度视图：双击月份数据点切换到该月份的月视图
      handleQuarterViewDoubleClick(params);
      break;
    case 'year':
      // 年视图：双击月份数据点切换到该月份的月视图
      handleYearViewDoubleClick(params);
      break;
  }
};

// 检查是否为有效的数据点（有实际记录，非基准值填充）
const isValidDataPoint = (params: any) => {
  const { start } = currentPeriodRange.value;
  const records = filteredWeightRecords.value;

  if (timeDimension.value === 'month') {
    // 月视图：检查该日期是否有实际记录
    const dayMatch = params.name.match(/(\d+)日/);
    if (!dayMatch) return false;

    const day = parseInt(dayMatch[1]);
    const year = start.getFullYear();
    const month = start.getMonth();

    return records.some(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate.getDate() === day &&
             recordDate.getMonth() === month &&
             recordDate.getFullYear() === year;
    });
  } else {
    // 季度/年视图：检查该月份是否有实际记录
    const monthMatch = params.name.match(/(\d+)月/);
    if (!monthMatch) return false;

    const month = parseInt(monthMatch[1]) - 1;
    const year = start.getFullYear();

    return records.some(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate.getMonth() === month &&
             recordDate.getFullYear() === year;
    });
  }
};

// 添加图表点击视觉反馈
const addChartClickFeedback = (params: any) => {
  // 简单的消息提示作为视觉反馈
  const feedbackMessage = timeDimension.value === 'month'
    ? `正在查看 ${params.name} 的记录详情...`
    : `正在切换到 ${params.name} 的月视图...`;

  showMessage(feedbackMessage, 'info');
};

// 月视图双击处理
const handleMonthViewDoubleClick = (params: any) => {
  // 在月视图中，双击数据点定位到该日期的记录并滚动到表格
  filterByDate(params.name);

  // 滚动到表格区域
  setTimeout(() => {
    const tableElement = document.querySelector('.weight-records-table');
    if (tableElement) {
      tableElement.scrollIntoView({ behavior: 'smooth', block: 'start' });
    }
  }, 100);

  showMessage(`已定位到 ${params.name} 的记录`, 'success');
};

// 季度视图双击处理
const handleQuarterViewDoubleClick = (params: any) => {
  // 解析月份标签（如"5月"）
  const monthMatch = params.name.match(/(\d+)月/);
  if (!monthMatch) return;

  const targetMonth = parseInt(monthMatch[1]) - 1; // 转换为0-based月份
  const currentYear = currentDate.value.getFullYear();

  // 切换到月视图
  timeDimension.value = 'month';

  // 设置目标日期为该月份
  currentDate.value = new Date(currentYear, targetMonth, 1);

  showMessage(`已切换到 ${currentYear}年${targetMonth + 1}月 的月视图`, 'success');
};

// 年视图双击处理
const handleYearViewDoubleClick = (params: any) => {
  // 解析月份标签（如"5月"）
  const monthMatch = params.name.match(/(\d+)月/);
  if (!monthMatch) return;

  const targetMonth = parseInt(monthMatch[1]) - 1; // 转换为0-based月份
  const currentYear = currentDate.value.getFullYear();

  // 切换到月视图
  timeDimension.value = 'month';

  // 设置目标日期为该月份
  currentDate.value = new Date(currentYear, targetMonth, 1);

  showMessage(`已切换到 ${currentYear}年${targetMonth + 1}月 的月视图`, 'success');
};

// 根据日期筛选并定位记录
const filterByDate = (dateLabel: string) => {
  // 将图表标签转换为实际日期
  const targetDate = convertLabelToDate(dateLabel);

  if (selectedDate.value === targetDate) {
    // 如果已经选中了这个日期，则取消筛选
    selectedDate.value = '';
    selectedDateType.value = 'day';
    showMessage('已取消日期筛选', 'info');
  } else {
    // 否则筛选该日期
    selectedDate.value = targetDate;
    showMessage(`已筛选 ${dateLabel} 的记录`, 'success');
  }

  // 滚动到表格顶部
  scrollToTableTop();
};

// 将图表标签转换为日期格式
const convertLabelToDate = (label: string): string => {
  const currentYear = currentDate.value.getFullYear();
  const currentMonth = currentDate.value.getMonth();

  if (timeDimension.value === 'month') {
    // 月视图：标签格式为 "1日", "2日" 等，按天筛选
    selectedDateType.value = 'day';
    const day = parseInt(label.replace('日', ''));
    // 返回ISO日期格式，便于Date构造函数解析
    return `${currentYear}-${(currentMonth + 1).toString().padStart(2, '0')}-${day.toString().padStart(2, '0')}`;
  } else if (timeDimension.value === 'quarter' || timeDimension.value === 'year') {
    // 季度/年视图：标签格式为 "1月", "2月" 等，按月筛选
    selectedDateType.value = 'month';
    const month = parseInt(label.replace('月', ''));
    // 返回年/月格式，便于分割解析
    return `${currentYear}/${month}`;
  }

  return label;
};

// 滚动到表格顶部
const scrollToTableTop = () => {
  if (!tableRef.value) return;

  setTimeout(() => {
    const tableElement = tableRef.value.$el.querySelector('.el-table__body-wrapper');
    if (tableElement) {
      tableElement.scrollTo({
        top: 0,
        behavior: 'smooth'
      });
    }
  }, 100);
};

// 滚动到表格中指定日期的记录
const scrollToDateInTable = (targetDate: string) => {
  if (!tableRef.value) return;

  // 查找匹配日期的记录索引
  const targetIndex = sortedWeightRecords.value.findIndex(record => {
    const recordDate = formatDate(record.date || record.created_at);
    return recordDate === targetDate || recordDate.startsWith(targetDate.substring(0, 7)); // 匹配年月
  });

  if (targetIndex !== -1) {
    // 使用Element Plus表格的scrollTo方法
    setTimeout(() => {
      const tableElement = tableRef.value?.$el?.querySelector('.el-table__body-wrapper');
      if (tableElement) {
        const rowHeight = 60; // 估算的行高
        const scrollTop = targetIndex * rowHeight;
        tableElement.scrollTo({
          top: scrollTop,
          behavior: 'smooth'
        });
      }
      showMessage(`已定位到 ${targetDate} 的记录`, 'success');
    }, 100);
  } else {
    showMessage(`未找到 ${targetDate} 的记录`, 'warning');
  }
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
  let newDate: Date;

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
  showMessage(`已切换到${currentPeriodTitle.value}`, 'success');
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

// 分页相关方法
const handlePageChange = (page: number) => {
  currentPage.value = page;
};

const handlePageSizeChange = (size: number) => {
  pageSize.value = size;
  currentPage.value = 1; // 重置到第一页
};

const showPageSizeSettings = () => {
  tempPageSize.value = pageSize.value; // 初始化临时值
  showPageSizeDialog.value = true;
};

const updatePageSize = (newSize: number) => {
  if (newSize >= 5 && newSize <= 50) {
    pageSize.value = newSize;
    currentPage.value = 1; // 重置到第一页
    showPageSizeDialog.value = false;
    showMessage(`已设置每页显示 ${newSize} 条记录`, 'success');
  } else {
    showMessage('每页显示条数必须在5-50之间', 'warning');
  }
};

const getYearOptions = () => {
  const currentYear = new Date().getFullYear();
  const years: number[] = [];
  for (let year = currentYear - 5; year <= currentYear + 1; year++) {
    years.push(year);
  }
  return years;
};

async function batchDeleteRecords() {
  if (selectedRecords.value.length === 0) return;
  
  try {
    await ElMessageBox.confirm(
      `确定要删除选中的 ${selectedRecords.value.length} 条记录吗？`,
      '批量删除',
      { type: 'warning' }
    );
    
    const ids = selectedRecords.value.map(record => record.id);
    const { error } = await supabase
      .from('weight_records')
      .delete()
      .in('id', ids);
    
    if (error) throw error;
    
    ElMessage.success(`成功删除 ${selectedRecords.value.length} 条记录`);
    selectedRecords.value = [];
    await fetchWeightRecords();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('批量删除失败:', error);
      ElMessage.error('批量删除失败');
    }
  }
}

// 导出成功回调
const handleExportSuccess = (result: any) => {
  console.log('导出成功:', result);
  ElMessage.success(`导出成功！文件名: ${result.filename}`);
};

// 导入成功回调
const handleImportSuccess = async (result: any) => {
  console.log('导入成功:', result);

  // 检查导入结果
  if (result.importedRecords > 0) {
    ElMessage.success(`导入成功！共导入 ${result.importedRecords} 条记录`);

    // 只有在成功导入记录时才刷新数据
    try {
      await fetchWeightRecords();

      // 导入成功后，自动导航到包含数据的时间段
      if (weightRecords.value.length > 0) {
        // 找到最新的记录日期
        const latestRecord = weightRecords.value
          .sort((a, b) => new Date(b.date || b.created_at).getTime() - new Date(a.date || a.created_at).getTime())[0];

        if (latestRecord) {
          const latestDate = new Date(latestRecord.date || latestRecord.created_at);
          currentDate.value = latestDate;

          // 显示导航提示
          const monthName = latestDate.toLocaleDateString('zh-CN', { year: 'numeric', month: 'long' });
          ElMessage.info(`已自动切换到 ${monthName}，显示导入的数据`);
        }
      }
    } catch (error) {
      console.error('刷新数据失败:', error);
      ElMessage.error('数据刷新失败，请手动刷新页面');
    }
  } else {
    // 没有导入任何记录
    if (result.skippedRecords > 0) {
      ElMessage.warning(`所有 ${result.skippedRecords} 条记录都被跳过，可能是重复数据`);
    } else {
      ElMessage.warning('没有导入任何记录');
    }
  }

  // 如果有跳过的记录，显示提示
  if (result.skippedRecords > 0 && result.importedRecords > 0) {
    ElMessage.info(`跳过了 ${result.skippedRecords} 条重复记录`);
  }
};

// 处理打开设置页面
const handleOpenSettings = () => {
  showAiConfigPanel.value = false;
  // 跳转到设置页面的AI配置部分
  router.push('/settings?tab=ai');
};

// 处理打开历史记录
const handleOpenHistory = () => {
  showAiConfigPanel.value = false;
  showAnalysisHistoryManager.value = true;
};

// 处理开始分析
const handleStartAnalysis = async (configData: any) => {
  try {
    console.log('开始AI分析，设置analysisStartedFromConfig为true');

    // 标记分析是从配置面板启动的
    analysisStartedFromConfig.value = true;
    // 隐藏AI配置面板，显示分析报告面板
    showAiConfigPanel.value = false;
    showAiAnalysisDialog.value = true;
    aiAnalyzing.value = true;
    aiAnalysisResult.value = ''; // 清空之前的结果

    // 从配置面板获取调试信息方法
    const addDebugInfo = aiConfigPanelRef.value?.addDebugInfo;

    if (addDebugInfo) {
      addDebugInfo('开始执行AI分析...', 'info');
    }

    // 根据选择的provider决定使用哪种分析方式
    const provider = configData.provider;
    if (addDebugInfo) {
      addDebugInfo(`配置数据: ${JSON.stringify(configData, null, 2)}`, 'info');
    }

    if (provider && provider.type === 'webllm') {
      // 使用WebLLM本地分析
      if (addDebugInfo) {
        addDebugInfo(`使用WebLLM本地模式进行分析 - 模型: ${provider.modelKey}`, 'info');
      }
      await performWebLLMAnalysis(configData, addDebugInfo);
    } else {
      // 使用云端API分析（流式输出）
      if (addDebugInfo) {
        addDebugInfo('使用云端API模式进行分析', 'info');
      }
      await performStreamingCloudAnalysis(configData, addDebugInfo);
    }

    // 分析完成
    ElMessage.success('AI分析完成！');

    if (addDebugInfo) {
      addDebugInfo('AI分析完成，显示结果', 'success');
    }

    // 触发彩带动画 - 在真正分析完成时
    if (professionalAnalysisReportRef.value) {
      // 延迟一点让用户看到"AI分析完成!"消息
      setTimeout(() => {
        professionalAnalysisReportRef.value.triggerConfetti();
      }, 1000);
    }

  } catch (error) {
    console.error('AI分析失败:', error);
    ElMessage.error(`AI分析失败: ${error.message}`);

    const addDebugInfo = aiConfigPanelRef.value?.addDebugInfo;
    if (addDebugInfo) {
      addDebugInfo(`AI分析失败: ${error.message}`, 'error');
    }
  } finally {
    console.log('AI分析完成，设置aiAnalyzing为false');
    aiAnalyzing.value = false;
    // 通知配置面板分析结束
    if (aiConfigPanelRef.value) {
      aiConfigPanelRef.value.setAnalyzing(false);
    }

    console.log('分析结束后状态 - analysisStartedFromConfig:', analysisStartedFromConfig.value, 'aiAnalyzing:', aiAnalyzing.value);
  }
};

// 处理分析完成
const handleAnalysisComplete = (result) => {
  console.log('AI分析完成:', result);
  ElMessage.success('AI分析完成');
  // 可以在这里处理分析结果
};

// 处理打开AI配置面板
const handleOpenAiConfigPanel = () => {
  // 确保配置面板已初始化
  if (!aiConfigPanelInitialized.value) {
    aiConfigPanelInitialized.value = true;
  }
  showAiConfigPanel.value = true;
};

// 处理AI配置面板关闭
const handleAiConfigPanelClose = () => {
  console.log('用户主动关闭AI配置面板');
  showAiConfigPanel.value = false;
  // 只有在没有进行分析时才重置标志
  // 如果正在分析或刚完成分析，保持标志以便后续恢复面板
  if (!aiAnalyzing.value && !showAiAnalysisDialog.value) {
    console.log('重置analysisStartedFromConfig标志');
    analysisStartedFromConfig.value = false;
  } else {
    console.log('保持analysisStartedFromConfig标志，因为分析相关');
  }
};

// 处理分析报告面板关闭
const handleAnalysisReportClose = () => {
  console.log('关闭分析报告面板，analysisStartedFromConfig:', analysisStartedFromConfig.value, 'aiAnalyzing:', aiAnalyzing.value);

  showAiAnalysisDialog.value = false;

  // 如果分析是从配置面板启动的且分析没有在进行中，恢复显示AI配置面板
  // 配置面板会保持之前的配置状态，不会重置
  if (analysisStartedFromConfig.value && !aiAnalyzing.value) {
    console.log('恢复显示AI配置面板');
    showAiConfigPanel.value = true;
    // 只有在成功恢复配置面板后才重置标志
    analysisStartedFromConfig.value = false;
  } else {
    console.log('不恢复AI配置面板，条件不满足');
    // 如果不恢复配置面板，也要重置标志
    analysisStartedFromConfig.value = false;
  }
};

// 旧的分析方法已移除，现在使用配置面板触发分析

// WebLLM相关方法已移除，只保留云端API分析




// 云端API分析
const performCloudAnalysis = async (configData: any, addDebugInfo?: Function) => {
  try {
    // 导入AI服务工厂
    const { AIServiceFactory } = await import('@/services/aiService');

    if (addDebugInfo) {
      addDebugInfo('检查云端AI配置...', 'info');
    }

    // 检查AI配置
    const cloudConfig = globalSettings.aiConfig?.cloud;
    if (!cloudConfig?.provider || !cloudConfig[cloudConfig.provider]?.apiKey) {
      throw new Error('请先在设置页面配置AI服务提供商和API密钥');
    }

    if (addDebugInfo) {
      addDebugInfo(`使用${cloudConfig.provider}服务进行分析...`, 'info');
    }

    // 使用配置面板提供的prompt
    const promptData = configData.promptPreview;
    if (!promptData) {
      throw new Error('请先生成Prompt预览');
    }

    if (addDebugInfo) {
      addDebugInfo(`使用专业体重分析prompt，系统prompt长度: ${promptData.systemPrompt?.length || 0}字符`, 'info');
      addDebugInfo(`用户prompt长度: ${promptData.userPrompt?.length || 0}字符`, 'info');
    }

    // 保存prompt数据供报告面板使用
    aiAnalysisPromptData.value = {
      systemPrompt: promptData.systemPrompt,
      userPrompt: promptData.userPrompt
    };

    // 控制台日志：AI分析
    console.log('🤖 [AI分析] 开始体重分析');

    // 构建消息数组
    const messages = [
      {
        role: 'system',
        content: promptData.systemPrompt
      },
      {
        role: 'user',
        content: promptData.userPrompt
      }
    ];

    if (addDebugInfo) {
      addDebugInfo(`发送请求到${cloudConfig.provider}...`, 'info');
    }

    // 创建AI服务实例
    const providerConfig = cloudConfig[cloudConfig.provider] || {};
    const aiService = await AIServiceFactory.createService(cloudConfig.provider, {
      [cloudConfig.provider]: providerConfig
    });

    // 调用AI服务
    const response = await aiService.chatCompletion(messages, {
      temperature: 0.3, // 降低随机性，提高分析的一致性
      maxTokens: 2000  // 增加token限制以获得更详细的分析
    });

    if (addDebugInfo) {
      addDebugInfo(`收到AI响应: ${JSON.stringify(response, null, 2).substring(0, 200)}...`, 'info');
    }

    // 直接使用AI返回的原始内容
    if (response?.choices?.[0]?.message?.content) {
      const analysisContent = response.choices[0].message.content;

      if (addDebugInfo) {
        addDebugInfo('收到AI响应，使用专业体重分析结果', 'info');
      }

      // 直接保存原始内容，不进行JSON解析
      aiAnalysisResult.value = {
        rawContent: analysisContent,
        metadata: {
          provider: cloudConfig.provider,
          model: cloudConfig[cloudConfig.provider]?.model || 'unknown',
          timestamp: new Date().toISOString(),
          dataOptimization: configData.dataPreview?.metadata,
          promptType: 'professional_weight_analysis'
        }
      };

      if (addDebugInfo) {
        addDebugInfo(`${cloudConfig.provider}专业体重分析完成，原始内容已保存`, 'success');
      }
    } else {
      throw new Error('AI服务返回空结果');
    }

  } catch (error) {
    if (addDebugInfo) {
      addDebugInfo(`云端AI分析失败: ${error.message}`, 'error');
    }
    throw error; // 不再使用备用分析，直接抛出错误
  }
};

// WebLLM本地分析
const performWebLLMAnalysis = async (configData: any, addDebugInfo?: Function) => {
  try {
    // 导入WebLLM服务
    const { getWebLLMService } = await import('@/services/webllmService');

    if (addDebugInfo) {
      addDebugInfo('初始化WebLLM服务...', 'info');
    }

    // 获取模型配置
    const provider = configData.provider;
    const modelKey = provider.modelKey;

    if (addDebugInfo) {
      addDebugInfo(`使用模型: ${modelKey}`, 'info');
    }

    // 获取全局WebLLM服务实例
    const webllmService = getWebLLMService();

    // 检查服务是否已经初始化
    if (webllmService.isInitialized) {
      if (addDebugInfo) {
        addDebugInfo('WebLLM服务已初始化，直接使用', 'info');
      }
    } else {
      if (addDebugInfo) {
        addDebugInfo('WebLLM服务未初始化，开始初始化...', 'info');
      }
    }

    if (addDebugInfo) {
      addDebugInfo('准备初始化WebLLM服务...', 'info');
    }

    // 初始化服务（如果已经初始化则跳过）
    try {
      await webllmService.initialize({ model: modelKey });
      if (addDebugInfo) {
        addDebugInfo('WebLLM服务初始化成功', 'success');
      }
    } catch (error) {
      if (addDebugInfo) {
        addDebugInfo(`WebLLM初始化失败: ${error.message}`, 'error');
      }
      throw new Error(`WebLLM初始化失败: ${error.message}`);
    }

    // 使用配置面板提供的prompt
    const promptData = configData.promptPreview;
    if (!promptData) {
      throw new Error('请先生成Prompt预览');
    }

    if (addDebugInfo) {
      addDebugInfo('开始本地AI分析...', 'info');
    }

    // 构建消息数组
    const messages = [
      {
        role: 'system',
        content: promptData.systemPrompt
      },
      {
        role: 'user',
        content: promptData.userPrompt
      }
    ];

    const startTime = Date.now();

    // 执行分析
    const result = await webllmService.chatCompletion(messages, {
      temperature: 0.3,
      max_tokens: 2000
    });

    const totalTime = Date.now() - startTime;

    if (addDebugInfo) {
      addDebugInfo(`本地分析完成，耗时: ${totalTime}ms`, 'success');
    }

    // 提取分析结果
    let analysisContent = '';
    if (result.choices && result.choices[0]?.message?.content) {
      analysisContent = result.choices[0].message.content;
    } else {
      throw new Error('WebLLM返回结果格式错误');
    }

    // 创建包含metadata的结果对象
    const analysisWithMetadata = {
      content: analysisContent,
      metadata: {
        provider: 'webllm',
        model: modelKey,
        tokenUsage: result.usage?.total_tokens || Math.ceil(analysisContent.length / 4),
        duration: totalTime,
        timestamp: new Date().toISOString(),
        isLocal: true
      }
    };

    // 更新结果
    aiAnalysisResult.value = analysisWithMetadata;

    if (addDebugInfo) {
      addDebugInfo('WebLLM分析完成', 'success');
    }

  } catch (error) {
    if (addDebugInfo) {
      addDebugInfo(`WebLLM分析失败: ${error.message}`, 'error');
    }
    throw error;
  }
};

// 流式云端API分析
const performStreamingCloudAnalysis = async (configData: any, addDebugInfo?: Function) => {
  try {
    // 导入简单AI服务
    const { simpleAIService } = await import('@/services/simpleAiService');

    if (addDebugInfo) {
      addDebugInfo('检查云端AI配置...', 'info');
    }

    // 检查AI配置
    const cloudConfig = globalSettings.aiConfig?.cloud;
    if (!cloudConfig?.provider || !cloudConfig[cloudConfig.provider]?.apiKey) {
      throw new Error('请先在设置页面配置AI服务提供商和API密钥');
    }

    if (addDebugInfo) {
      addDebugInfo(`使用${cloudConfig.provider}服务进行流式分析...`, 'info');
    }

    // 使用配置面板提供的prompt
    const promptData = configData.promptPreview;
    if (!promptData) {
      throw new Error('请先生成Prompt预览');
    }

    if (addDebugInfo) {
      addDebugInfo(`使用专业体重分析prompt，开始流式输出...`, 'info');
    }

    // 保存prompt数据供报告面板使用
    aiAnalysisPromptData.value = {
      systemPrompt: promptData.systemPrompt,
      userPrompt: promptData.userPrompt
    };

    // 控制台日志：流式AI分析
    console.log('🌊 [流式AI分析] 开始体重分析');

    // 构建消息数组
    const messages = [
      {
        role: 'system',
        content: promptData.systemPrompt
      },
      {
        role: 'user',
        content: promptData.userPrompt
      }
    ];

    // 开始流式分析
    let fullContent = '';
    let chunkCount = 0;
    const startTime = Date.now();

    if (addDebugInfo) {
      addDebugInfo('开始接收流式数据...', 'info');
    }

    const streamGenerator = simpleAIService.streamChatCompletion(messages, {
      temperature: 0.3,
      max_tokens: 2000
    });

    for await (const chunk of streamGenerator) {
      chunkCount++;
      fullContent += chunk;

      // 实时更新显示的内容
      aiAnalysisResult.value = fullContent;

      // 第一个chunk的调试信息
      if (chunkCount === 1 && addDebugInfo) {
        const firstChunkTime = Date.now() - startTime;
        addDebugInfo(`收到第一个数据块 (${firstChunkTime}ms): "${chunk.substring(0, 20)}..."`, 'success');
      }

      // 每20个chunk输出一次进度
      if (chunkCount % 20 === 0 && addDebugInfo) {
        addDebugInfo(`已接收 ${chunkCount} 个数据块，当前长度: ${fullContent.length} 字符`, 'info');
      }
    }

    if (addDebugInfo) {
      const totalTime = Date.now() - startTime;
      addDebugInfo(`流式接收完成，共 ${chunkCount} 个数据块，总时长: ${totalTime}ms`, 'success');
    }

    // 分析完成后，添加metadata信息
    const config = cloudConfig[cloudConfig.provider];
    const totalTime = Date.now() - startTime;
    const estimatedTokens = Math.ceil(fullContent.length / 4); // 粗略估算token数量

    // 创建包含metadata的结果对象
    const analysisWithMetadata = {
      content: fullContent,
      metadata: {
        provider: cloudConfig.provider,
        model: config.model || getDefaultModelName(cloudConfig.provider),
        tokenUsage: estimatedTokens,
        duration: totalTime,
        timestamp: new Date().toISOString(),
        chunkCount: chunkCount
      }
    };

    // 更新结果，但保持显示的内容不变
    aiAnalysisResult.value = analysisWithMetadata;

    if (addDebugInfo) {
      addDebugInfo('流式分析完成', 'success');
    }

  } catch (error) {
    if (addDebugInfo) {
      addDebugInfo(`流式AI分析失败: ${error.message}`, 'error');
    }
    throw error;
  }
};

// 获取默认模型名称的辅助函数
const getDefaultModelName = (provider: string) => {
  const defaultModels = {
    'zhipu': 'glm-4',
    'tongyi': 'qwen-turbo',
    'deepseek': 'deepseek-chat',
    'volcengine': '火山方舟'
  };
  return defaultModels[provider] || 'unknown';
};

// 获取分析文本内容
const getAnalysisText = (result: any) => {
  if (typeof result === 'string') {
    return result;
  }
  if (result && typeof result === 'object') {
    return result.content || result.rawContent || '';
  }
  return '';
};

// 获取分析元数据
const getAnalysisMetadata = (result: any) => {
  if (result && typeof result === 'object' && result.metadata) {
    return result.metadata;
  }
  return null;
};



// 生成备用分析结果
const generateFallbackAnalysis = () => {
  return {
    trend: getWeightTrend(),
    health_score: calculateHealthScore(),
    key_insights: generateKeyInsights(),
    recommendations: generateRecommendations(),
    risk_factors: identifyRiskFactors(),
    ideal_weight_range: getIdealWeightRange(),
    next_checkup: '建议1个月后复查',
    breed_specific_notes: getBreedSpecificNotes(),
    metadata: {
      provider: 'Fallback',
      timestamp: new Date().toISOString()
    }
  };
};

// 获取体重趋势
const getWeightTrend = () => {
  if (weightRecords.value.length < 2) return 'stable';

  const recent = weightRecords.value.slice(-5); // 最近5条记录
  const weights = recent.map(r => r.weight);

  const firstWeight = weights[0];
  const lastWeight = weights[weights.length - 1];
  const change = lastWeight - firstWeight;

  if (Math.abs(change) < 100) return 'stable'; // 100g以内认为稳定
  return change > 0 ? 'increasing' : 'decreasing';
};

// 计算健康评分
const calculateHealthScore = () => {
  const trend = getWeightTrend();
  const recordCount = weightRecords.value.length;

  let score = 70; // 基础分

  // 根据趋势调整
  if (trend === 'stable') score += 20;
  else if (trend === 'fluctuating') score += 10;
  else score += 5;

  // 根据记录数量调整
  if (recordCount >= 10) score += 10;
  else if (recordCount >= 5) score += 5;

  return Math.min(100, score);
};

// 生成关键洞察
const generateKeyInsights = () => {
  const insights = [];
  const trend = getWeightTrend();
  const petInfo = currentPetInfo.value;

  if (trend === 'increasing') {
    insights.push(`${petInfo.name}的体重呈上升趋势，需要关注饮食控制`);
  } else if (trend === 'decreasing') {
    insights.push(`${petInfo.name}的体重有所下降，建议检查食欲和健康状况`);
  } else {
    insights.push(`${petInfo.name}的体重保持稳定，这是健康的表现`);
  }

  if (weightRecords.value.length >= 10) {
    insights.push('记录数据充足，分析结果更加可靠');
  }

  return insights;
};

// 生成建议
const generateRecommendations = () => {
  const recommendations = [];
  const trend = getWeightTrend();
  const petInfo = currentPetInfo.value;

  if (trend === 'increasing') {
    recommendations.push('适当减少食物分量，增加运动量');
    recommendations.push('选择低热量、高纤维的宠物食品');
  } else if (trend === 'decreasing') {
    recommendations.push('检查是否有食欲不振或健康问题');
    recommendations.push('考虑增加营养密度更高的食物');
  }

  recommendations.push('保持定期称重的好习惯');
  recommendations.push('如有异常变化，及时咨询兽医');

  return recommendations;
};

// 识别风险因素
const identifyRiskFactors = () => {
  const risks = [];
  const trend = getWeightTrend();

  if (trend === 'increasing') {
    risks.push('体重持续增长可能导致肥胖相关疾病');
  } else if (trend === 'decreasing') {
    risks.push('体重下降可能提示潜在健康问题');
  }

  return risks;
};

// 获取理想体重范围
const getIdealWeightRange = () => {
  const petInfo = currentPetInfo.value;

  // 根据品种和年龄估算理想体重范围
  // 这里是简化的逻辑，实际应该基于更详细的品种数据
  const currentWeight = weightRecords.value.length > 0 ?
    weightRecords.value[weightRecords.value.length - 1].weight : 0;

  return {
    min: Math.round(currentWeight * 0.9),
    max: Math.round(currentWeight * 1.1),
    unit: 'g'
  };
};

// 获取品种特异性注意事项
const getBreedSpecificNotes = () => {
  const petInfo = currentPetInfo.value;
  const notes = [];

  if (petInfo.breed) {
    notes.push(`${petInfo.breed}需要特别关注体重管理`);
    notes.push('建议根据品种特性调整饮食和运动计划');
  }

  return notes;
};

// AI分析结果相关辅助方法
const getHealthScoreColor = (score: number) => {
  if (score >= 80) return '#67c23a';
  if (score >= 60) return '#e6a23c';
  return '#f56c6c';
};

const getTrendTagType = (trend: string) => {
  switch (trend) {
    case 'stable': return 'success';
    case 'increasing': return 'warning';
    case 'decreasing': return 'danger';
    default: return 'info';
  }
};

const getTrendText = (trend: string) => {
  const trendMap = {
    'increasing': '上升趋势',
    'decreasing': '下降趋势',
    'stable': '稳定',
    'fluctuating': '波动'
  };
  return trendMap[trend] || '未知';
};

// 测试AI服务方法已移除

// 保存AI分析报告到Supabase数据库
const saveAnalysisReport = async () => {
  if (!aiAnalysisResult.value) return;

  savingReport.value = true;
  try {
    // 获取分析内容
    let analysisContent = '';
    if (typeof aiAnalysisResult.value === 'string') {
      analysisContent = aiAnalysisResult.value;
    } else if (aiAnalysisResult.value.rawContent) {
      analysisContent = aiAnalysisResult.value.rawContent;
    } else if (aiAnalysisResult.value.content) {
      analysisContent = aiAnalysisResult.value.content;
    }

    if (!analysisContent || analysisContent.trim() === '') {
      throw new Error('分析内容为空，无法保存');
    }

    // 准备报告数据
    const reportData = {
      petId: currentPetId.value,
      petName: currentPetInfo.value?.name || '未知宠物',
      analysisContent: analysisContent,
      metadata: {
        provider: aiAnalysisResult.value.metadata?.provider || '未知',
        model: aiAnalysisResult.value.metadata?.model || '未知',
        recordCount: weightRecords.value.length,
        petSpecies: currentPetInfo.value?.species || '未知',
        petBirthDate: currentPetInfo.value?.birth_date || null,
        analysisType: 'weight',
        analysisDate: new Date().toISOString()
      }
    };

    // 使用AnalysisReportService保存到Supabase
    const result = await AnalysisReportService.saveReport(reportData);

    if (result.success) {
      ElMessage.success('分析报告已保存到历史记录');
    } else {
      throw new Error(result.error || '保存失败');
    }
  } catch (error) {
    console.error('保存分析报告失败:', error);
    ElMessage.error(`保存分析报告失败: ${error.message}`);
  } finally {
    savingReport.value = false;
  }
};

// 导出AI分析报告为Markdown格式
const exportAiAnalysis = () => {
  if (!aiAnalysisResult.value) return;

  const reportDate = new Date();
  const petInfo = currentPetInfo.value;
  let analysisContent = '';
  if (typeof aiAnalysisResult.value === 'string') {
    analysisContent = aiAnalysisResult.value;
  } else if (aiAnalysisResult.value.rawContent) {
    analysisContent = aiAnalysisResult.value.rawContent;
  } else if (aiAnalysisResult.value.content) {
    analysisContent = aiAnalysisResult.value.content;
  }

  // 生成Markdown内容
  const markdownContent = generateMarkdownReport(petInfo, analysisContent, reportDate);

  const blob = new Blob([markdownContent], {
    type: 'text/markdown;charset=utf-8'
  });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = `${petInfo.name || '宠物'}-AI分析报告-${reportDate.toISOString().split('T')[0]}.md`;
  a.click();
  URL.revokeObjectURL(url);

  ElMessage.success('AI分析报告已导出为Markdown文档');
};

// 生成Markdown格式的报告
const generateMarkdownReport = (petInfo, analysisContent, reportDate) => {
  const formatDate = (date) => date.toLocaleDateString('zh-CN', {
    year: 'numeric',
    month: 'long',
    day: 'numeric'
  });

  const calculateAge = (birthDate) => {
    if (!birthDate) return '未知';
    const birth = new Date(birthDate);
    const now = new Date();
    const diffTime = Math.abs(now - birth);
    const diffDays = Math.ceil(diffTime / (1000 * 60 * 60 * 24));

    if (diffDays < 30) {
      return `${diffDays}天`;
    } else if (diffDays < 365) {
      const months = Math.floor(diffDays / 30);
      return `${months}个月`;
    } else {
      const years = Math.floor(diffDays / 365);
      const months = Math.floor((diffDays % 365) / 30);
      return months > 0 ? `${years}岁${months}个月` : `${years}岁`;
    }
  };

  return `# 🐾 AI智能健康分析报告

## 📋 报告信息

- **报告日期**: ${formatDate(reportDate)}
- **报告ID**: RPT-${Date.now().toString(36).toUpperCase()}
- **AI引擎**: ${aiAnalysisResult.value?.metadata?.provider || '未知'}

---

## 🐕 宠物档案

| 项目 | 信息 |
|------|------|
| **姓名** | ${petInfo.name || '未知'} |
| **品种** | ${petInfo.species || '未知'} |
| **年龄** | ${calculateAge(petInfo.birth_date)} |
| **当前体重** | ${latestWeightValue.value || '未记录'}kg |

---

## 📊 AI分析结果

${analysisContent}

---

## ⚠️ 免责声明

> **重要提示**: 本报告由AI智能分析生成，仅供参考。如有健康问题，请咨询专业兽医。

---

## 📝 报告元数据

- **生成时间**: ${reportDate.toLocaleString('zh-CN')}
- **数据来源**: 体重记录 (${weightRecords.value.length}条)
- **分析模型**: ${aiAnalysisResult.value?.metadata?.model || '未知'}

---

*本报告由 Hay!Pet 宠物健康管理系统生成*
`;
};

// 初始化时间控制
const initializeTimeControls = () => {
  const now = new Date();
  currentDate.value = now;
};

// 生命周期
onMounted(() => {
  // 初始化时间控制（同步操作）
  initializeTimeControls();

  // 使用 nextTick 确保组件完全挂载后再执行异步操作
  nextTick(async () => {
    try {
      // 重新加载最新的设置
      await loadSettings();

      // 确保petStore中有pets数据
      if (petStore.pets.length === 0) {
        await petStore.fetchPets();
      }

      // 移除直接调用 fetchWeightRecords，由 watch(currentPetId) 的 immediate: true 处理初始加载
      // 移除事件监听器，避免与 watch(currentPetId) 重复触发
    } catch (error) {
      console.error('❌ 体重追踪页面：初始化失败', error);
    }
  });
});

// 监听当前宠物变化
watch(currentPetId, (newPetId) => {
  if (newPetId) {
    fetchWeightRecords();
  } else {
    weightRecords.value = [];
  }
}, { immediate: true });


</script>

<style scoped>
.weight-tracking-view {
  padding: 20px;
  background: #f8f9fa;
  min-height: 100vh;
}

/* 统计信息卡片区域 */
.stats-section {
  margin-bottom: 24px;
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
.add-weight-btn {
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

.add-weight-btn::before {
  content: '';
  position: absolute;
  top: 0;
  left: -100%;
  width: 100%;
  height: 100%;
  background: linear-gradient(90deg, transparent, rgba(255, 255, 255, 0.2), transparent);
  transition: left 0.5s;
}

.add-weight-btn:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 20px rgba(64, 158, 255, 0.4);
}

.add-weight-btn:hover::before {
  left: 100%;
}

.add-weight-btn:active {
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

.add-weight-btn:hover .add-icon {
  transform: rotate(90deg) scale(1.1);
}

.delete-batch-btn:hover .delete-icon {
  transform: scale(1.1);
}

.btn-text {
  position: relative;
  z-index: 1;
}

/* 体重概览区域 */
.weight-overview-section {
  margin-bottom: 24px;
}

.weight-chart-card {
  margin-bottom: 20px;
  border-radius: 12px;
  overflow: hidden;
}

.chart-card-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  flex-wrap: wrap;
  gap: 16px;
}

.chart-title-section {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.period-title {
  font-size: 14px;
  color: #909399;
  font-weight: normal;
}

.time-dimension-selector {
  display: flex;
  align-items: center;
}

.navigation-controls {
  display: flex;
  align-items: center;
}

.chart-controls {
  display: flex;
  align-items: center;
  gap: 16px;
}



.chart-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
}



.chart-content {
  padding: 0;
  position: relative;
  min-height: 400px;
}

.chart-content > * {
  transition: opacity 0.3s ease-in-out;
}

.weight-chart {
  height: 400px;
  width: 100%;
  cursor: pointer;
}

.weight-chart:hover {
  opacity: 0.95;
}

/* 骨架屏样式 */
.chart-skeleton {
  padding: 20px;
}

.skeleton-chart {
  display: flex;
  flex-direction: column;
  align-items: center;
}

.skeleton-chart-area {
  width: 100%;
  margin-top: 20px;
}

.stat-skeleton {
  min-height: 60px;
  display: flex;
  flex-direction: column;
  justify-content: center;
}

.table-skeleton {
  padding: 20px;
}

.skeleton-table {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.skeleton-table-header,
.skeleton-table-row {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 16px;
}

.skeleton-table-header {
  padding-bottom: 12px;
  border-bottom: 1px solid #f0f0f0;
}

.skeleton-table-row {
  padding: 12px 0;
}

/* 骨架屏动画优化 */
.stat-skeleton .el-skeleton__item {
  background: linear-gradient(90deg, #f2f2f2 25%, #e6e6e6 50%, #f2f2f2 75%);
  background-size: 200% 100%;
  animation: skeleton-loading 1.5s infinite;
}

.table-skeleton .el-skeleton__item {
  background: linear-gradient(90deg, #f8f9fa 25%, #e9ecef 50%, #f8f9fa 75%);
  background-size: 200% 100%;
  animation: skeleton-loading 1.8s infinite;
}

.chart-skeleton .el-skeleton__item {
  background: linear-gradient(90deg, #f5f5f5 25%, #eeeeee 50%, #f5f5f5 75%);
  background-size: 200% 100%;
  animation: skeleton-loading 2s infinite;
}

@keyframes skeleton-loading {
  0% {
    background-position: 200% 0;
  }
  100% {
    background-position: -200% 0;
  }
}

/* 统计卡片网格 */
.stats-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
  gap: 20px;
  margin-top: 24px;
}

.stat-card {
  border-radius: 12px;
  border: none;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.1);
  transition: all 0.3s ease;
  overflow: hidden;
}

.stat-card:hover {
  transform: translateY(-4px);
  box-shadow: 0 8px 25px rgba(0, 0, 0, 0.15);
}

.stat-content {
  display: flex;
  align-items: center;
  padding: 24px;
  gap: 16px;
  min-height: 96px; /* 确保骨架屏和实际内容高度一致 */
}

.stat-info {
  flex: 1;
  transition: opacity 0.3s ease-in-out;
}

.stat-icon {
  width: 48px;
  height: 48px;
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 24px;
  color: white;
  flex-shrink: 0;
}

.current-period-count .stat-icon {
  background: linear-gradient(135deg, #E6A23C, #F56C6C);
}

.latest-weight .stat-icon {
  background: linear-gradient(135deg, #409EFF, #67C23A);
}

.average-weight .stat-icon {
  background: linear-gradient(135deg, #409EFF, #67C23A);
}

.last-weighing .stat-icon {
  background: linear-gradient(135deg, #909399, #606266);
}

.total-weight-change .stat-icon {
  background: linear-gradient(135deg, #E6A23C, #F56C6C);
}

.weight-change-comparison .stat-icon {
  background: linear-gradient(135deg, #67C23A, #409EFF);
  position: relative;
}

/* 可点击统计卡片样式 */
.clickable-stat-card {
  cursor: pointer;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  position: relative;
  overflow: visible;
}

.clickable-stat-card:hover {
  transform: translateY(-6px) scale(1.02);
  box-shadow: 0 12px 32px rgba(103, 194, 58, 0.25);
}

.clickable-stat-card:active {
  transform: translateY(-2px) scale(1.01);
}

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
  color: #67C23A;
  animation: pulse 2s infinite;
}

.cycle-hint {
  font-size: 11px;
  color: #67C23A;
  margin-top: 2px;
  font-weight: 500;
  opacity: 0;
  transition: opacity 0.3s ease;
}

.clickable-stat-card:hover .cycle-hint {
  opacity: 1;
}

@keyframes pulse {
  0% {
    transform: scale(1);
    opacity: 1;
  }
  50% {
    transform: scale(1.1);
    opacity: 0.8;
  }
  100% {
    transform: scale(1);
    opacity: 1;
  }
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

.trend-up {
  color: #F56C6C;
}

.trend-down {
  color: #67C23A;
}

.trend-stable {
  color: #909399;
}

/* 体重变化颜色 - 减少红色，增重绿色 */
.stat-value.weight-decrease {
  color: #F56C6C !important; /* 减少显示红色 */
}

.stat-value.weight-increase {
  color: #67C23A !important; /* 增重显示绿色 */
}

.stat-value.weight-stable {
  color: #909399 !important; /* 稳定显示灰色 */
}

/* 记录表格区域 */
.weight-records-section {
  margin-bottom: 24px;
}

.weight-records-section .el-card__body {
  transition: opacity 0.3s ease-in-out;
  min-height: 200px;
}

.weight-records-section .el-card {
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

.table-actions {
  display: flex;
  align-items: center;
  gap: 12px;
}

.export-import-group {
  display: flex;
  align-items: center;
  gap: 8px;
}

/* AI分析按钮统一样式 */
.ai-analysis-btn {
  margin-left: 16px;
  min-width: 140px;
  height: 40px;
  border-radius: 8px;
  font-weight: 500;
  transition: all 0.3s ease;
}

.ai-analysis-btn:hover {
  transform: none;
  box-shadow: 0 2px 8px rgba(103, 194, 58, 0.2);
}

/* AI分析对话框样式 */
.ai-analysis-content {
  max-height: 600px;
  overflow-y: auto;
}

.analyzing-indicator {
  margin-left: 12px;
  color: var(--el-color-primary);
  font-size: 14px;
  display: inline-flex;
  align-items: center;
  gap: 4px;
}

.streaming-content {
  margin-top: 12px;
}

/* AI分析结果面板样式 */
.analysis-report-panel {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(0, 0, 0, 0.5);
  z-index: 2000;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 20px;
  overflow-y: auto;
}

.analysis-report-container {
  max-width: 900px;
  width: 100%;
  margin: auto;
}

.analysis-report-panel .professional-report {
  max-width: 900px;
  width: 100%;
  margin: auto;
}

.analysis-section {
  margin-bottom: 24px;
  padding: 16px;
  background: var(--el-fill-color-lighter);
  border-radius: 8px;
}

.raw-content {
  margin-top: 12px;
}

.raw-content pre {
  background: #f8f9fa;
  border: 1px solid #e9ecef;
  border-radius: 6px;
  padding: 16px;
  margin: 0;
  white-space: pre-wrap;
  word-wrap: break-word;
  font-family: 'Consolas', 'Monaco', 'Courier New', monospace;
  font-size: 14px;
  line-height: 1.5;
  color: #333;
  max-height: 400px;
  overflow-y: auto;
}

.section-title {
  display: flex;
  align-items: center;
  gap: 8px;
  margin: 0 0 12px 0;
  font-size: 16px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.health-score {
  display: flex;
  justify-content: center;
  margin: 16px 0;
}

.score-text {
  font-size: 18px;
  font-weight: 600;
  color: var(--el-text-color-primary);
}

.insights-list,
.recommendations-list,
.risks-list {
  margin: 0;
  padding-left: 20px;
  list-style-type: disc;
}

.insights-list li,
.recommendations-list li,
.risks-list li {
  margin-bottom: 8px;
  line-height: 1.5;
  color: var(--el-text-color-regular);
}

.weight-range {
  font-size: 18px;
  font-weight: 600;
  color: var(--el-color-primary);
  text-align: center;
  padding: 12px;
  background: var(--el-color-primary-light-9);
  border-radius: 6px;
}

/* 表格信息样式 */
.table-info {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 12px 16px;
  background: #f8f9fa;
  border-radius: 8px 8px 0 0;
  border-bottom: 1px solid #e4e7ed;
  font-size: 14px;
  color: #606266;
}

.record-summary {
  display: flex;
  align-items: center;
  gap: 16px;
  font-weight: 500;
}

.record-count {
  color: #409EFF;
  font-weight: 600;
}

.page-info {
  color: #909399;
  font-size: 13px;
}

/* 表格样式 */
:deep(.el-table) {
  border-radius: 0 0 8px 8px;
  overflow: hidden;
}

.table-info + :deep(.el-table) {
  border-radius: 0 0 8px 8px;
}

/* 分页样式 */
.pagination-container {
  display: flex;
  justify-content: center;
  align-items: center;
  padding: 20px 0;
  border-top: 1px solid #f0f0f0;
  margin-top: 16px;
}

.table-pagination {
  --el-pagination-font-size: 14px;
  --el-pagination-bg-color: #f8f9fa;
  --el-pagination-text-color: #606266;
  --el-pagination-border-radius: 6px;
}

.table-pagination :deep(.el-pagination__total) {
  color: #909399;
  font-weight: 500;
}

.table-pagination :deep(.el-pagination__sizes) {
  margin-right: 16px;
}

.table-pagination :deep(.el-pager li) {
  border-radius: 6px;
  margin: 0 2px;
  transition: all 0.3s ease;
}

.table-pagination :deep(.el-pager li:hover) {
  background-color: #f0f9ff;
  color: #409EFF;
}

.table-pagination :deep(.el-pager li.is-active) {
  background-color: #409EFF;
  color: white;
  font-weight: 600;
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

/* 列头排序样式 */
.column-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  width: 100%;
}

.sort-buttons {
  display: flex;
  flex-direction: column;
  gap: 2px;
  margin-left: 8px;
}

.sort-buttons .el-button {
  padding: 2px 4px;
  height: auto;
  min-height: auto;
  font-size: 12px;
  border: none;
}

.sort-buttons .el-button .el-icon {
  font-size: 12px;
  margin: 0;
}

.sort-buttons .el-button:hover {
  background-color: rgba(64, 158, 255, 0.1);
}

.sort-buttons .el-button.is-type-primary {
  color: #409EFF;
  background-color: rgba(64, 158, 255, 0.1);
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

.weight-cell {
  display: flex;
  align-items: center;
}

.weight-tag {
  min-width: 80px;
  text-align: center;
  font-weight: 600;
}

.notes-text {
  color: #606266;
  max-width: 200px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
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

.weight-input-group {
  display: flex;
  align-items: center;
  gap: 12px;
}

.unit-label {
  font-size: 14px;
  color: #606266;
  font-weight: 500;
}

.dialog-footer {
  display: flex;
  gap: 12px;
  justify-content: flex-end;
}

/* 响应式设计 */
@media (max-width: 768px) {
  .weight-tracking-view {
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
  
  .add-weight-btn, .delete-batch-btn {
    padding: 10px 20px;
    font-size: 13px;
  }
  
  .btn-text {
    display: none;
  }
  
  .add-icon, .delete-icon {
    margin-right: 0;
  }

  .pagination-container {
    padding: 16px 0;
  }

  .table-pagination {
    --el-pagination-font-size: 13px;
  }

  .table-pagination :deep(.el-pagination__sizes) {
    margin-right: 8px;
  }

  .table-pagination :deep(.el-pagination__jump) {
    margin-left: 8px;
  }

  .record-summary {
    flex-direction: column;
    gap: 8px;
    align-items: flex-start;
  }

  .table-info {
    padding: 10px 12px;
    font-size: 13px;
  }
  
  .stats-grid {
    grid-template-columns: 1fr;
    gap: 16px;
  }
  
  .weight-chart {
    height: 300px;
  }
  
  .stat-content {
    padding: 20px;
  }
  
  .stat-value {
    font-size: 18px;
  }
  
  .chart-controls {
    flex-direction: column;
    gap: 8px;
    align-items: flex-start;
  }
  
  .time-span-selector {
    .el-radio-button__inner {
      padding: 6px 12px;
      font-size: 12px;
    }
  }
  
  .chart-card-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 12px;
  }

  .chart-controls {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
    width: 100%;
  }

  .time-dimension-selector,
  .navigation-controls {
    width: 100%;
    justify-content: center;
  }
  
  .column-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 4px;
  }
  
  .sort-buttons {
    flex-direction: row;
    margin-left: 0;
    gap: 4px;
  }
}

@media (max-width: 480px) {
  .weight-tracking-view {
    padding: 12px;
  }
  
  .page-title {
    font-size: 20px;
  }
  
  .weight-chart {
    height: 250px;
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
  
  .add-weight-btn, .delete-batch-btn {
    padding: 8px 16px;
    font-size: 12px;
    border-radius: 10px;
  }
  
  .header-actions {
    gap: 12px;
  }

  /* 极小屏幕分页优化 */
  .table-pagination {
    --el-pagination-font-size: 12px;
  }

  .table-pagination :deep(.el-pagination__total),
  .table-pagination :deep(.el-pagination__jump) {
    display: none;
  }

  .pagination-container {
    padding: 12px 0;
  }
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
  background: #f0f9ff;
  color: #409EFF;
  transform: translateY(-1px);
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.2);
  border: 1px solid #409EFF;
  cursor: context-menu;
}

/* 时间选择器对话框样式 */
.time-picker-content {
  padding: 20px 0;
}

.quarter-picker {
  display: flex;
  gap: 4%;
  align-items: center;
}

/* 响应式布局 */
@media (max-width: 768px) {
  .chart-card-header {
    flex-direction: column;
    gap: 12px;
    align-items: center;
  }

  .header-left {
    order: 1;
  }

  .header-right {
    order: 2;
    flex-wrap: wrap;
    justify-content: center;
    gap: 12px;
  }

  .time-navigation {
    order: 2;
  }
}

@media (max-width: 480px) {
  .chart-card-header {
    gap: 8px;
  }

  .header-right {
    flex-direction: column;
    gap: 8px;
  }

  .time-navigation {
    gap: 1px;
    padding: 2px;
    order: 2;
  }

  .nav-btn {
    width: 28px;
    height: 28px;
  }

  .period-title-btn {
    min-width: 100px;
    font-size: 12px;
    padding: 4px 12px;
  }
}

/* 统一面板动画样式 */
.panel-fade-enter-active,
.panel-fade-leave-active {
  transition: opacity 0.3s ease;
}

.panel-fade-enter-from,
.panel-fade-leave-to {
  opacity: 0;
}

.panel-scale-enter-active,
.panel-scale-leave-active {
  transition: all 0.35s cubic-bezier(0.25, 0.8, 0.25, 1);
  /* 硬件加速优化 */
  transform: translate3d(0, 0, 0);
  will-change: transform, opacity;
}

.panel-scale-enter-from,
.panel-scale-leave-to {
  opacity: 0;
  transform: scale(0.95) translateY(10px) translate3d(0, 0, 0);
}

.panel-scale-enter-to,
.panel-scale-leave-from {
  opacity: 1;
  transform: scale(1) translateY(0) translate3d(0, 0, 0);
}

/* 移动端动画性能优化 */
@media (max-width: 768px) {
  .panel-scale-enter-active,
  .panel-scale-leave-active {
    transition: all 0.25s ease-out;
  }

  .panel-scale-enter-from,
  .panel-scale-leave-to {
    transform: scale(0.98) translateY(5px) translate3d(0, 0, 0);
  }
}

/* 低性能设备动画优化 */
@media (prefers-reduced-motion: reduce) {
  .panel-fade-enter-active,
  .panel-fade-leave-active,
  .panel-scale-enter-active,
  .panel-scale-leave-active {
    transition: opacity 0.2s ease;
  }

  .panel-scale-enter-from,
  .panel-scale-leave-to {
    transform: none;
    opacity: 0;
  }

  .panel-scale-enter-to,
  .panel-scale-leave-from {
    transform: none;
    opacity: 1;
  }
}

/* AI配置面板覆盖层样式 */
.ai-config-overlay {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(0, 0, 0, 0.5);
  display: flex;
  align-items: center;
  justify-content: center;
  z-index: 2000;
  padding: 20px;
  transition: all 0.3s ease;
}

/* 隐藏AI配置面板但保持组件实例 */
.ai-config-overlay.panel-hidden {
  visibility: hidden;
  opacity: 0;
  pointer-events: none;
  z-index: -1;
}

.ai-config-container {
  width: 100%;
  max-width: 900px;
  max-height: 90vh;
  overflow: hidden;
  border-radius: 12px;
  box-shadow: 0 10px 40px rgba(0, 0, 0, 0.2);
}

/* AI分析报告面板样式 */
.analysis-report-panel {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(0, 0, 0, 0.6);
  display: flex;
  align-items: center;
  justify-content: center;
  z-index: 2100; /* 比AI配置面板更高的层级 */
  padding: 20px;
  overflow-y: auto;
}

/* 移动端适配 */
@media (max-width: 768px) {
  .ai-config-overlay {
    padding: 10px;
  }

  .ai-config-container {
    max-width: 100%;
    max-height: 95vh;
    border-radius: 8px;
  }

  .analysis-report-container {
    max-width: 100%;
    margin: 0;
  }

  .analysis-report-panel {
    padding: 10px;
    align-items: center;
  }

  .history-container {
    max-width: 100%;
    max-height: 95vh;
  }

  /* 移动端AI分析按钮优化 */
  .ai-analysis-btn {
    margin-left: 8px;
    min-width: 120px;
    height: 44px; /* 更大的触摸目标 */
    font-size: 14px;
  }
}

/* 历史记录覆盖层样式 */
.history-overlay {
  position: fixed;
  top: 0;
  left: 0;
  width: 100%;
  height: 100%;
  background-color: rgba(0, 0, 0, 0.5);
  display: flex;
  align-items: center;
  justify-content: center;
  z-index: 2000;
  backdrop-filter: blur(4px);
}

.history-container {
  max-width: 95vw;
  max-height: 95vh;
  width: 950px;
}

/* 确保vue3-photo-preview在历史记录对话框之上 */
:deep(.PhotoView-Portal) {
  z-index: 5000 !important;
}

:deep(.PhotoView) {
  z-index: 5000 !important;
}

:deep(.PhotoView-Slider) {
  z-index: 5000 !important;
}

:deep(.PhotoView-Backdrop) {
  z-index: 5000 !important;
}

:deep(.PhotoView-PhotoWrap) {
  z-index: 5000 !important;
}

/* 确保所有可能的vue3-photo-preview相关元素都有足够高的z-index */
:deep([class*="PhotoView"]) {
  z-index: 5000 !important;
}

:deep([class*="photo-slider"]) {
  z-index: 5000 !important;
}

:deep([class*="PhotoSlider"]) {
  z-index: 5000 !important;
}

/* 统一图片上传样式 */
.unified-image-upload {
  display: flex;
  flex-direction: column;
  gap: 12px;
  width: 100%;
  overflow: hidden;
  padding: 0;
  margin: 0;
}

.unified-images-grid {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 12px;
  margin-bottom: 8px;
  width: 100%;
  max-width: 450px;
  box-sizing: border-box;
  grid-auto-rows: minmax(140px, auto);
}

.unified-image-slot {
  display: flex;
  flex-direction: column;
  gap: 8px;
  width: 100%;
  min-width: 0;
  max-width: 140px;
  box-sizing: border-box;
}

.unified-image-container {
  position: relative !important;
  width: 100% !important;
  height: 120px !important;
  min-height: 120px !important;
  max-height: 120px !important;
  aspect-ratio: 1 !important;
  border-radius: 8px;
  overflow: hidden;
  border: 2px solid #e4e7ed;
  transition: all 0.3s ease;
  background: #fafbfc;
  flex-shrink: 0 !important;
  box-sizing: border-box !important;
}

.unified-image-container:hover {
  border-color: #409EFF;
  box-shadow: 0 6px 16px rgba(64, 158, 255, 0.2);
}

.unified-image-container:hover .unified-preview-image {
  transform: scale(1.05);
}

.unified-preview-image {
  width: 100%;
  height: 100%;
  object-fit: contain;
  cursor: pointer;
  background: #f8f9fa;
  display: block;
  transition: transform 0.3s ease;
}

.unified-loading-overlay {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(0, 0, 0, 0.5);
  display: flex;
  align-items: center;
  justify-content: center;
  color: white;
  font-size: 16px;
}

.unified-image-info {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  min-height: 24px;
  width: 100%;
  flex-shrink: 0;
}

.unified-image-name {
  flex: 1;
  font-size: 12px;
  color: #606266;
  line-height: 1.2;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  min-width: 0;
}

.unified-delete-btn {
  width: 24px;
  height: 24px;
  min-height: 24px;
  padding: 0;
  background: #f56c6c;
  border: none;
  flex-shrink: 0;
}

.unified-delete-btn:hover {
  background: #f78989;
  transform: scale(1.1);
}

/* 空白上传槽位样式 */
.empty-slot .unified-upload-container {
  width: 100% !important;
  height: 120px !important;
  min-height: 120px !important;
  max-height: 120px !important;
  aspect-ratio: 1 !important;
  border: 2px dashed #dcdfe6;
  border-radius: 8px;
  background: #fafbfc;
  display: flex !important;
  flex-direction: column !important;
  align-items: center !important;
  justify-content: center !important;
  cursor: pointer;
  transition: all 0.3s ease;
  flex-shrink: 0 !important;
  box-sizing: border-box !important;
}

.empty-slot .unified-upload-container:hover {
  border-color: #409EFF;
  background: #f0f9ff;
  box-shadow: 0 6px 16px rgba(64, 158, 255, 0.15);
}

.unified-upload-icon {
  font-size: 24px;
  color: #8c939d;
  margin-bottom: 4px;
  transition: all 0.3s ease;
}

.empty-slot .unified-upload-container:hover .unified-upload-icon {
  color: #409EFF;
  transform: scale(1.1);
}

.unified-upload-text {
  font-size: 12px;
  color: #606266;
  font-weight: 500;
}

.unified-upload-info {
  display: flex;
  align-items: center;
  justify-content: center;
  min-height: 24px;
  width: 100%;
  flex-shrink: 0;
}

.unified-upload-hint {
  font-size: 10px;
  color: #909399;
  text-align: center;
  line-height: 1.2;
}

/* 响应式优化 */
@media (max-width: 480px) {
  .unified-images-grid {
    grid-template-columns: repeat(2, 1fr) !important;
    gap: 10px !important;
    max-width: 300px !important;
  }

  .unified-image-container,
  .empty-slot .unified-upload-container {
    height: 100px !important;
    min-height: 100px !important;
    max-height: 100px !important;
  }

  .unified-upload-icon {
    font-size: 20px;
  }

  .unified-upload-text {
    font-size: 11px;
  }
}

/* 表格图片预览样式 */
.table-images-container {
  position: relative;
  width: 100%;
}

.table-images-grid {
  display: flex;
  gap: 4px;
  align-items: center;
  justify-content: flex-start;
  flex-wrap: nowrap;
}

.table-image-item {
  flex-shrink: 0;
}

.table-thumbnail {
  width: 40px;
  height: 40px;
  object-fit: cover;
  border-radius: 6px;
  cursor: pointer;
  transition: all 0.3s ease;
  border: 1px solid #e4e7ed;
}

.table-thumbnail:hover {
  transform: scale(1.1);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
  border-color: #409EFF;
}

.no-image {
  color: #c0c4cc;
  font-size: 14px;
}

/* Element Plus Tooltip 自定义样式 */
:deep(.image-preview-tooltip) {
  max-width: 300px !important;
  padding: 12px !important;
}
</style>