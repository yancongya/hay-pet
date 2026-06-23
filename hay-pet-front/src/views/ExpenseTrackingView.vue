<template>
  <div class="expense-tracking-view">
    <div v-if="!currentPetId" class="no-pet-selected">
      <el-empty description="请先在左侧选择一个宠物以查看或记录花费"></el-empty>
    </div>
    <div v-else>
      <!-- 页面标题和操作按钮 - 使用预设组件 -->
      <PageHeaderBar
        title="花费追踪"
        subtitle="管理您的宠物花费记录"
        header-class="page-header--warning"
      >
        <template #title-extra>
          <el-button
            text
            size="small"
            @click="toggleAmountVisibility"
            class="privacy-toggle-btn"
            :title="showAmounts ? '隐藏金额' : '显示金额'"
          >
            <el-icon>
              <component :is="showAmounts ? 'View' : 'Hide'" />
            </el-icon>
          </el-button>
        </template>
        <template #actions>
          <!-- AI分析配置按钮 -->
          <el-button
            v-if="expenseRecords.length > 0"
            type="warning"
            @click="handleOpenAiConfigPanel"
            class="ai-analysis-btn"
            size="large"
          >
            <el-icon><DataAnalysis /></el-icon>
            AI智能分析
          </el-button>

          <!-- 添加花费记录按钮 -->
          <el-button
            class="add-btn"
            type="primary"
            size="large"
            @click="openAddDialog"
          >
            <el-icon class="add-icon">
              <Plus />
            </el-icon>
            <span class="btn-text">添加花费记录</span>
          </el-button>
        </template>
      </PageHeaderBar>



      <!-- 统计信息卡片 - 移到最上面 -->
      <div class="stats-section">
        <div class="stats-grid">
          <!-- 总花费卡片 -->
          <el-card class="stat-card total-expense" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Money /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">总花费</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 60%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 40%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ formatAmountWithPrivacy(totalExpenses) }}</div>
                  <div class="stat-date">全部记录</div>
                </template>
              </div>
            </div>
          </el-card>

          <!-- 平均花费卡片 -->
          <el-card class="stat-card average-expense" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><TrendCharts /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">平均花费</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 50%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 70%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ formatAmountWithPrivacy(averageExpense) }}</div>
                  <div class="stat-date">每条记录</div>
                </template>
              </div>
            </div>
          </el-card>

          <!-- 最高花费卡片 -->
          <el-card class="stat-card highest-expense" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><DataAnalysis /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">最高花费</div>
                <div v-if="loading" class="stat-skeleton">
                  <el-skeleton animated>
                    <template #template>
                      <el-skeleton-item variant="text" style="width: 80%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 60%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ formatAmountWithPrivacy(highestExpense) }}</div>
                  <div class="stat-date">单笔最高</div>
                </template>
              </div>
            </div>
          </el-card>

          <!-- 当前时间段总消费卡片 - 可点击切换时间维度 -->
          <el-card
            class="stat-card current-period-expense clickable-stat-card"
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
                      <el-skeleton-item variant="text" style="width: 70%; height: 24px; margin-bottom: 8px;" />
                      <el-skeleton-item variant="text" style="width: 50%; height: 16px;" />
                    </template>
                  </el-skeleton>
                </div>
                <template v-else>
                  <div class="stat-value">{{ formatAmountWithPrivacy(currentPeriodTotalExpense) }}</div>
                  <div class="stat-date">{{ currentPeriodTitle }}</div>
                  <div class="cycle-hint">点击切换时间维度</div>
                </template>
              </div>
            </div>
          </el-card>
        </div>
      </div>

      <!-- 快速记账面板 -->
      <div class="quick-expense-section">
        <el-card class="quick-expense-card" shadow="hover">
          <template #header>
            <div class="quick-expense-header">
              <span class="quick-expense-title">快速记账</span>
              <div class="quick-expense-header-right">
                <div v-if="quickForm.category" class="selected-category-hint">
                  当前选中分类：<span class="category-name">{{ quickForm.category }}</span>
                </div>
                <div v-else class="no-category-hint">
                  💡 点击分类标签选择分类，然后输入金额进行快速记账
                </div>
              </div>
            </div>
          </template>

          <div class="quick-expense-content">
            <!-- 分类标签面板 -->
            <div class="category-tags-section">
              <div class="section-label">消费分类</div>
              <div class="category-tags-container">
                <!-- 全部标签 -->
                <StandardTag
                  text="全部"
                  variant="primary"
                  :active="selectedCategory === ''"
                  :editable="false"
                  :deletable="false"
                  :draggable="false"
                  :show-actions="false"
                  :color="getAllTagColor(selectedCategory === '')"
                  :backgroundColor="getAllTagBackground(selectedCategory === '')"
                  :borderColor="getAllTagBorderColor(selectedCategory === '')"
                  class="all-category-tag"
                  @click="handleCategoryFilter('')"
                />

                <!-- 可拖拽的分类标签 -->
                <VueDraggable
                  v-model="expenseCategories"
                  v-bind="dragOptions"
                  @start="onDragStart"
                  @end="onDragEnd"
                  item-key="id"
                  class="draggable-categories"
                >
                  <template #item="{ element: category }">
                    <StandardTag
                      :text="category.name"
                      variant="primary"
                      :active="selectedCategory === category.name"
                      :editable="true"
                      :deletable="true"
                      :draggable="true"
                      :color="getTagTextColor(category.color, selectedCategory === category.name)"
                      :backgroundColor="getTagBackground(category.color, selectedCategory === category.name)"
                      :borderColor="getTagBorderColor(category.color, selectedCategory === category.name)"
                      :class="{ 'is-dragging': isDragging }"
                      @click="handleCategoryFilter(category.name)"
                      @dblclick="handleQuickAddByCategory(category.name)"
                      @edit="handleEditCategory(category)"
                      @delete="handleDeleteCategory(category)"
                    />
                  </template>
                </VueDraggable>

                <!-- 添加新分类按钮 -->
                <AddButton
                  @click="showAddCategoryDialog = true"
                  tooltip="添加新分类"
                  variant="primary"
                  size="md"
                  animation="rotate"
                />
              </div>
            </div>

            <!-- 快速输入区域 -->
            <div class="quick-input-section">
              <div class="quick-input-form">
                <el-input-number
                  v-model="quickForm.amount"
                  :precision="2"
                  :step="0.1"
                  :min="0"
                  placeholder="金额"
                  class="amount-input"
                  size="default"
                />
                <el-input
                  v-model="quickForm.description"
                  placeholder="备注（可选）"
                  class="description-input"
                  size="default"
                  clearable
                />
                <!-- 快速图片上传 -->
                <div class="quick-image-upload-container" @mouseenter="showImageTooltip" @mouseleave="hideImageTooltip">
                  <el-upload
                    ref="quickUploadRef"
                    :show-file-list="false"
                    :before-upload="handleQuickBeforeUpload"
                    :on-change="handleQuickImageChange"
                    :auto-upload="false"
                    accept="image/*"
                    class="quick-image-uploader"
                  >
                    <!-- 带进度条效果的按钮 -->
                    <el-button
                      size="default"
                      :type="quickForm.images.length > 0 ? 'success' : 'default'"
                      class="quick-image-btn"
                      :class="{ 'uploading': quickImageUploading }"
                      :disabled="quickForm.images.length >= 3"
                    >
                      <!-- 进度条填充背景 -->
                      <div
                        v-if="quickImageUploading"
                        class="button-progress-fill"
                        :style="{ width: quickUploadProgress + '%' }"
                      ></div>

                      <!-- 按钮内容 -->
                      <span class="button-content">
                        <el-icon><Camera /></el-icon>
                        <span class="button-text">
                          {{ getImageButtonText() }}
                        </span>
                      </span>
                    </el-button>
                  </el-upload>

                  <!-- 悬浮预览面板 -->
                  <PhotoProvider v-if="quickForm.images.length > 0 && showTooltip">
                    <div
                      class="image-tooltip"
                      :class="`images-${quickForm.images.length}`"
                    >
                      <div class="tooltip-content">
                        <div class="images-grid">
                          <div
                            v-for="(image, index) in quickForm.images"
                            :key="index"
                            class="image-item"
                          >
                            <PhotoConsumer
                              :src="image.preview"
                              :intro="`快速记录图片 ${index + 1}`"
                            >
                              <img :src="image.preview" alt="预览" class="tooltip-image clickable-image" />
                            </PhotoConsumer>
                            <div class="image-overlay">
                              <el-button
                                type="danger"
                                size="small"
                                circle
                                class="delete-btn"
                                @click.stop="removeQuickImage(index)"
                              >
                                <el-icon><Close /></el-icon>
                              </el-button>
                            </div>
                            <div class="image-info">
                              <p class="file-name">{{ image.file.name }}</p>
                              <p class="file-size">{{ formatFileSize(image.file.size) }}</p>
                            </div>
                          </div>
                        </div>
                      </div>
                      <div class="tooltip-arrow"></div>
                    </div>
                  </PhotoProvider>
                </div>
                <div class="quick-action-buttons">
                  <el-button
                    type="primary"
                    class="quick-add-btn"
                    :disabled="!canQuickSubmit"
                    :loading="quickSubmitting"
                    @click="submitQuickExpense"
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
                    详细记录
                  </el-button>
                </div>
              </div>
            </div>
          </div>
        </el-card>
      </div>

      <!-- 数据分析图表 - 可折叠 -->
      <div class="expense-overview-section" :class="{ 'chart-collapsed': isChartCollapsed }">
        <el-card class="expense-chart-card" shadow="hover">
          <template #header>
            <div class="chart-card-header">
              <!-- 左侧：标题和折叠按钮 -->
              <div class="header-left">
                <span class="chart-title">数据分析</span>
                <el-button
                  text
                  size="small"
                  @click="toggleChartCollapse"
                  class="collapse-btn"
                >
                  <el-icon>
                    <component :is="isChartCollapsed ? 'ArrowDown' : 'ArrowUp'" />
                  </el-icon>
                  {{ isChartCollapsed ? '展开' : '折叠' }}
                </el-button>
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

                <!-- 图表类型切换 -->
                <div class="chart-type-selector">
                  <EnhancedViewToggle
                    v-model="chartType"
                    :options="chartTypeOptions"
                    @change="handleChartTypeChange"
                  />
                </div>
              </div>
            </div>
          </template>
          <el-collapse-transition>
            <div v-show="!isChartCollapsed" class="chart-content" :class="{ expanding: isAnimating && !isChartCollapsed }">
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
              <div v-else class="chart-container">
                <v-chart
                  ref="chartRef"
                  class="expense-chart"
                  :option="chartOption"
                  :key="`chart-${chartType}-${timeDimension}`"
                  autoresize
                  :init-options="{ width: 'auto', height: 'auto' }"
                  @click="handleChartClick"
                />
              </div>
            </div>
          </el-collapse-transition>
        </el-card>
      </div>

      <!-- 花费记录表格 -->
      <div class="expense-records-section" :class="{ 'chart-collapsed': isChartCollapsed }">
        <el-card shadow="hover">
          <template #header>
            <div class="table-header">
              <div class="table-title-section">
                <span class="table-title">历史记录</span>
                <span v-if="selectedCategory || selectedDate" class="filter-status">
                  （筛选：
                  <span v-if="selectedCategory">{{ selectedCategory }}</span>
                  <span v-if="selectedCategory && selectedDate"> + </span>
                  <span v-if="selectedDate">{{ formatFilterDate(selectedDate, selectedDateType) }}</span>
                  ）
                </span>
                <div class="record-info">
                  <span class="record-count">
                    共 {{ totalRecords }} 条记录
                  </span>
                  <span class="page-info">
                    第 {{ currentPage }} 页，每页 {{ pageSize }} 条
                  </span>
                  <el-button
                    text
                    size="small"
                    @click="showPageSizeSettings"
                    class="page-size-btn"
                    title="设置每页显示条数"
                  >
                    <el-icon><Setting /></el-icon>
                  </el-button>
                </div>
              </div>
              <div class="table-actions">
                <!-- 导出导入按钮组 -->
                <div class="export-import-group">
                  <el-button
                    type="primary"
                    size="small"
                    @click="openExportDialog"
                    :disabled="expenseRecords.length === 0"
                  >
                    <el-icon><Download /></el-icon>
                    <span class="btn-text">导出</span>
                  </el-button>
                  <el-button
                    type="success"
                    size="small"
                    @click="openImportDialog"
                  >
                    <el-icon><Upload /></el-icon>
                    <span class="btn-text">导入</span>
                  </el-button>
                </div>

                <el-button
                  v-if="selectedCategory || selectedDate"
                  type="info"
                  size="small"
                  plain
                  @click="clearAllFilters"
                  class="clear-filter-btn"
                >
                  <el-icon><Close /></el-icon>
                  清除筛选
                </el-button>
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
          </template>

          <!-- 表格加载状态 -->
          <div v-if="loading" class="table-skeleton">
            <el-skeleton animated>
              <template #template>
                <div class="skeleton-table">
                  <div class="skeleton-table-header">
                    <el-skeleton-item variant="text" style="width: 15%;" />
                    <el-skeleton-item variant="text" style="width: 15%;" />
                    <el-skeleton-item variant="text" style="width: 15%;" />
                    <el-skeleton-item variant="text" style="width: 35%;" />
                    <el-skeleton-item variant="text" style="width: 20%;" />
                  </div>
                  <div v-for="i in 5" :key="i" class="skeleton-table-row">
                    <el-skeleton-item variant="text" style="width: 15%;" />
                    <el-skeleton-item variant="text" style="width: 15%;" />
                    <el-skeleton-item variant="text" style="width: 15%;" />
                    <el-skeleton-item variant="text" style="width: 35%;" />
                    <el-skeleton-item variant="text" style="width: 20%;" />
                  </div>
                </div>
              </template>
            </el-skeleton>
          </div>

          <!-- 实际表格 -->
          <el-table
            ref="tableRef"
            v-else-if="expenseRecords.length > 0"
            :data="sortedExpenseRecords"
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
            <el-table-column label="类别" width="120" align="center" header-align="center">
              <template #default="{ row }">
                <el-tag :type="getCategoryTagType(row.category)" size="default">{{ row.category }}</el-tag>
              </template>
            </el-table-column>
            <el-table-column label="金额" width="150" align="center" header-align="center">
              <template #header>
                <div class="column-header">
                  <span>金额</span>
                  <div class="sort-buttons">
                    <el-button
                      link
                      size="small"
                      :type="sortConfig.field === 'amount' && sortConfig.order === 'asc' ? 'primary' : 'info'"
                      @click="handleSort('amount', 'asc')"
                      title="按金额升序排列（低到高）"
                    >
                      <el-icon><ArrowUp /></el-icon>
                    </el-button>
                    <el-button
                      link
                      size="small"
                      :type="sortConfig.field === 'amount' && sortConfig.order === 'desc' ? 'primary' : 'info'"
                      @click="handleSort('amount', 'desc')"
                      title="按金额降序排列（高到低）"
                    >
                      <el-icon><ArrowDown /></el-icon>
                    </el-button>
                  </div>
                </div>
              </template>
              <template #default="{ row }">
                <div class="amount-cell">
                  <el-tag type="danger" size="large" class="amount-tag">{{ formatAmountWithPrivacy(row.amount) }}</el-tag>
                </div>
              </template>
            </el-table-column>
            <el-table-column label="描述" align="center" header-align="center">
              <template #default="{ row }">
                <span class="description-text">{{ showAmounts ? (row.description || '-') : '***' }}</span>
              </template>
            </el-table-column>
            <el-table-column label="图片" width="180" align="center" header-align="center">
              <template #default="{ row }">
                <div class="image-cell" :data-record-id="row.id">
                  <!-- 隐私模式下显示占位符 -->
                  <div v-if="!showAmounts && getAllImages(row).length > 0" class="privacy-image-placeholder">
                    <div class="privacy-placeholder-grid" :class="`images-count-${getAllImages(row).length}`">
                      <div
                        v-for="index in Math.min(getAllImages(row).length, 3)"
                        :key="index"
                        class="privacy-placeholder-item"
                      >
                        <el-icon class="privacy-image-icon"><Camera /></el-icon>
                      </div>
                    </div>
                  </div>
                  <!-- 正常模式下显示图片 -->
                  <div v-else-if="showAmounts && getAllImages(row).length > 0" class="table-images-container">
                    <PhotoProvider>
                      <div
                        class="table-images-grid"
                        :class="`images-count-${getAllImages(row).length}`"
                      >
                        <div
                          v-for="(imageUrl, index) in getAllImages(row).slice(0, 3)"
                          :key="index"
                          class="table-image-item"
                        >
                          <el-tooltip
                            effect="light"
                            placement="top"
                            :show-after="300"
                            :hide-after="100"
                          >
                            <template #content>
                              <div class="tooltip-image-preview">
                                <img
                                  :src="imageUrl"
                                  alt="预览图"
                                  class="tooltip-preview-image"
                                  @error="handleImageError"
                                  @load="handleImageLoad"
                                />
                              </div>
                            </template>

                            <PhotoConsumer
                              :src="imageUrl"
                              :intro="`花费记录图片 ${index + 1}`"
                            >
                              <img
                                :src="imageUrl"
                                alt="花费图片"
                                class="table-thumbnail"
                                @error="handleImageError"
                                @load="handleImageLoad"
                              />
                            </PhotoConsumer>
                          </el-tooltip>
                        </div>
                      </div>
                    </PhotoProvider>
                  </div>
                  <span v-else class="no-image">-</span>
                </div>
              </template>
            </el-table-column>
            <el-table-column label="操作" width="150" align="center" header-align="center">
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

          <el-empty v-else-if="!loading && expenseRecords.length === 0" description="还没有花费记录，快去添加吧！">
            <el-button type="primary" @click="openAddDialog">
              <el-icon><Plus /></el-icon>
              添加第一条记录
            </el-button>
          </el-empty>
        </el-card>
      </div>

      <!-- 添加/编辑花费记录对话框 -->
      <el-dialog
        v-model="showDialog"
        :title="isEditing ? '编辑花费记录' : '添加花费记录'"
        width="650px"
        @closed="handleDialogClosed"
        :close-on-click-modal="false"
        :close-on-press-escape="false"
      >
        <el-form :model="expenseForm" label-width="80px" :rules="rules" ref="formRef">
          <el-form-item label="日期" prop="date">
            <el-date-picker
              v-model="expenseForm.date"
              type="datetime"
              placeholder="选择日期和时间"
              format="YYYY-MM-DD HH:mm"
              style="width: 100%"
            />
          </el-form-item>
          <el-form-item label="类别" prop="category">
            <el-select v-model="expenseForm.category" placeholder="选择类别" style="width: 100%;">
              <el-option
                v-for="category in sortedCategories"
                :key="category.id"
                :label="category.name"
                :value="category.name"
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
                  <span>{{ category.name }}</span>
                </div>
              </el-option>
            </el-select>
          </el-form-item>
          <el-form-item label="金额" prop="amount">
            <div class="amount-input-group">
              <el-button
                text
                size="small"
                @click="decreaseAmount"
                class="amount-btn"
              >
                <el-icon><Minus /></el-icon>
              </el-button>
              <el-input-number
                v-model="expenseForm.amount"
                :precision="2"
                :step="0.1"
                :min="0"
                :controls="false"
                style="width: 200px"
              />
              <el-button
                text
                size="small"
                @click="increaseAmount"
                class="amount-btn"
              >
                <el-icon><Plus /></el-icon>
              </el-button>
              <span class="unit-label">元</span>
            </div>
          </el-form-item>
          <el-form-item label="备注" prop="description">
            <el-input
              v-model="expenseForm.description"
              type="textarea"
              :rows="2"
              placeholder="输入备注信息（可选）"
            />
          </el-form-item>
          <el-form-item label="图片" prop="image">
            <div class="unified-image-upload">
              <!-- 统一的图片容器网格 -->
              <div class="unified-images-grid">
                <!-- 已上传的图片 -->
                <PhotoProvider>
                  <div
                    v-for="(image, index) in expenseForm.images"
                    :key="index"
                    class="unified-image-slot"
                  >
                    <PhotoConsumer
                      :src="image.preview || image.url"
                      :intro="`花费记录图片 ${index + 1} - ${image.file?.name || '已上传图片'}`"
                    >
                      <div class="unified-image-container">
                        <img
                          :src="image.preview || image.url"
                          alt="预览图"
                          class="unified-preview-image"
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
                        @click="removeDetailImage(index)"
                        :disabled="image.uploading"
                      >
                        <el-icon><Close /></el-icon>
                      </el-button>
                    </div>
                  </div>
                </PhotoProvider>

                <!-- 空白上传槽位 -->
                <div
                  v-for="emptyIndex in Math.max(0, 3 - expenseForm.images.length)"
                  :key="`empty-${emptyIndex}`"
                  class="unified-image-slot empty-slot"
                >
                  <div class="unified-upload-container" @click="triggerUpload">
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

              <!-- 隐藏的上传组件 -->
              <el-upload
                ref="uploadRef"
                :show-file-list="false"
                :before-upload="handleBeforeUpload"
                :on-change="handleImageChange"
                :auto-upload="false"
                accept="image/*"
                multiple
                :limit="3"
                style="display: none;"
              >
              </el-upload>

              <!-- 上传提示/进度条区域 -->
              <div class="upload-tips-container">
                <transition name="upload-transition" mode="out-in">
                  <!-- 上传进度条 -->
                  <div v-if="uploadState.isUploading" key="progress" class="upload-progress-wrapper">
                    <div class="progress-info">
                      <el-icon class="progress-icon rotating"><Loading /></el-icon>
                      <span class="progress-text">正在上传图片...</span>
                    </div>
                    <el-progress
                      :percentage="uploadState.overallProgress"
                      :status="uploadState.overallProgress === 100 ? 'success' : ''"
                      :stroke-width="8"
                      :show-text="false"
                      class="enhanced-progress-bar"
                    />
                  </div>
                  <!-- 上传提示 -->
                  <div v-else key="tips" class="unified-upload-tips">
                    支持 JPG、PNG、WebP 格式，最多3张图片
                  </div>
                </transition>
              </div>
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

      <!-- 添加/编辑分类对话框 -->
      <TypeManagementDialog
        v-model="showAddCategoryDialog"
        :is-edit-mode="isEditCategoryMode"
        type-label="分类"
        :data="categoryForm"
        :predefined-colors="predefinedCategoryColors"
        @save="handleCategorySave"
        @cancel="handleCategoryCancel"
        @closed="resetCategoryDialog"
      />

      <!-- 编辑分类对话框 -->
      <TypeManagementDialog
        v-model="showEditCategoryDialog"
        :is-edit-mode="true"
        type-label="分类"
        :data="categoryForm"
        :predefined-colors="predefinedCategoryColors"
        @save="handleCategorySave"
        @cancel="handleCategoryCancel"
        @closed="resetCategoryDialog"
      />



    </div>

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

    <!-- 页面大小设置对话框 -->
    <el-dialog
      v-model="showPageSizeDialog"
      title="设置每页显示条数"
      width="400px"
      :before-close="() => showPageSizeDialog = false"
    >
      <div class="page-size-setting">
        <p class="setting-description">设置历史记录表格每页显示的记录条数（5-50条）</p>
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

    <!-- 导出对话框 -->
    <ExpenseExportDialog
      v-model="showExportDialog"
      :records="expenseRecords"
      :pet-info="currentPetInfo"
      @exported="handleExportSuccess"
    />

    <!-- 导入对话框 -->
    <ExpenseImportDialog
      v-model="showImportDialog"
      :pet-info="currentPetInfo"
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
              :expense-records="expenseRecords"
              :visible="showAiConfigPanel"
              analysis-type="expense"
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
              :statistics="aiAnalysisStatistics"
              :prompt-data="aiAnalysisPromptData"
              :is-streaming="aiAnalyzing"
              :typing-speed="0"
              :saving-report="savingReport"
              analysis-type="expense"
              report-title="AI花费分析报告"
              report-subtitle="宠物消费行为评估与建议"
              @close="handleAnalysisReportClose"
              @save="saveAnalysisReport"
              @export="exportAiAnalysis"
              @regenerate="handleRegenerateAnalysis"
            />
          </div>
        </Transition>
      </div>
    </Transition>

    <!-- AI分析历史记录管理器 -->
    <Transition name="panel-fade" appear>
      <div v-if="showAnalysisHistoryManager" class="analysis-history-overlay">
        <Transition name="panel-scale" appear>
          <div v-if="showAnalysisHistoryManager" class="analysis-history-container">
            <AnalysisHistoryManager
              :visible="showAnalysisHistoryManager"
              initial-filter="expense"
              @close="showAnalysisHistoryManager = false"
            />
          </div>
        </Transition>
      </div>
    </Transition>
  </div>
</template>

<script setup lang="ts">
import { ref, computed, onMounted, onBeforeUnmount, onUnmounted, watch, nextTick } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';

// 消息提示辅助函数
const showMessage = (message: string, type: 'success' | 'error' | 'warning' | 'info' = 'info') => {
  ElMessage({ message, type });
};

// 文件大小格式化函数
const formatFileSize = (bytes: number): string => {
  if (bytes === 0) return '0 B';
  const k = 1024;
  const sizes = ['B', 'KB', 'MB', 'GB'];
  const i = Math.floor(Math.log(bytes) / Math.log(k));
  return parseFloat((bytes / Math.pow(k, i)).toFixed(1)) + ' ' + sizes[i];
};
import {
  Plus, Delete, Edit, Money, TrendCharts, DataAnalysis, Calendar, ArrowUp, ArrowDown, ArrowLeft, ArrowRight,
  Food, FirstAidKit, Basketball, ShoppingBag, Brush, MoreFilled, Close, Minus, RefreshRight, Camera,
  Loading, InfoFilled, Setting, View, Hide, Download, Upload
} from '@element-plus/icons-vue';
import EnhancedViewToggle from '@/components/common/EnhancedViewToggle.vue';
import StandardTag from '@/components/common/StandardTag.vue';
import TypeManagementDialog from '@/components/common/TypeManagementDialog.vue';
import AddButton from '@/components/common/AddButton.vue';
import PageHeaderBar from '@/components/common/PageHeaderBar.vue';
import StandardColorPicker from '@/components/common/StandardColorPicker.vue';
import ExpenseExportDialog from '@/components/export/ExpenseExportDialog.vue';
import ExpenseImportDialog from '@/components/import/ExpenseImportDialog.vue';
import AiAnalysisConfigPanel from '@/components/ai/AiAnalysisConfigPanel.vue';
import AnalysisHistoryManager from '@/components/ai/AnalysisHistoryManager.vue';
import StreamingText from '@/components/common/StreamingText.vue';
import ProfessionalAnalysisReport from '@/components/ai/ProfessionalAnalysisReport.vue';
import AnalysisReportService from '@/services/analysisReportService.js';
import VueDraggable from 'vuedraggable';
import VChart from 'vue-echarts';
import { usePetStore } from '@/stores/pet';
import { supabase } from '@/utils/supabase';
import { globalSettings } from '@/utils/settings';
import { useRouter } from 'vue-router';
import { PhotoProvider, PhotoConsumer } from 'vue3-photo-preview';
import 'vue3-photo-preview/dist/index.css';
import { storageManager } from '@/services/storage/StorageManager.js';
import { ExpenseImageAdapter } from '@/services/expenseImageAdapter.js';



const petStore = usePetStore();
const router = useRouter();



const expenseRecords = ref<any[]>([]);
const selectedRecords = ref<any[]>([]);
const showDialog = ref(false);
const showExportDialog = ref(false);
const showImportDialog = ref(false);
const isEditing = ref(false);
const loading = ref(true); // 初始状态为加载中
const submitting = ref(false);
const quickSubmitting = ref(false);
const formRef = ref();
const chartRef = ref();
const tableRef = ref();

// 时间维度切换相关状态
const timeDimension = ref<'month' | 'quarter' | 'year'>('month');
const currentDate = ref(new Date());

// 图表类型切换相关状态
const chartType = ref<'line' | 'pie' | 'bar' | 'doughnut'>('line');

// 时间维度选项
const timeDimensionOptions = [
  { value: 'month', label: '月视图' },
  { value: 'quarter', label: '季度视图' },
  { value: 'year', label: '年视图' }
];

// 图表类型选项
const chartTypeOptions = [
  { value: 'line', label: '趋势图' },
  { value: 'bar', label: '柱状图' },
  { value: 'pie', label: '饼图' },
  { value: 'doughnut', label: '环形图' }
];

// 排序配置
const sortConfig = ref({
  field: 'date' as 'date' | 'amount',
  order: 'desc' as 'asc' | 'desc'
});

const expenseForm = ref({
  amount: null as number | null,
  date: '',
  category: '',
  description: '',
  images: [] as Array<{
    file?: File;
    preview: string;
    url?: string;
    path?: string;
    uploading?: boolean;
    progress?: number;
    fileId?: string; // 添加文件唯一标识
  }>
});

// 图表折叠状态
const isChartCollapsed = ref(false);
const isAnimating = ref(false);

// 时间选择器状态
const showTimePicker = ref(false);
const tempSelectedDate = ref('');
const tempSelectedYear = ref(new Date().getFullYear());
const tempSelectedQuarter = ref(1);

// 分页相关状态
const currentPage = ref(1);
const pageSize = ref(20); // 默认每页20条
const showPageSizeDialog = ref(false);
const tempPageSize = ref(20);

// 隐私保护状态
const showAmounts = ref(true);

// 快速记账表单
const quickForm = ref({
  amount: null as number | null,
  category: '',
  description: '',
  images: [] as Array<{
    file: File;
    preview: string;
    url?: string;
    path?: string;
    uploading?: boolean;
    progress?: number;
  }>
});

// 消费分类数据
const expenseCategories = ref<any[]>([]);

// 当前选中的分类（用于筛选）
const selectedCategory = ref('');

// 当前选中的日期（用于筛选）
const selectedDate = ref('');
// 日期筛选类型（day: 按天, month: 按月）
const selectedDateType = ref<'day' | 'month'>('day');

// 对话框状态
const showAddCategoryDialog = ref(false);
const showEditCategoryDialog = ref(false);
const isEditCategoryMode = ref(false);
const editingCategory = ref<any>(null);

// 分类表单
const categoryForm = ref({
  label: '',
  color: '#409EFF'
});

// 拖拽状态
const isDragging = ref(false);

// 拖拽配置
const dragOptions = {
  animation: 300,
  group: 'expense-categories',
  disabled: false,
  ghostClass: 'ghost'
};

// 预定义颜色
const predefinedCategoryColors = [
  '#FF6B6B', '#4ECDC4', '#45B7D1', '#96CEB4',
  '#FFEAA7', '#DDA0DD', '#98D8C8', '#F7DC6F',
  '#409EFF', '#67C23A', '#E6A23C', '#F56C6C',
  '#909399', '#9C27B0', '#FF9800', '#4CAF50'
];

const editingRecord = ref<any>(null);

// AI分析相关状态
const aiAnalyzing = ref(false);
const aiAnalysisResult = ref(null);
const aiAnalysisStatistics = ref(null); // 添加统计数据状态
const aiAnalysisMetadata = ref(null); // 添加元数据状态（包含思考过程）
const showAiAnalysisDialog = ref(false);
const showAiConfigPanel = ref(false);
const showAnalysisHistoryManager = ref(false);
const aiConfigPanelRef = ref();
const professionalAnalysisReportRef = ref();
const aiModelReady = ref(false);
const savingReport = ref(false);
// 跟踪是否从配置面板启动的分析，用于决定关闭报告面板时是否恢复配置面板
const analysisStartedFromConfig = ref(false);
// 保存最后使用的分析配置，用于重新生成
const lastAnalysisConfig = ref(null);
// 跟踪配置面板是否已经初始化过，用于保持状态
const aiConfigPanelInitialized = ref(false);
// 保存prompt数据，用于在报告中查看
const aiAnalysisPromptData = ref(null);

// 上传状态管理
const uploadState = ref({
  isUploading: false,
  overallProgress: 0,
  currentFileIndex: 0,
  totalFiles: 0,
  successCount: 0,
  errorCount: 0,
  uploadSpeed: 0, // KB/s
  estimatedTimeRemaining: 0, // 秒
  startTime: null as number | null,
  uploadedBytes: 0,
  totalBytes: 0
});

// 表单验证规则
const rules = {
  date: [{ required: true, message: '请选择日期', trigger: 'change' }],
  category: [{ required: true, message: '请选择类别', trigger: 'change' }],
  amount: [
    { required: true, message: '请输入金额', trigger: 'blur' },
    { type: 'number', min: 0.01, message: '金额必须大于0', trigger: 'blur' }
  ]
};



const currentPetId = computed(() => {
  // 优先使用petStore中的currentPetId，如果没有则从localStorage获取
  return petStore.currentPetId || localStorage.getItem('currentPetId');
});

// 当前宠物信息
const currentPetInfo = computed(() => {
  const petId = currentPetId.value;
  if (!petId) return null;

  // 从petStore获取宠物信息
  const pet = petStore.pets.find(p => p.id === petId);
  if (pet) {
    return {
      id: pet.id,
      name: pet.name,
      type: pet.type,
      species: pet.species,
      birth_date: pet.birth_date,
      gender: pet.gender,
      weight: pet.weight,
      latest_weight_kg: pet.latest_weight_kg,
      avatar_url: pet.avatar_url,
      notes: pet.notes,
      contract_date: pet.contract_date,
      created_at: pet.created_at,
      updated_at: pet.updated_at
    };
  }

  // 如果petStore中没有，返回基本信息
  return {
    id: petId,
    name: '未知宠物',
    type: '未知',
    species: '未知',
    birth_date: null,
    gender: 'unknown',
    weight: null,
    latest_weight_kg: null,
    avatar_url: null,
    notes: null,
    contract_date: null,
    created_at: null,
    updated_at: null
  };
});

// 当前时间段标题
const currentPeriodTitle = computed(() => {
  const date = currentDate.value;
  const year = date.getFullYear();
  const month = date.getMonth() + 1;
  const quarter = Math.floor(date.getMonth() / 3) + 1;

  switch (timeDimension.value) {
    case 'month':
      return `${year}年${month}月`;
    case 'quarter':
      return `${year}年第${quarter}季度`;
    case 'year':
      return `${year}年`;
    default:
      return '数据视图';
  }
});

// 当前时间段标题（用于统计卡片）
const currentPeriodStatTitle = computed(() => {
  switch (timeDimension.value) {
    case 'month':
      return '当月总消费';
    case 'quarter':
      return '当季总消费';
    case 'year':
      return '当年总消费';
    default:
      return '当前总消费';
  }
});

// 计算当前选择的时间段范围
const currentTimePeriodRange = computed(() => {
  const date = currentDate.value;

  switch (timeDimension.value) {
    case 'month': {
      const start = new Date(date.getFullYear(), date.getMonth(), 1);
      const end = new Date(date.getFullYear(), date.getMonth() + 1, 0, 23, 59, 59);
      return { start, end };
    }
    case 'quarter': {
      const quarter = Math.floor(date.getMonth() / 3);
      const start = new Date(date.getFullYear(), quarter * 3, 1);
      const end = new Date(date.getFullYear(), quarter * 3 + 3, 0, 23, 59, 59);
      return { start, end };
    }
    case 'year': {
      const start = new Date(date.getFullYear(), 0, 1);
      const end = new Date(date.getFullYear(), 11, 31, 23, 59, 59);
      return { start, end };
    }
    default: {
      return {
        start: new Date(date.getTime() - 7 * 24 * 60 * 60 * 1000),
        end: date
      };
    }
  }
});

// 计算时间范围 - 显示所有记录
const currentPeriodRange = computed(() => {
  const now = new Date();

  // 如果没有记录，返回当前时间
  if (expenseRecords.value.length === 0) {
    return {
      start: new Date(now.getTime() - 7 * 24 * 60 * 60 * 1000), // 默认最近7天
      end: now
    };
  }

  // 获取所有记录的时间范围
  const allDates = expenseRecords.value.map(record =>
    new Date(record.date || record.created_at)
  ).sort((a, b) => a.getTime() - b.getTime());

  const earliestDate = allDates[0];
  const latestDate = allDates[allDates.length - 1];

  // 返回全部记录的时间范围
  return {
    start: earliestDate,
    end: latestDate
  };
});

// 筛选当前时间段的数据（用于图表分析）
const filteredExpenseRecords = computed(() => {
  const { start, end } = currentTimePeriodRange.value;

  return expenseRecords.value.filter(record => {
    const recordDate = new Date(record.date || record.created_at);
    return recordDate >= start && recordDate <= end;
  });
});

// 排序后的花费记录（应用分类筛选，不分页）
const allSortedExpenseRecords = computed(() => {
  if (!categoryFilteredRecords.value.length) return [];

  const records = [...categoryFilteredRecords.value];

  return records.sort((a, b) => {
    let valueA, valueB;

    if (sortConfig.value.field === 'date') {
      valueA = new Date(a.date || a.created_at).getTime();
      valueB = new Date(b.date || b.created_at).getTime();
    } else {
      valueA = a.amount;
      valueB = b.amount;
    }

    if (sortConfig.value.order === 'asc') {
      return valueA - valueB;
    } else {
      return valueB - valueA;
    }
  });
});

// 分页后的花费记录（用于表格显示）
const sortedExpenseRecords = computed(() => {
  const allRecords = allSortedExpenseRecords.value;
  const start = (currentPage.value - 1) * pageSize.value;
  const end = start + pageSize.value;
  return allRecords.slice(start, end);
});

// 总记录数
const totalRecords = computed(() => allSortedExpenseRecords.value.length);

// 筛选当前时间段的数据（用于新的统计卡片）
const currentPeriodExpenseRecords = computed(() => {
  const { start, end } = currentTimePeriodRange.value;

  return expenseRecords.value.filter(record => {
    const recordDate = new Date(record.date || record.created_at);
    return recordDate >= start && recordDate <= end;
  });
});

// 计算属性 - 基于筛选后的数据
const totalExpenses = computed(() => {
  return filteredExpenseRecords.value.reduce((sum, record) => sum + parseFloat(record.amount || 0), 0);
});

const averageExpense = computed(() => {
  if (!filteredExpenseRecords.value.length) return 0;
  return totalExpenses.value / filteredExpenseRecords.value.length;
});

const highestExpense = computed(() => {
  if (!filteredExpenseRecords.value.length) return 0;
  return Math.max(...filteredExpenseRecords.value.map(record => parseFloat(record.amount || 0)));
});

// 当前时间段总消费
const currentPeriodTotalExpense = computed(() => {
  return currentPeriodExpenseRecords.value.reduce((sum, record) => sum + parseFloat(record.amount || 0), 0);
});

// 排序后的分类
const sortedCategories = computed(() => {
  return [...expenseCategories.value].sort((a, b) => (a.order_index || 0) - (b.order_index || 0));
});

// 筛选后的花费记录（基于分类和日期筛选）
const categoryFilteredRecords = computed(() => {
  let filtered = expenseRecords.value;

  // 分类筛选
  if (selectedCategory.value) {
    filtered = filtered.filter(record => record.category === selectedCategory.value);
  }

  // 日期筛选
  if (selectedDate.value) {
    if (selectedDateType.value === 'day') {
      // 按天筛选：精确匹配日期
      filtered = filtered.filter(record => {
        const recordDate = formatDate(record.date || record.created_at);
        return recordDate === selectedDate.value;
      });
    } else if (selectedDateType.value === 'month') {
      // 按月筛选：匹配年月
      filtered = filtered.filter(record => {
        const recordDate = new Date(record.date || record.created_at);
        const [year, month] = selectedDate.value.split('-');
        return recordDate.getFullYear() === parseInt(year) &&
               recordDate.getMonth() === parseInt(month) - 1;
      });
    }
  }

  return filtered;
});

// 生成图表数据的函数
const generateChartData = () => {
  const { start, end } = currentTimePeriodRange.value;
  const records = filteredExpenseRecords.value;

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

// 生成月视图数据（当月每天）
const generateMonthData = (start: Date, end: Date, records: any[]) => {
  const labels: string[] = [];
  const data: number[] = [];

  // 获取当月的天数
  const year = start.getFullYear();
  const month = start.getMonth();
  const daysInMonth = new Date(year, month + 1, 0).getDate();

  // 为当月每一天生成数据
  for (let day = 1; day <= daysInMonth; day++) {
    const currentDate = new Date(year, month, day);
    labels.push(`${day}日`);

    // 查找当天的记录
    const dayRecords = records.filter(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate.getDate() === day &&
             recordDate.getMonth() === month &&
             recordDate.getFullYear() === year;
    });

    const dayTotal = dayRecords.reduce((sum, record) => sum + parseFloat(record.amount || 0), 0);
    data.push(dayTotal);
  }

  return { labels, data };
};

// 生成季度视图数据（当季度各个月）
const generateQuarterData = (start: Date, end: Date, records: any[]) => {
  const labels: string[] = [];
  const data: number[] = [];
  const startMonth = start.getMonth();
  const endMonth = end.getMonth();
  const year = start.getFullYear();

  // 为当季度的每个月生成数据
  for (let month = startMonth; month <= endMonth; month++) {
    labels.push(`${month + 1}月`);

    // 查找当月的记录
    const monthRecords = records.filter(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate.getMonth() === month && recordDate.getFullYear() === year;
    });

    const monthTotal = monthRecords.reduce((sum, record) => sum + parseFloat(record.amount || 0), 0);
    data.push(monthTotal);
  }

  return { labels, data };
};

// 生成年视图数据（当年12个月）
const generateYearData = (start: Date, end: Date, records: any[]) => {
  const labels: string[] = [];
  const data: number[] = [];
  const year = start.getFullYear();

  // 为当年的12个月生成数据
  for (let month = 0; month < 12; month++) {
    labels.push(`${month + 1}月`);

    // 查找当月的记录
    const monthRecords = records.filter(record => {
      const recordDate = new Date(record.date || record.created_at);
      return recordDate.getMonth() === month && recordDate.getFullYear() === year;
    });

    const monthTotal = monthRecords.reduce((sum, record) => sum + parseFloat(record.amount || 0), 0);
    data.push(monthTotal);
  }

  return { labels, data };
};

// 生成类别数据（用于饼图和环形图）
const generateCategoryData = () => {
  const records = filteredExpenseRecords.value;
  if (!records.length) return [];

  const categoryMap = new Map();
  records.forEach(record => {
    const category = record.category || '其他';
    const amount = parseFloat(record.amount || 0);
    categoryMap.set(category, (categoryMap.get(category) || 0) + amount);
  });

  return Array.from(categoryMap.entries()).map(([name, value]) => ({
    name,
    value,
    itemStyle: {
      color: getCategoryColor(name)
    }
  }));
};

// 获取类别颜色
const getCategoryColor = (category: string) => {
  const categoryData = expenseCategories.value.find(cat => cat.name === category);
  return categoryData?.color || '#409EFF';
};

// 图表配置
const chartOption = computed(() => {
  if (!filteredExpenseRecords.value.length) {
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

  const { labels, data } = generateChartData();
  const categoryData = generateCategoryData();

  const baseConfig = {
    title: {
      text: getChartTitle(),
      left: 'center',
      top: 20,
      textStyle: {
        fontSize: 18,
        fontWeight: '600',
        color: '#303133'
      }
    },
    tooltip: {
      trigger: chartType.value === 'line' || chartType.value === 'bar' ? 'axis' : 'item',
      backgroundColor: 'rgba(0, 0, 0, 0.8)',
      borderColor: '#E6A23C',
      borderWidth: 1,
      textStyle: {
        color: '#ffffff'
      },
      formatter: (params: any) => {
        if (chartType.value === 'pie' || chartType.value === 'doughnut') {
          const amountText = showAmounts.value ? `¥${params.value.toFixed(2)}` : '***';
          return `<div style="padding: 6px;">
            <div style="margin-bottom: 6px; font-weight: 600;">${params.name}</div>
            <div style="color: #E6A23C;">● 金额: ${amountText}</div>
            <div style="color: #67C23A;">● 占比: ${params.percent}%</div>
            <div style="color: #909399; font-size: 12px; margin-top: 4px;">💡 点击可筛选此分类</div>
          </div>`;
        } else {
          const point = Array.isArray(params) ? params[0] : params;
          const amountText = showAmounts.value ? `¥${point.value.toFixed(2)}` : '***';
          return `<div style="padding: 6px;">
            <div style="margin-bottom: 6px; font-weight: 600;">${point.name}</div>
            <div style="color: #E6A23C;">● 花费: ${amountText}</div>
            <div style="color: #909399; font-size: 12px; margin-top: 4px;">💡 点击可定位到记录</div>
          </div>`;
        }
      }
    }
  };

  switch (chartType.value) {
    case 'line':
      return {
        ...baseConfig,
        grid: {
          left: '10%',
          right: '5%',
          bottom: '15%',
          top: '25%',
          containLabel: false
        },
        xAxis: {
          type: 'category',
          data: labels,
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
          name: '花费金额 (¥)',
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
            formatter: (value: number) => `¥${value.toFixed(0)}`,
            show: showAmounts.value
          }
        },
        series: [{
          name: '花费金额',
          type: 'line',
          data: data,
          smooth: true,
          symbol: 'circle',
          symbolSize: 8,
          connectNulls: false,
          lineStyle: {
            width: 4,
            color: {
              type: 'linear',
              x: 0,
              y: 0,
              x2: 1,
              y2: 0,
              colorStops: [
                { offset: 0, color: '#E6A23C' },
                { offset: 1, color: '#F56C6C' }
              ]
            },
            shadowColor: 'rgba(230, 162, 60, 0.3)',
            shadowBlur: 10,
            shadowOffsetY: 3
          },
          itemStyle: {
            color: '#E6A23C',
            borderColor: '#ffffff',
            borderWidth: 3,
            shadowColor: 'rgba(230, 162, 60, 0.4)',
            shadowBlur: 8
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
                  color: 'rgba(230, 162, 60, 0.25)'
                },
                {
                  offset: 0.5,
                  color: 'rgba(245, 108, 108, 0.15)'
                },
                {
                  offset: 1,
                  color: 'rgba(230, 162, 60, 0.02)'
                }
              ]
            }
          },
          emphasis: {
            focus: 'series',
            itemStyle: {
              shadowBlur: 15,
              shadowColor: 'rgba(230, 162, 60, 0.6)'
            }
          },
          animationDuration: 2000,
          animationEasing: 'cubicOut'
        }]
      };

    case 'bar':
      return {
        ...baseConfig,
        grid: {
          left: '10%',
          right: '5%',
          bottom: '15%',
          top: '25%',
          containLabel: false
        },
        xAxis: {
          type: 'category',
          data: labels,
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
          name: '花费金额 (¥)',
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
            formatter: (value: number) => `¥${value.toFixed(0)}`,
            show: showAmounts.value
          }
        },
        series: [{
          name: '花费金额',
          type: 'bar',
          data: data,
          barWidth: '60%',
          itemStyle: {
            color: {
              type: 'linear',
              x: 0,
              y: 0,
              x2: 0,
              y2: 1,
              colorStops: [
                { offset: 0, color: '#409EFF' },
                { offset: 1, color: '#67C23A' }
              ]
            },
            borderRadius: [4, 4, 0, 0],
            shadowColor: 'rgba(64, 158, 255, 0.3)',
            shadowBlur: 8,
            shadowOffsetY: 2
          },
          emphasis: {
            itemStyle: {
              shadowBlur: 15,
              shadowColor: 'rgba(64, 158, 255, 0.6)'
            }
          },
          animationDuration: 1500,
          animationEasing: 'cubicOut'
        }]
      };

    case 'pie':
      return {
        ...baseConfig,
        color: categoryData.map(item => item.itemStyle.color), // 添加全局颜色配置
        series: [{
          type: 'pie',
          data: categoryData,
          radius: '70%',
          center: ['50%', '55%'],
          label: {
            show: true,
            fontSize: 12,
            color: '#606266',
            formatter: '{b}: ¥{c}\n({d}%)',
            lineHeight: 16
          },
          labelLine: {
            show: true,
            length: 15,
            length2: 10,
            lineStyle: {
              color: '#E4E7ED'
            }
          },
          itemStyle: {
            borderColor: '#ffffff',
            borderWidth: 2,
            shadowBlur: 8,
            shadowColor: 'rgba(0, 0, 0, 0.1)'
          },
          emphasis: {
            itemStyle: {
              shadowBlur: 15,
              shadowOffsetX: 0,
              shadowColor: 'rgba(0, 0, 0, 0.3)',
              scale: 1.05
            },
            label: {
              fontSize: 14,
              fontWeight: 'bold'
            }
          },
          // 修复动画：改回旋转进场动画
          animationType: 'expansion',
          animationDuration: 1500,
          animationEasing: 'cubicOut',
          animationDelay: (idx: number) => idx * 100
        }]
      };

    case 'doughnut':
      return {
        ...baseConfig,
        color: categoryData.map(item => item.itemStyle.color), // 添加全局颜色配置
        series: [{
          type: 'pie',
          data: categoryData,
          radius: ['40%', '70%'],
          center: ['50%', '55%'],
          label: {
            show: true,
            fontSize: 12,
            color: '#606266',
            formatter: '{b}: ¥{c}\n({d}%)',
            lineHeight: 16
          },
          labelLine: {
            show: true,
            length: 15,
            length2: 10,
            lineStyle: {
              color: '#E4E7ED'
            }
          },
          itemStyle: {
            borderColor: '#ffffff',
            borderWidth: 2,
            shadowBlur: 8,
            shadowColor: 'rgba(0, 0, 0, 0.1)'
          },
          emphasis: {
            itemStyle: {
              shadowBlur: 15,
              shadowOffsetX: 0,
              shadowColor: 'rgba(0, 0, 0, 0.3)',
              scale: 1.05
            },
            label: {
              fontSize: 14,
              fontWeight: 'bold'
            }
          },
          // 修复动画：改回旋转进场动画
          animationType: 'expansion',
          animationDuration: 1500,
          animationEasing: 'cubicOut',
          animationDelay: (idx: number) => idx * 100
        }]
      };

    default:
      return baseConfig;
  }
});

// 获取图表标题
const getChartTitle = () => {
  const titleMap = {
    line: '花费趋势',
    bar: '花费对比',
    pie: '类别分布',
    doughnut: '支出占比'
  };
  return titleMap[chartType.value] || '数据分析';
};

// 工具函数
const formatDate = (date: string | Date) => {
  if (!date) return '';
  return new Date(date).toLocaleDateString('zh-CN');
};

const formatFullDateTime = (datetime: string | Date) => {
  if (!datetime) return '';
  return new Date(datetime).toLocaleString('zh-CN');
};

const formatCurrency = (amount: number | string) => {
  return `¥${parseFloat(amount?.toString() || '0').toFixed(2)}`;
};

const getCategoryTagType = (category: string) => {
  const typeMap: Record<string, string> = {
    '食物': 'success',
    '医疗': 'danger',
    '玩具': 'warning',
    '用品': 'info',
    '美容': 'info',
    '训练': 'success',
    '其他': 'info'
  };
  return typeMap[category] || 'info';
};

// 事件处理函数
const handleTimeDimensionChange = (newDimension: string) => {
  timeDimension.value = newDimension as 'month' | 'quarter' | 'year';
};

const handleChartTypeChange = (newType: string) => {
  chartType.value = newType as 'line' | 'pie' | 'bar' | 'doughnut';
};

// 图表折叠切换
const toggleChartCollapse = async () => {
  if (isAnimating.value) return; // 防止动画期间重复点击

  isAnimating.value = true;

  if (isChartCollapsed.value) {
    // 展开：先展开图表，再重新渲染
    isChartCollapsed.value = false;

    // 等待DOM更新和折叠动画完成
    await nextTick();
    setTimeout(() => {
      // 确保图表重新渲染
      if (chartRef.value) {
        chartRef.value.resize();
      }
      isAnimating.value = false;
    }, 500); // 与CSS动画时间匹配
  } else {
    // 折叠：直接折叠
    isChartCollapsed.value = true;

    // 等待折叠动画完成
    setTimeout(() => {
      isAnimating.value = false;
    }, 500); // 与CSS动画时间匹配
  }
};

// 图表点击事件处理
const handleChartClick = (params: any) => {
  // 检查参数结构
  if (!params || !params.name) {
    return;
  }

  // 根据图表类型处理点击事件
  switch (chartType.value) {
    case 'pie':
    case 'doughnut':
      // 饼图和环形图：根据分类筛选记录
      handleCategoryBasedChartClick(params);
      break;
    case 'line':
    case 'bar':
      // 趋势图和柱状图：根据数据点的名称（日期/时间段）定位到对应记录
      handleTimeBasedChartClick(params);
      break;
  }
};

// 处理基于时间的图表点击（趋势图、柱状图）
const handleTimeBasedChartClick = (params: any) => {
  const clickedLabel = params.name;

  if (chartType.value === 'line') {
    // 趋势图：根据日期筛选记录
    filterByDate(clickedLabel);
  } else if (chartType.value === 'bar') {
    // 柱状图：根据时间维度筛选数据
    filterByTimePeriod(clickedLabel);
  }
};

// 处理基于分类的图表点击（饼图、环形图）
const handleCategoryBasedChartClick = (params: any) => {
  const categoryName = params.name;

  // 筛选该分类的数据
  handleCategoryFilter(categoryName);

  // 滚动到表格顶部
  scrollToTableTop();

  showMessage(`已筛选"${categoryName}"分类的记录`, 'success');
};

// 滚动到表格中指定日期的记录
const scrollToDateInTable = (targetDate: string) => {
  if (!tableRef.value) return;

  // 查找匹配日期的记录索引
  const targetIndex = sortedExpenseRecords.value.findIndex(record => {
    const recordDate = formatDate(record.date || record.created_at);
    return recordDate === targetDate;
  });

  if (targetIndex !== -1) {
    // 使用Element Plus表格的scrollTo方法
    setTimeout(() => {
      const tableElement = tableRef.value.$el.querySelector('.el-table__body-wrapper');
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

// 根据日期筛选数据（用于趋势图）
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
    const displayDate = formatFilterDate(targetDate, selectedDateType.value);
    const filterType = selectedDateType.value === 'month' ? '月份' : '日期';
    showMessage(`已筛选 ${displayDate} 的记录`, 'success');
  }

  // 滚动到表格顶部
  scrollToTableTop();
};

// 根据时间段筛选数据（用于柱状图）
const filterByTimePeriod = (timePeriod: string) => {
  // 将图表标签转换为实际日期
  const targetDate = convertLabelToDate(timePeriod);

  if (selectedDate.value === targetDate) {
    // 如果已经选中了这个时间段，则取消筛选
    selectedDate.value = '';
    selectedDateType.value = 'day';
    showMessage('已取消时间段筛选', 'info');
  } else {
    // 否则筛选该时间段
    selectedDate.value = targetDate;
    const displayDate = formatFilterDate(targetDate, selectedDateType.value);
    const filterType = selectedDateType.value === 'month' ? '月份' : '日期';
    showMessage(`已筛选 ${displayDate} 的记录`, 'success');
  }

  // 滚动到表格顶部
  scrollToTableTop();
};

// 将图表标签转换为实际日期格式
const convertLabelToDate = (label: string) => {
  const now = new Date();
  const currentYear = now.getFullYear();
  const currentMonth = now.getMonth();

  if (timeDimension.value === 'month') {
    // 月视图：标签格式为 "1日", "2日" 等，按天筛选
    selectedDateType.value = 'day';
    const day = parseInt(label.replace('日', ''));
    const date = new Date(currentYear, currentMonth, day);
    return formatDate(date);
  } else if (timeDimension.value === 'quarter' || timeDimension.value === 'year') {
    // 季度/年视图：标签格式为 "1月", "2月" 等，按月筛选
    selectedDateType.value = 'month';
    const month = parseInt(label.replace('月', ''));
    return `${currentYear}-${month.toString().padStart(2, '0')}`;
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

// 金额调整方法
const increaseAmount = () => {
  if (expenseForm.value.amount === null) {
    expenseForm.value.amount = 0.1;
  } else {
    expenseForm.value.amount = Math.round((expenseForm.value.amount + 0.1) * 100) / 100;
  }
};

const decreaseAmount = () => {
  if (expenseForm.value.amount === null || expenseForm.value.amount <= 0.1) {
    expenseForm.value.amount = 0;
  } else {
    expenseForm.value.amount = Math.round((expenseForm.value.amount - 0.1) * 100) / 100;
  }
};

// 标签样式方法
const getTagTextColor = (color: string, isActive: boolean) => {
  return isActive ? '#FFFFFF' : '#303133';
};

const getTagBackground = (color: string, isActive: boolean) => {
  if (isActive) {
    return `linear-gradient(135deg, ${color} 0%, ${adjustBrightness(color, 20)} 100%)`;
  } else {
    return `linear-gradient(135deg, ${adjustBrightness(color, 80)} 0%, ${adjustBrightness(color, 90)} 100%)`;
  }
};

const getTagBorderColor = (color: string, isActive: boolean) => {
  if (isActive) {
    return 'rgba(255, 255, 255, 0.3)';
  } else {
    return adjustBrightness(color, 60);
  }
};

// 颜色调整工具函数
const adjustColor = (color: string, amount: number) => {
  const usePound = color[0] === '#';
  const col = usePound ? color.slice(1) : color;
  const num = parseInt(col, 16);
  let r = (num >> 16) + amount;
  let g = (num >> 8 & 0x00FF) + amount;
  let b = (num & 0x0000FF) + amount;
  r = r > 255 ? 255 : r < 0 ? 0 : r;
  g = g > 255 ? 255 : g < 0 ? 0 : g;
  b = b > 255 ? 255 : b < 0 ? 0 : b;
  return (usePound ? '#' : '') + (r << 16 | g << 8 | b).toString(16).padStart(6, '0');
};

// 亮度调整函数（与事件记录页面保持一致）
const adjustBrightness = (color: string, percent: number) => {
  const usePound = color[0] === '#';
  const col = usePound ? color.slice(1) : color;
  const num = parseInt(col, 16);

  let r = (num >> 16);
  let g = (num >> 8 & 0x00FF);
  let b = (num & 0x0000FF);

  r = Math.round(r + (255 - r) * (percent / 100));
  g = Math.round(g + (255 - g) * (percent / 100));
  b = Math.round(b + (255 - b) * (percent / 100));

  r = r > 255 ? 255 : r < 0 ? 0 : r;
  g = g > 255 ? 255 : g < 0 ? 0 : g;
  b = b > 255 ? 255 : b < 0 ? 0 : b;

  return (usePound ? '#' : '') + (r << 16 | g << 8 | b).toString(16).padStart(6, '0');
};

// "全部"标签的特殊样式方法（与事件记录页面保持一致）
const getAllTagBackground = (isActive: boolean) => {
  if (isActive) {
    // 激活状态：蓝绿渐变（与原设计一致）
    return 'linear-gradient(135deg, #409EFF 0%, #67C23A 100%)';
  } else {
    // 非激活状态：浅灰色渐变
    return 'linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%)';
  }
};

const getAllTagColor = (isActive: boolean) => {
  if (isActive) {
    return 'white';
  } else {
    return '#495057';
  }
};

const getAllTagBorderColor = (isActive: boolean) => {
  if (isActive) {
    return 'rgba(255, 255, 255, 0.3)';
  } else {
    return '#dee2e6';
  }
};

// 格式化上传速度
const formatUploadSpeed = (speed: number) => {
  if (speed < 1024) {
    return `${speed.toFixed(1)} B/s`;
  } else if (speed < 1024 * 1024) {
    return `${(speed / 1024).toFixed(1)} KB/s`;
  } else {
    return `${(speed / (1024 * 1024)).toFixed(1)} MB/s`;
  }
};

// 格式化剩余时间
const formatTimeRemaining = (seconds: number) => {
  if (seconds < 60) {
    return `${Math.round(seconds)}秒`;
  } else if (seconds < 3600) {
    return `${Math.round(seconds / 60)}分钟`;
  } else {
    return `${Math.round(seconds / 3600)}小时`;
  }
};

// 分类相关方法
const handleCategoryFilter = (categoryName: string) => {
  try {
    // 如果点击的是已选中的分类，则取消选中（设置为空字符串表示显示全部）
    if (selectedCategory.value === categoryName) {
      selectedCategory.value = '';
      quickForm.value.category = ''; // 同时清空快速表单的分类
    } else {
      // 否则选中该分类
      selectedCategory.value = categoryName;
      quickForm.value.category = categoryName; // 同时设置快速表单的分类
      // 清除日期筛选，避免冲突
      selectedDate.value = '';
    }
  } catch (error) {
    console.error('分类筛选处理出错:', error);
  }
};

// 清除所有筛选
const clearAllFilters = () => {
  selectedCategory.value = '';
  selectedDate.value = '';
  selectedDateType.value = 'day';
  quickForm.value.category = '';
  showMessage('已清除所有筛选', 'info');
};

// 格式化筛选日期显示
const formatFilterDate = (date: string, type: 'day' | 'month') => {
  if (type === 'month') {
    // 月份格式：2024-01 -> 2024年1月
    const [year, month] = date.split('-');
    return `${year}年${parseInt(month)}月`;
  } else {
    // 日期格式：直接返回
    return date;
  }
};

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

const getYearOptions = () => {
  const currentYear = new Date().getFullYear();
  const years = [];
  for (let year = currentYear - 5; year <= currentYear + 1; year++) {
    years.push(year);
  }
  return years;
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

// 隐私保护相关方法
const toggleAmountVisibility = () => {
  showAmounts.value = !showAmounts.value;
  showMessage(showAmounts.value ? '已显示金额' : '已隐藏金额', 'info');
};

// 格式化金额显示（支持隐私保护）
const formatAmountWithPrivacy = (amount: number | string) => {
  if (!showAmounts.value) {
    return '***';
  }
  return formatCurrency(amount);
};

// 判断是否可以导航到下一个时间段（不能超过当前时间）
const canNavigateToNext = computed(() => {
  const now = new Date();
  const nextDate = new Date(currentDate.value);

  switch (timeDimension.value) {
    case 'month':
      nextDate.setMonth(nextDate.getMonth() + 1);
      return nextDate.getFullYear() < now.getFullYear() ||
             (nextDate.getFullYear() === now.getFullYear() && nextDate.getMonth() <= now.getMonth());
    case 'quarter':
      nextDate.setMonth(nextDate.getMonth() + 3);
      const nextQuarter = Math.floor(nextDate.getMonth() / 3);
      const currentQuarter = Math.floor(now.getMonth() / 3);
      return nextDate.getFullYear() < now.getFullYear() ||
             (nextDate.getFullYear() === now.getFullYear() && nextQuarter <= currentQuarter);
    case 'year':
      nextDate.setFullYear(nextDate.getFullYear() + 1);
      return nextDate.getFullYear() <= now.getFullYear();
    default:
      return true;
  }
});

// 图片上传相关函数
const uploadRef = ref();
const quickUploadRef = ref();

// 图片预览相关状态（已移除，使用vue3-photo-preview）

// 快速记账图片上传相关状态
const showTooltip = ref(false);
const quickImageUploading = ref(false);
const quickUploadProgress = ref(0);



// 详细记录图片上传处理
const handleBeforeUpload = (file: File) => {
  const isImage = file.type.startsWith('image/');
  const isLt10M = file.size / 1024 / 1024 < 10;

  if (!isImage) {
    showMessage('只能上传图片文件！', 'error');
    return false;
  }
  if (!isLt10M) {
    showMessage('图片大小不能超过 10MB！', 'error');
    return false;
  }
  return false; // 阻止自动上传
};

// 生成文件唯一标识
const generateFileId = (file: File): string => {
  return `${file.name}_${file.size}_${file.lastModified}`;
};

const handleImageChange = (file: any, fileList: any[]) => {
  // 处理多文件上传
  if (!file || !file.raw) {
    return;
  }

  // 确保 fileList 是有效数组
  if (!Array.isArray(fileList)) {
    console.warn('fileList is not an array:', fileList);
    return;
  }

  // 检查是否已达到最大上传数量
  if (expenseForm.value.images.length >= 3) {
    showMessage('最多只能上传3张图片', 'warning');
    return;
  }

  // 创建已存在文件的ID集合，用于快速查重
  const existingFileIds = new Set(
    expenseForm.value.images
      .filter(img => img.file)
      .map(img => generateFileId(img.file))
  );

  // 使用更可靠的去重逻辑
  const newFiles = fileList
    .filter(f => f && f.raw) // 确保文件对象存在
    .filter(f => {
      try {
        // 检查文件是否已存在（统一使用 raw 文件对象）
        const fileId = generateFileId(f.raw);
        return !existingFileIds.has(fileId);
      } catch (error) {
        console.error('Error processing file:', f, error);
        return false;
      }
    })
    // 去除fileList内部的重复文件
    .filter((f, index, arr) => {
      const fileId = generateFileId(f.raw);
      return arr.findIndex(item => generateFileId(item.raw) === fileId) === index;
    });

  // 限制新文件数量，确保不超过总限制
  const remainingSlots = 3 - expenseForm.value.images.length;
  const filesToProcess = newFiles.slice(0, remainingSlots);

  if (newFiles.length > remainingSlots) {
    showMessage(`最多只能上传3张图片，已忽略超出的${newFiles.length - remainingSlots}张图片`, 'warning');
  }

  // 处理新文件
  filesToProcess.forEach(fileItem => {
    try {
      // 创建预览URL
      const reader = new FileReader();

      reader.onload = (e) => {
        if (!e.target?.result) {
          showMessage(`文件 ${fileItem.raw.name} 读取失败`, 'error');
          return;
        }

        // 再次检查是否超出限制（防止异步竞态条件）
        if (expenseForm.value.images.length >= 3) {
          return;
        }

        // 生成文件ID并再次检查重复（防止异步竞态条件）
        const fileId = generateFileId(fileItem.raw);
        const isDuplicate = expenseForm.value.images.some(img =>
          img.fileId === fileId || (img.file && generateFileId(img.file) === fileId)
        );

        if (isDuplicate) {
          return;
        }

        const imageData = {
          file: fileItem.raw,
          preview: e.target.result as string,
          uploading: false,
          progress: 0,
          fileId: fileId // 存储唯一ID
        };

        expenseForm.value.images.push(imageData);
      };

      reader.onerror = () => {
        showMessage(`文件 ${fileItem.raw.name} 读取失败`, 'error');
      };

      reader.readAsDataURL(fileItem.raw);
    } catch (error) {
      console.error('图片处理错误:', error);
      showMessage(`文件 ${fileItem.raw.name} 处理失败`, 'error');
    }
  });

  // 延迟清除上传组件的文件列表，避免重复触发
  setTimeout(() => {
    if (uploadRef.value) {
      uploadRef.value.clearFiles();
    }
  }, 200);
};

const removeDetailImage = (index: number) => {
  expenseForm.value.images.splice(index, 1);
};

// 触发上传
const triggerUpload = () => {
  if (expenseForm.value.images.length >= 3) {
    return;
  }

  const uploadElement = uploadRef.value?.$el?.querySelector('input[type="file"]');
  if (uploadElement) {
    uploadElement.click();
  }
};

// 保持向后兼容的单图片删除函数
const removeImage = () => {
  expenseForm.value.images = [];
  if (uploadRef.value) {
    uploadRef.value.clearFiles();
  }
};

// 快速记账图片上传处理
const handleQuickBeforeUpload = (file: File) => {
  const isImage = file.type.startsWith('image/');
  const isLt10M = file.size / 1024 / 1024 < 10;

  if (!isImage) {
    showMessage('只能上传图片文件！', 'error');
    return false;
  }
  if (!isLt10M) {
    showMessage('图片大小不能超过 10MB！', 'error');
    return false;
  }
  return false; // 阻止自动上传
};

const handleQuickImageChange = (file: any) => {
  if (file.raw && quickForm.value.images.length < 3) {
    // 创建预览URL
    const reader = new FileReader();
    reader.onload = (e) => {
      const imageData = {
        file: file.raw,
        preview: e.target?.result as string,
        uploading: false,
        progress: 0
      };
      quickForm.value.images.push(imageData);
    };
    reader.readAsDataURL(file.raw);
  }

  // 清除上传组件的文件列表，允许重复选择
  if (quickUploadRef.value) {
    quickUploadRef.value.clearFiles();
  }
};

const removeQuickImage = (index?: number) => {
  if (typeof index === 'number') {
    // 删除指定索引的图片
    quickForm.value.images.splice(index, 1);
  } else {
    // 清空所有图片
    quickForm.value.images = [];
  }

  if (quickUploadRef.value) {
    quickUploadRef.value.clearFiles();
  }
};

// 上传单张图片使用StorageManager
const uploadSingleImageToSupabase = async (file: File, userId: string) => {
  if (!file) return null;

  try {
    // 使用StorageManager上传文件
    // 优先选择存储策略：缤纷云S3 > 123云盘 > Supabase
    let preferredStrategy = 'supabase'; // 默认策略

    // 检查缤纷云S3是否可用
    const availableStrategies = storageManager.getAvailableStrategies();
    console.log('上传图片时可用的存储策略:', availableStrategies);
    console.log('当前默认策略:', storageManager.getDefaultStrategy());

    // 调试缤纷云S3配置
    const binfenS3Config = globalSettings?.storage?.binfenS3;
    console.log('缤纷云S3配置检查:', {
      hasConfig: !!binfenS3Config,
      hasAccessKeyId: !!binfenS3Config?.accessKeyId,
      hasSecretAccessKey: !!binfenS3Config?.secretAccessKey,
      hasEndpoint: !!binfenS3Config?.endpoint,
      hasBucket: !!binfenS3Config?.bucket,
      endpoint: binfenS3Config?.endpoint,
      bucket: binfenS3Config?.bucket
    });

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
      prefix: 'expense-images',
      strategy: preferredStrategy
    };

    const uploadResult = await storageManager.upload(file, uploadOptions);

    return {
      url: uploadResult.url,
      path: uploadResult.path,
      storage_type: uploadResult.storage_type || uploadResult.strategy,
      file_id: uploadResult.fileId
    };
  } catch (error) {
    console.error('图片上传失败:', error);
    throw error;
  }
};

// 上传多张图片到Supabase存储（详细记录对话框专用）
const uploadMultipleImagesToSupabaseWithProgress = async (images: Array<any>, userId: string) => {
  if (!images || images.length === 0) return [];

  const uploadResults = [];

  // 初始化上传状态
  uploadState.value = {
    isUploading: true,
    overallProgress: 0,
    currentFileIndex: 0,
    totalFiles: images.length,
    successCount: 0,
    errorCount: 0,
    uploadSpeed: 0,
    estimatedTimeRemaining: 0,
    startTime: Date.now(),
    uploadedBytes: 0,
    totalBytes: images.reduce((total, img) => total + (img.file?.size || 0), 0)
  };

  try {
    for (let i = 0; i < images.length; i++) {
      const image = images[i];

      // 更新当前文件索引
      uploadState.value.currentFileIndex = i + 1;

      // 标记图片为上传中
      if (image.file) {
        image.uploading = true;
        image.progress = 0;
      }

      try {
        const result = await uploadSingleImageToSupabase(image.file, userId);
        if (result) {
          uploadResults.push(result);
          uploadState.value.successCount++;
        }

        // 更新已上传字节数
        uploadState.value.uploadedBytes += image.file?.size || 0;

        // 计算整体进度
        uploadState.value.overallProgress = (uploadState.value.uploadedBytes / uploadState.value.totalBytes) * 100;

        // 计算上传速度和剩余时间
        const elapsedTime = (Date.now() - uploadState.value.startTime) / 1000;
        uploadState.value.uploadSpeed = uploadState.value.uploadedBytes / elapsedTime;

        const remainingBytes = uploadState.value.totalBytes - uploadState.value.uploadedBytes;
        uploadState.value.estimatedTimeRemaining = remainingBytes / uploadState.value.uploadSpeed;

        // 标记图片上传完成
        if (image.file) {
          image.uploading = false;
          image.progress = 100;
        }

      } catch (error) {
        console.error(`第${i + 1}张图片上传失败:`, error);
        uploadState.value.errorCount++;

        // 标记图片上传失败
        if (image.file) {
          image.uploading = false;
          image.progress = 0;
        }
      }
    }

    // 短暂显示100%后重置
    setTimeout(() => {
      uploadState.value.isUploading = false;
    }, 1000);

    return uploadResults;
  } catch (error) {
    console.error('批量图片上传失败:', error);
    uploadState.value.isUploading = false;
    throw error;
  }
};

// 上传多张图片到Supabase存储（快速记账专用）
const uploadMultipleImagesToSupabase = async (images: Array<any>, userId: string) => {
  if (!images || images.length === 0) return [];

  const uploadResults = [];

  // 启动进度条
  quickImageUploading.value = true;
  quickUploadProgress.value = 0;

  try {
    for (let i = 0; i < images.length; i++) {
      const image = images[i];

      // 更新进度
      const baseProgress = (i / images.length) * 100;
      quickUploadProgress.value = baseProgress;

      try {
        const result = await uploadSingleImageToSupabase(image.file, userId);
        if (result) {
          uploadResults.push(result);
        }

        // 更新完成进度
        quickUploadProgress.value = ((i + 1) / images.length) * 100;
      } catch (error) {
        console.error(`第${i + 1}张图片上传失败:`, error);
        // 继续上传其他图片
      }
    }

    // 短暂显示100%后重置
    setTimeout(() => {
      quickImageUploading.value = false;
      quickUploadProgress.value = 0;
    }, 500);

    return uploadResults;
  } catch (error) {
    console.error('批量图片上传失败:', error);
    quickImageUploading.value = false;
    quickUploadProgress.value = 0;
    throw error;
  }
};

// 保持向后兼容的单图片上传函数
const uploadImageToSupabase = async (file: File, userId: string, isQuickUpload = false) => {
  return await uploadSingleImageToSupabase(file, userId);
};

// 图片预览函数（已移除，使用vue3-photo-preview）

// 悬浮预览控制函数
const showImageTooltip = () => {
  if (quickForm.value.images.length > 0) {
    showTooltip.value = true;
  }
};

const hideImageTooltip = () => {
  showTooltip.value = false;
};

// 获取图片按钮文字
const getImageButtonText = () => {
  const count = quickForm.value.images.length;
  if (count === 0) {
    return '添加图片';
  } else if (count >= 3) {
    return '已满3张';
  } else {
    return `已上传${count}张`;
  }
};



// 获取额外图片数量
const getAdditionalImagesCount = (record: any) => {
  if (!record.additional_images) return 0;
  try {
    const additionalImages = JSON.parse(record.additional_images);
    return Array.isArray(additionalImages) ? additionalImages.length : 0;
  } catch (error) {
    return 0;
  }
};

// 图片URL缓存
const imageUrlCache = ref(new Map());

// 获取记录的所有图片URL（同步版本，用于模板）
const getAllImages = (record: any) => {
  const cacheKey = record.id;

  // 如果缓存中有，直接返回
  if (imageUrlCache.value.has(cacheKey)) {
    return imageUrlCache.value.get(cacheKey);
  }

  try {
    // 使用ExpenseImageAdapter获取统一的图片数据
    const images = ExpenseImageAdapter.getImages(record);

    // 对于S3图片，需要特殊处理URL
    const urls = images.map(img => {
      if (img.needsUrlGeneration && img.storage === 'binfen_s3') {
        // 检查S3配置是否完整
        const config = globalSettings?.storage?.binfenS3;
        if (!config?.endpoint || !config?.bucket) {
          // S3配置不完整，直接返回配置缺失的占位符
          return ExpenseImageAdapter.generateS3Url(img.path); // 这会返回配置缺失的占位符
        }

        // 配置完整，先返回加载中占位符，真实URL会在processS3Images中异步更新
        return `data:image/svg+xml;base64,PHN2ZyB3aWR0aD0iMTAwIiBoZWlnaHQ9IjEwMCIgeG1sbnM9Imh0dHA6Ly93d3cudzMub3JnLzIwMDAvc3ZnIj48cmVjdCB3aWR0aD0iMTAwIiBoZWlnaHQ9IjEwMCIgZmlsbD0iI2Y1ZjVmNSIvPjx0ZXh0IHg9IjUwIiB5PSI1MCIgZm9udC1mYW1pbHk9IkFyaWFsIiBmb250LXNpemU9IjEyIiBmaWxsPSIjOTk5IiB0ZXh0LWFuY2hvcj0ibWlkZGxlIiBkeT0iLjNlbSI+5Yqg6L295LitLi4uPC90ZXh0Pjwvc3ZnPg==`;
      }
      return img.url;
    });

    // 缓存结果
    imageUrlCache.value.set(cacheKey, urls);

    // 异步处理S3图片URL
    processS3Images(record, images);

    return urls;
  } catch (error) {
    console.error('获取图片失败:', error);
    // 降级到原有逻辑
    const images = [];

    // 添加主图片
    if (record.image_url) {
      images.push(record.image_url);
    }

    // 添加额外图片
    if (record.additional_images) {
      try {
        const additionalImages = JSON.parse(record.additional_images);
        if (Array.isArray(additionalImages)) {
          images.push(...additionalImages);
        }
      } catch (error) {
        console.error('解析额外图片失败:', error);
      }
    }

    // 缓存结果
    imageUrlCache.value.set(cacheKey, images);
    return images;
  }
};

// 验证图片URL是否可访问
const validateImageUrl = async (url: string): Promise<boolean> => {
  try {
    const response = await fetch(url, {
      method: 'HEAD',
      mode: 'cors',
      cache: 'no-cache'
    });
    return response.ok;
  } catch (error) {
    console.warn('图片URL验证失败:', url, error);
    return false;
  }
};

// 异步处理S3图片URL
const processS3Images = async (record: any, images: any[]) => {
  const cacheKey = record.id;
  let hasS3Images = false;

  // 检查S3配置是否完整
  const config = globalSettings?.storage?.binfenS3;
  if (!config?.endpoint || !config?.bucket) {
    return; // 直接返回，不处理S3图片
  }

  try {
    const processedImages = await Promise.all(images.map(async (img, index) => {
      if (img.needsUrlGeneration && img.storage === 'binfen_s3') {
        hasS3Images = true;
        try {
          let finalUrl = null;

          // 尝试使用StorageManager获取预签名URL
          try {
            const realUrl = await storageManager.getUrl(img.path, 'binfen');

            // 验证URL是否可访问
            const isValid = await validateImageUrl(realUrl);
            if (isValid) {
              finalUrl = realUrl;
            }
          } catch (storageError) {
            // StorageManager获取失败，尝试手动构建
          }

          // 如果预签名URL失败，尝试手动构建的公共URL
          if (!finalUrl) {
            const manualUrl = ExpenseImageAdapter.generateS3Url(img.path);

            // 验证手动构建的URL
            const isManualValid = await validateImageUrl(manualUrl);
            if (isManualValid) {
              finalUrl = manualUrl;
            }
          }

          // 如果获取到了有效的URL，立即更新缓存中对应位置的URL
          if (finalUrl && finalUrl !== img.url) {
            const currentUrls = imageUrlCache.value.get(cacheKey) || [];
            if (currentUrls[index]) {
              currentUrls[index] = finalUrl;
              imageUrlCache.value.set(cacheKey, [...currentUrls]); // 触发响应式更新
            }
          }

          return finalUrl || img.url; // 如果都失败，返回原始URL
        } catch (error) {
          console.error('获取S3图片URL失败:', error);
          // 最终降级使用手动构建的URL
          return ExpenseImageAdapter.generateS3Url(img.path);
        }
      }
      return img.url;
    }));

    // 最终更新整个缓存
    if (hasS3Images) {
      imageUrlCache.value.set(cacheKey, processedImages);
    }
  } catch (error) {
    console.error('处理S3图片失败:', error);
  }
};

// 图片重试计数器
const imageRetryCount = new Map();



// 图片加载错误处理
const handleImageError = async (event: Event) => {
  const img = event.target as HTMLImageElement;
  const originalSrc = img.src;

  // 如果是配置缺失或错误的占位符图片，不进行重试
  if (originalSrc.includes('data:image/svg+xml') &&
      (originalSrc.includes('不完整图片') || originalSrc.includes('图片加载失败'))) {
    return;
  }



  // 检查S3配置是否完整，如果不完整则不重试
  const config = globalSettings?.storage?.binfenS3;
  if (!config?.endpoint || !config?.bucket) {
    showConfigMissingPlaceholder(img);
    return;
  }

  // 获取重试次数
  const retryKey = originalSrc;
  const currentRetries = imageRetryCount.get(retryKey) || 0;

  // 最大重试3次
  if (currentRetries < 3) {
    imageRetryCount.set(retryKey, currentRetries + 1);

    // 尝试降级策略
    let fallbackUrl = null;

    if (originalSrc.includes('expense-images/')) {

      // 提取路径
      const pathMatch = originalSrc.match(/expense-images\/[^?]+/);
      if (pathMatch) {
        const s3Path = pathMatch[0];

        // 获取所有可能的URL
        const possibleUrls = ExpenseImageAdapter.getPossibleUrls(s3Path);

        // 尝试下一个可能的URL
        if (possibleUrls.length > currentRetries + 1) {
          fallbackUrl = possibleUrls[currentRetries + 1];
        } else {
          // 如果没有更多URL，尝试手动构建
          fallbackUrl = ExpenseImageAdapter.generateS3Url(s3Path);
        }
      }
    } else {
      // 对于其他类型的URL，尝试重新获取

      // 从URL中提取路径信息
      const urlParts = originalSrc.split('/');
      const fileName = urlParts[urlParts.length - 1]?.split('?')[0];

      if (fileName) {
        // 尝试不同的路径格式
        const possiblePaths = [
          `expense-images/${fileName}`,
          fileName
        ];

        for (const path of possiblePaths) {
          const testUrl = ExpenseImageAdapter.generateS3Url(path);
          if (testUrl !== originalSrc) {
            fallbackUrl = testUrl;
            break;
          }
        }
      }
    }

    if (fallbackUrl && fallbackUrl !== originalSrc) {
      img.src = fallbackUrl;
      return;
    }
  }

  // 清除重试计数
  imageRetryCount.delete(retryKey);

  // 最终降级：隐藏图片并显示占位符
  img.style.display = 'none';

  // 在图片容器中添加错误提示
  const container = img.parentElement;
  if (container && !container.querySelector('.image-error-placeholder')) {
    const placeholder = document.createElement('div');
    placeholder.className = 'image-error-placeholder';
    placeholder.style.cssText = `
      display: flex;
      align-items: center;
      justify-content: center;
      width: 100%;
      height: 60px;
      background-color: #f5f5f5;
      border: 1px dashed #ddd;
      border-radius: 4px;
      color: #999;
      font-size: 12px;
    `;
    placeholder.textContent = '图片加载失败';
    container.appendChild(placeholder);
  }
};

// 图片加载成功处理
const handleImageLoad = (event: Event) => {
  const img = event.target as HTMLImageElement;

  // 清除重试计数
  imageRetryCount.delete(img.src);

  // 确保图片显示
  img.style.display = 'block';

  // 移除可能存在的错误占位符
  const container = img.parentElement;
  if (container) {
    const placeholder = container.querySelector('.image-error-placeholder');
    if (placeholder) {
      placeholder.remove();
    }
  }
};

// 显示配置缺失占位符
const showConfigMissingPlaceholder = (img: HTMLImageElement) => {
  img.style.display = 'none';

  const container = img.parentElement;
  if (container && !container.querySelector('.config-missing-placeholder')) {
    const placeholder = document.createElement('div');
    placeholder.className = 'config-missing-placeholder';
    placeholder.style.cssText = `
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      width: 100%;
      height: 80px;
      background-color: #fff2e8;
      border: 1px solid #ffbf00;
      border-radius: 4px;
      color: #ff9900;
      font-size: 12px;
      text-align: center;
      padding: 8px;
    `;

    const icon = document.createElement('div');
    icon.style.cssText = 'font-size: 16px; margin-bottom: 4px;';
    icon.textContent = '⚙️';

    const text = document.createElement('div');
    text.textContent = 'S3存储未配置';

    const subtext = document.createElement('div');
    subtext.style.cssText = 'font-size: 10px; color: #cc7a00; margin-top: 2px;';
    subtext.textContent = '请在设置中配置S3存储';

    placeholder.appendChild(icon);
    placeholder.appendChild(text);
    placeholder.appendChild(subtext);
    container.appendChild(placeholder);
  }
};



// 处理编辑对话框中的S3图片URL
const processEditDialogS3Images = async (images: any[]) => {
  try {
    for (let i = 0; i < images.length; i++) {
      const img = images[i];
      if (img.needsUrlGeneration && img.storage === 'binfen_s3') {
        try {
          console.log('处理编辑对话框S3图片:', img.path);

          // 调试StorageManager状态
          console.log('编辑对话框StorageManager调试信息:', {
            availableStrategies: storageManager.getAvailableStrategies(),
            defaultStrategy: storageManager.getDefaultStrategy(),
            requestedStrategy: 'binfen',
            imagePath: img.path
          });

          // 尝试获取预签名URL
          try {
            const realUrl = await storageManager.getUrl(img.path, 'binfen');
            console.log('编辑对话框获取S3预签名URL成功:', realUrl);

            // 更新expenseForm中对应的图片URL
            const formImage = expenseForm.value.images.find(formImg =>
              formImg.path === img.path || formImg.url === img.url
            );
            if (formImage) {
              formImage.preview = realUrl;
              formImage.url = realUrl;
              console.log('编辑对话框更新图片URL成功:', realUrl);
            }
          } catch (storageError) {
            console.warn('编辑对话框StorageManager获取URL失败，使用手动构建:', storageError);
            // 降级使用手动构建的URL
            const manualUrl = ExpenseImageAdapter.generateS3Url(img.path);
            console.log('编辑对话框使用手动构建的S3图片URL:', manualUrl);

            // 更新expenseForm中对应的图片URL
            const formImage = expenseForm.value.images.find(formImg =>
              formImg.path === img.path || formImg.url === img.url
            );
            if (formImage) {
              formImage.preview = manualUrl;
              formImage.url = manualUrl;
              console.log('编辑对话框更新手动构建URL成功:', manualUrl);
            }
          }
        } catch (error) {
          console.error('编辑对话框处理S3图片失败:', error);
        }
      }
    }
  } catch (error) {
    console.error('编辑对话框处理S3图片异常:', error);
  }
};



const handleQuickAddByCategory = (categoryName: string) => {
  quickForm.value.category = categoryName;
  // 可以在这里打开快速添加对话框或直接进入快速输入模式
};

// 打开添加对话框
const openAddDialog = () => {
  isEditing.value = false;
  editingRecord.value = null;

  // 直接使用 Date 对象
  const now = new Date();

  expenseForm.value = {
    amount: null,
    date: now, // 直接使用 Date 对象
    category: '',
    description: '',
    images: []
  };

  showDialog.value = true;
};

const handleEditCategory = (category: any) => {
  editingCategory.value = category;
  isEditCategoryMode.value = true;
  categoryForm.value = {
    label: category.name,
    color: category.color
  };
  showEditCategoryDialog.value = true;
};

const handleDeleteCategory = async (category: any) => {
  try {
    await ElMessageBox.confirm(
      `确定要删除分类"${category.name}"吗？`,
      '确认删除',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );

    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      ElMessage({ message: '用户未登录', type: 'error' });
      return;
    }

    // 软删除：设置 is_active 为 false
    const { error } = await supabase
      .from('expense_categories')
      .update({ is_active: false })
      .eq('id', category.id)
      .eq('user_id', user.id);

    if (error) throw error;

    // 从本地数据中移除
    const index = expenseCategories.value.findIndex(c => c.id === category.id);
    if (index > -1) {
      expenseCategories.value.splice(index, 1);
    }

    // 如果当前选中的分类被删除，重置筛选
    if (selectedCategory.value === category.name) {
      selectedCategory.value = '';
    }

    showMessage('分类删除成功', 'success');
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除分类失败:', error);
      showMessage('删除分类失败: ' + error.message, 'error');
    }
  }
};

// 拖拽事件处理
const onDragStart = () => {
  isDragging.value = true;
};

const onDragEnd = async () => {
  isDragging.value = false;

  try {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) return;

    // 更新排序索引
    const updates = expenseCategories.value.map((category, index) => ({
      id: category.id,
      order_index: index + 1
    }));

    // 批量更新排序
    for (const update of updates) {
      const { error } = await supabase
        .from('expense_categories')
        .update({ order_index: update.order_index })
        .eq('id', update.id)
        .eq('user_id', user.id);

      if (error) throw error;
    }

    // 更新本地数据
    expenseCategories.value.forEach((category, index) => {
      category.order_index = index + 1;
    });

    ElMessage.success('分类排序已更新');
  } catch (error) {
    console.error('保存分类排序失败:', error);
    ElMessage.error('保存分类排序失败');
    // 重新加载数据以恢复原始顺序
    await fetchExpenseCategories();
  }
};

// 分类管理方法
const handleCategorySave = async (formData: any) => {
  try {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      ElMessage.error('用户未登录');
      return;
    }

    if (isEditCategoryMode.value && editingCategory.value) {
      // 编辑现有分类
      const { error } = await supabase
        .from('expense_categories')
        .update({
          name: formData.label,
          color: formData.color
        })
        .eq('id', editingCategory.value.id)
        .eq('user_id', user.id);

      if (error) throw error;

      // 更新本地数据
      const index = expenseCategories.value.findIndex(c => c.id === editingCategory.value.id);
      if (index > -1) {
        expenseCategories.value[index] = {
          ...expenseCategories.value[index],
          name: formData.label,
          color: formData.color
        };
      }

      ElMessage.success('分类编辑成功');
    } else {
      // 添加新分类
      const newCategoryData = {
        user_id: user.id,
        name: formData.label,
        color: formData.color,
        order_index: expenseCategories.value.length + 1,
        is_active: true
      };

      const { data, error } = await supabase
        .from('expense_categories')
        .insert([newCategoryData])
        .select()
        .single();

      if (error) throw error;

      expenseCategories.value.push(data);
      ElMessage.success('分类添加成功');
    }

    // 关闭对话框
    showAddCategoryDialog.value = false;
    showEditCategoryDialog.value = false;
    resetCategoryDialog();
  } catch (error) {
    console.error('保存分类失败:', error);
    ElMessage.error('保存分类失败: ' + error.message);
  }
};

const handleCategoryCancel = () => {
  showAddCategoryDialog.value = false;
  showEditCategoryDialog.value = false;
  resetCategoryDialog();
};

const resetCategoryDialog = () => {
  isEditCategoryMode.value = false;
  editingCategory.value = null;
  categoryForm.value = {
    label: '',
    color: '#409EFF'
  };
};

// 快速记账相关计算属性和方法
const canQuickSubmit = computed(() => {
  return quickForm.value.amount && quickForm.value.category;
});

const submitQuickExpense = async () => {
  if (!canQuickSubmit.value || !currentPetId.value) {
    ElMessage.error('请选择金额和类别');
    return;
  }

  try {
    quickSubmitting.value = true;

    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      ElMessage.error('用户未登录');
      return;
    }

    // 上传图片（如果有）
    let imageUrls = [];
    let imagePaths = [];
    let storageType = 'supabase'; // 默认存储类型

    if (quickForm.value.images.length > 0) {
      try {
        const uploadResults = await uploadMultipleImagesToSupabase(quickForm.value.images, user.id);
        imageUrls = uploadResults.map(result => result.url);
        imagePaths = uploadResults.map(result => result.path);

        // 获取存储类型（假设所有图片使用相同的存储类型）
        if (uploadResults.length > 0 && uploadResults[0].storage_type) {
          storageType = uploadResults[0].storage_type;
        }
      } catch (error) {
        showMessage('部分图片上传失败，但记录将继续保存', 'warning');
        console.error('图片上传失败:', error);
      }
    }

    const recordData = {
      user_id: user.id,
      pet_id: currentPetId.value,
      category: quickForm.value.category,
      amount: quickForm.value.amount,
      date: new Date().toISOString(),
      description: quickForm.value.description || `快速记录 - ${quickForm.value.category}`,
      image_url: imageUrls.length > 0 ? imageUrls[0] : null, // 主图片
      image_path: imagePaths.length > 0 ? imagePaths[0] : null, // 主图片路径
      additional_images: imageUrls.length > 1 ? JSON.stringify(imageUrls.slice(1)) : null, // 额外图片
      additional_image_paths: imagePaths.length > 1 ? JSON.stringify(imagePaths.slice(1)) : null, // 额外图片路径
      // 新增存储相关字段
      storage_type: storageType,
      migration_status: 'completed' // 新上传的图片不需要迁移
    };

    // 如果使用缤纷云S3存储，设置S3路径字段
    if (storageType === 'binfen_s3') {
      recordData.s3_image_path = imagePaths.length > 0 ? imagePaths[0] : null;
      recordData.s3_additional_images = imagePaths.length > 1 ? JSON.stringify(imagePaths.slice(1)) : null;
    }

    const { data, error } = await supabase
      .from('expense_records')
      .insert([recordData])
      .select(); // 获取插入后的完整记录

    if (error) throw error;

    // 局部更新数据而不是重新获取所有数据
    if (data && data.length > 0) {
      // 快速记录使用当前时间，可以安全地插入到开头
      expenseRecords.value.unshift(data[0]);
    }

    showMessage('快速记录成功', 'success');

    // 重置快速表单
    quickForm.value = {
      amount: null,
      category: '',
      description: '',
      images: []
    };

    // 清除上传组件
    if (quickUploadRef.value) {
      quickUploadRef.value.clearFiles();
    }
  } catch (error) {
    console.error('快速记录失败:', error);
    showMessage('快速记录失败: ' + (error.message || error), 'error');
  } finally {
    quickSubmitting.value = false;
  }
};



const handleSort = (field: 'date' | 'amount', order: 'asc' | 'desc') => {
  sortConfig.value.field = field;
  sortConfig.value.order = order;
};

const tableRowClassName = ({ row, rowIndex }: { row: any; rowIndex: number }) => {
  return rowIndex % 2 === 1 ? 'alternate-row' : '';
};

// 数据操作函数
const fetchExpenseRecords = async () => {
  if (!currentPetId.value) return;

  try {
    loading.value = true;
    // 清空图片URL缓存
    imageUrlCache.value.clear();
    const { data, error } = await supabase
      .from('expense_records')
      .select('*')
      .eq('pet_id', currentPetId.value)
      .order('date', { ascending: false });

    if (error) throw error;
    expenseRecords.value = data || [];
  } catch (error) {
    console.error('获取花费记录失败:', error);
    ElMessage.error('获取花费记录失败');
  } finally {
    loading.value = false;
  }
};

// 局部数据更新辅助函数
const insertNewRecord = (newRecord: any) => {
  // 根据日期找到正确的插入位置（保持降序排列）
  const newDate = new Date(newRecord.date || newRecord.created_at);
  let insertIndex = 0;

  for (let i = 0; i < expenseRecords.value.length; i++) {
    const existingDate = new Date(expenseRecords.value[i].date || expenseRecords.value[i].created_at);
    if (newDate >= existingDate) {
      insertIndex = i;
      break;
    }
    insertIndex = i + 1;
  }

  expenseRecords.value.splice(insertIndex, 0, newRecord);
};

const updateExistingRecord = (updatedRecord: any) => {
  const index = expenseRecords.value.findIndex(r => r.id === updatedRecord.id);
  if (index !== -1) {
    // 更新记录可能改变了日期，需要重新排序
    expenseRecords.value.splice(index, 1);
    insertNewRecord(updatedRecord);
  }
};

const removeRecord = (recordId: any) => {
  const index = expenseRecords.value.findIndex(r => r.id === recordId);
  if (index !== -1) {
    expenseRecords.value.splice(index, 1);
  }
};

const removeRecords = (recordIds: any[]) => {
  expenseRecords.value = expenseRecords.value.filter(record => !recordIds.includes(record.id));
};

// 加载分类数据
const fetchExpenseCategories = async () => {
  try {
    const { data: { user } } = await supabase.auth.getUser();

    if (!user) {
      console.warn('用户未认证，无法获取分类数据');
      ElMessage.warning('请先登录');
      return;
    }

    const { data, error } = await supabase
      .from('expense_categories')
      .select('*')
      .eq('user_id', user.id)
      .eq('is_active', true)
      .order('order_index', { ascending: true });

    if (error) {
      console.error('数据库查询错误:', error);
      throw error;
    }

    if (data && data.length > 0) {
      expenseCategories.value = data;
    } else {
      // 如果没有分类，创建默认分类
      await createDefaultCategories();
    }
  } catch (error) {
    console.error('获取分类失败:', error);
    ElMessage.error('获取分类失败: ' + error.message);
  }
};

// 创建默认分类
const createDefaultCategories = async () => {
  try {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      console.warn('用户未认证，无法创建默认分类');
      return;
    }

    const defaultCategories = [
      { name: '食物', color: '#FF6B6B', order_index: 1 },
      { name: '医疗', color: '#4ECDC4', order_index: 2 },
      { name: '玩具', color: '#45B7D1', order_index: 3 },
      { name: '用品', color: '#96CEB4', order_index: 4 },
      { name: '美容', color: '#FFEAA7', order_index: 5 },
      { name: '其他', color: '#F7DC6F', order_index: 6 }
    ];

    const categoriesToInsert = defaultCategories.map(cat => ({
      ...cat,
      user_id: user.id,
      is_active: true
    }));

    const { data, error } = await supabase
      .from('expense_categories')
      .insert(categoriesToInsert)
      .select();

    if (error) {
      console.error('插入默认分类时出错:', error);
      throw error;
    }

    expenseCategories.value = data || [];
    ElMessage.success('已创建默认分类');
  } catch (error) {
    console.error('创建默认分类失败:', error);
    ElMessage.error('创建默认分类失败: ' + error.message);
  }
};



const submitForm = async () => {
  if (!formRef.value || !currentPetId.value) {
    showMessage('请先选择一个宠物', 'error');
    return;
  }

  try {
    await formRef.value.validate();
    submitting.value = true;

    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      showMessage('用户未登录', 'error');
      return;
    }

    // 处理图片上传
    let imageUrls = [];
    let imagePaths = [];

    // 分离需要上传的新图片和已存在的图片
    const newImages = expenseForm.value.images.filter(img => img.file);
    const existingImages = expenseForm.value.images.filter(img => !img.file && img.url);

    // 上传新图片
    let storageType = 'supabase'; // 默认存储类型
    if (newImages.length > 0) {
      try {
        const uploadResults = await uploadMultipleImagesToSupabaseWithProgress(newImages, user.id);
        imageUrls.push(...uploadResults.map(result => result.url));
        imagePaths.push(...uploadResults.map(result => result.path));

        // 获取存储类型（假设所有图片使用相同的存储类型）
        if (uploadResults.length > 0 && uploadResults[0].storage_type) {
          storageType = uploadResults[0].storage_type;
        }
      } catch (error) {
        showMessage('部分图片上传失败，但记录将继续保存', 'warning');
        console.error('图片上传失败:', error);
      }
    }

    // 添加已存在的图片
    existingImages.forEach(img => {
      if (img.url) {
        imageUrls.push(img.url);
        imagePaths.push(img.path || '');
        // 如果有已存在的图片，保持原有的存储类型
        if (img.storage && !newImages.length) {
          storageType = img.storage;
        }
      }
    });

    // 处理日期格式，确保保存正确的时间（保持本地时区）
    let formattedDate = expenseForm.value.date;

    if (formattedDate) {
      // 如果是 Date 对象，直接使用 ISO 字符串（包含时区信息）
      if (formattedDate instanceof Date) {
        formattedDate = formattedDate.toISOString();
      } else if (typeof formattedDate === 'string') {
        // 如果是字符串，确保格式正确并转换为 ISO 格式
        try {
          const dateObj = new Date(formattedDate);
          if (!isNaN(dateObj.getTime())) {
            formattedDate = dateObj.toISOString();
          }
        } catch (error) {
          console.error('submitForm - 日期格式转换失败:', error);
          formattedDate = new Date().toISOString(); // 使用当前时间作为备用
        }
      }
    } else {
      formattedDate = new Date().toISOString(); // 如果没有日期，使用当前时间
    }

    const recordData = {
      user_id: user.id,
      pet_id: currentPetId.value,
      category: expenseForm.value.category,
      amount: expenseForm.value.amount,
      date: formattedDate,
      description: expenseForm.value.description || null,
      image_url: imageUrls.length > 0 ? imageUrls[0] : null, // 主图片
      image_path: imagePaths.length > 0 ? imagePaths[0] : null, // 主图片路径
      additional_images: imageUrls.length > 1 ? JSON.stringify(imageUrls.slice(1)) : null, // 额外图片
      additional_image_paths: imagePaths.length > 1 ? JSON.stringify(imagePaths.slice(1)) : null, // 额外图片路径
      // 新增存储相关字段
      storage_type: storageType,
      migration_status: 'completed' // 新上传的图片不需要迁移
    };

    // 如果使用缤纷云S3存储，设置S3路径字段
    if (storageType === 'binfen_s3') {
      recordData.s3_image_path = imagePaths.length > 0 ? imagePaths[0] : null;
      recordData.s3_additional_images = imagePaths.length > 1 ? JSON.stringify(imagePaths.slice(1)) : null;
    }

    let result;
    if (isEditing.value && editingRecord.value) {
      // 编辑时不需要更新 user_id
      const { user_id, ...updateData } = recordData;
      result = await supabase
        .from('expense_records')
        .update(updateData)
        .eq('id', editingRecord.value.id)
        .select(); // 获取更新后的完整记录
    } else {
      result = await supabase
        .from('expense_records')
        .insert([recordData])
        .select(); // 获取插入后的完整记录
    }

    if (result.error) throw result.error;

    // 局部更新数据而不是重新获取所有数据
    if (result.data && result.data.length > 0) {
      const recordData = result.data[0];
      if (isEditing.value) {
        updateExistingRecord(recordData);
      } else {
        insertNewRecord(recordData);
      }
    }

    showMessage(isEditing.value ? '花费记录更新成功' : '花费记录添加成功', 'success');
    showDialog.value = false;
  } catch (error) {
    console.error('保存花费记录失败:', error);
    showMessage('保存花费记录失败: ' + (error.message || error), 'error');
  } finally {
    submitting.value = false;
  }
};

const openEditDialog = (record: any) => {
  isEditing.value = true;
  editingRecord.value = record;

  // 使用ExpenseImageAdapter处理图片数据
  let images = [];
  try {
    const adapterImages = ExpenseImageAdapter.getImages(record);
    images = adapterImages.map(img => ({
      preview: img.url,
      url: img.url,
      path: img.path,
      storage: img.storage,
      migrated: img.migrated,
      needsUrlGeneration: img.needsUrlGeneration
    }));

    // 异步处理S3图片URL
    processEditDialogS3Images(images);
  } catch (error) {
    console.error('使用适配器获取图片失败，降级到原有逻辑:', error);

    // 降级到原有逻辑
    // 添加主图片
    if (record.image_url) {
      images.push({
        preview: record.image_url,
        url: record.image_url,
        path: record.image_path
      });
    }

    // 添加额外图片
    if (record.additional_images) {
      try {
        const additionalUrls = JSON.parse(record.additional_images);
        const additionalPaths = record.additional_image_paths ? JSON.parse(record.additional_image_paths) : [];

        additionalUrls.forEach((url: string, index: number) => {
          images.push({
            preview: url,
            url: url,
            path: additionalPaths[index] || ''
          });
        });
      } catch (error) {
        console.error('解析额外图片数据失败:', error);
      }
    }
  }

  // 处理日期格式，确保日期选择器能正确显示
  let recordDate = record.date || record.created_at;

  // 直接转换为 Date 对象，这是 Element Plus 最可靠的格式
  let dateObj = null;
  if (recordDate) {
    try {
      // 如果是只有日期的字符串（如 "2025-06-25"），需要特殊处理
      if (typeof recordDate === 'string' && recordDate.match(/^\d{4}-\d{2}-\d{2}$/)) {
        // 只有日期，没有时间，使用当前时间作为时间部分
        const today = new Date();
        const [year, month, day] = recordDate.split('-').map(Number);
        dateObj = new Date(year, month - 1, day, today.getHours(), today.getMinutes(), today.getSeconds());
      } else {
        // 有完整的时间戳，直接转换
        dateObj = new Date(recordDate);
      }

      // 检查日期是否有效
      if (isNaN(dateObj.getTime())) {
        console.error('openEditDialog - 无效的日期数据:', recordDate);
        dateObj = new Date(); // 使用当前时间作为备用
      }
    } catch (error) {
      console.error('openEditDialog - 日期转换失败:', error);
      dateObj = new Date(); // 使用当前时间作为备用
    }
  } else {
    dateObj = new Date(); // 如果没有日期数据，使用当前时间
  }

  expenseForm.value = {
    amount: parseFloat(record.amount),
    date: dateObj, // 使用 Date 对象
    category: record.category,
    description: record.description || '',
    images: images
  };

  showDialog.value = true;
};

const deleteRecord = async (record: any) => {
  try {
    await ElMessageBox.confirm(
      '确定要删除这条花费记录吗？',
      '确认删除',
      {
        confirmButtonText: '确定',
        cancelButtonText: '取消',
        type: 'warning'
      }
    );

    const { error } = await supabase
      .from('expense_records')
      .delete()
      .eq('id', record.id);

    if (error) throw error;

    // 局部更新：从数组中移除该记录
    removeRecord(record.id);

    ElMessage.success('花费记录删除成功');
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除花费记录失败:', error);
      ElMessage.error('删除花费记录失败');
    }
  }
};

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
    );

    const ids = selectedRecords.value.map(record => record.id);
    const { error } = await supabase
      .from('expense_records')
      .delete()
      .in('id', ids);

    if (error) throw error;

    // 局部更新：从数组中移除所有被删除的记录
    removeRecords(ids);

    ElMessage.success(`成功删除 ${selectedRecords.value.length} 条花费记录`);
    selectedRecords.value = [];
  } catch (error) {
    if (error !== 'cancel') {
      console.error('批量删除花费记录失败:', error);
      ElMessage.error('批量删除花费记录失败');
    }
  }
};

const handleSelectionChange = (selection: any[]) => {
  selectedRecords.value = selection;
};

const resetForm = () => {
  // 直接使用 Date 对象
  const now = new Date();

  expenseForm.value = {
    amount: null,
    date: now, // 直接使用 Date 对象
    category: '',
    description: '',
    images: []
  };

  // 清除上传组件
  if (uploadRef.value) {
    uploadRef.value.clearFiles();
  }

  if (formRef.value) {
    formRef.value.clearValidate();
  }
};

// 处理对话框关闭事件
const handleDialogClosed = () => {
  // 只在添加新记录时重置表单，编辑时不重置
  if (!isEditing.value) {
    resetForm();
  }
  // 清理编辑状态
  isEditing.value = false;
  editingRecord.value = null;
};

const handleCurrentPetChanged = async (event: any) => {
  const petId = event.detail?.petId || event;
  if (petId) {
    await Promise.all([
      fetchExpenseRecords(),
      fetchExpenseCategories()
    ]);
  } else {
    expenseRecords.value = [];
  }
};

// 处理ESC键事件
const handleEscKey = (event: KeyboardEvent) => {
  if (event.key === 'Escape') {
    // 检查是否有vue3-photo-preview的预览正在显示
    const photoPreviewOverlay = document.querySelector('.PhotoSlider__BannerWrap') ||
                                document.querySelector('.photo-slider') ||
                                document.querySelector('[class*="photo-preview"]') ||
                                document.querySelector('[class*="PhotoSlider"]');

    if (photoPreviewOverlay) {
      // 如果有图片预览，让预览组件自己处理ESC键，不关闭对话框
      return;
    }

    // 检查是否有图片正在上传
    const hasUploadingImages = expenseForm.value.images.some(img => img.uploading);
    if (hasUploadingImages) {
      // 如果有图片正在上传，不关闭对话框
      showMessage('图片正在上传中，请等待上传完成', 'warning');
      return;
    }

    // 如果没有图片预览且没有上传中的图片，则关闭对话框
    if (showDialog.value) {
      showDialog.value = false;
    }
  }
};

// 生命周期
onMounted(() => {
  // 监听当前宠物变化
  window.addEventListener('currentPetChanged', handleCurrentPetChanged, { passive: true });

  // 添加ESC键监听
  document.addEventListener('keydown', handleEscKey);

  // 使用 nextTick 确保组件完全挂载后再执行异步操作
  nextTick(async () => {
    try {
      // 确保petStore中有pets数据
      if (petStore.pets.length === 0) {
        await petStore.fetchPets();
      }

      // 获取当前选中的宠物ID
      const petId = localStorage.getItem('currentPetId');

      if (petId) {
        await Promise.all([
          fetchExpenseRecords(),
          fetchExpenseCategories()
        ]);
      } else {
        // 在模拟模式下设置默认宠物ID
        localStorage.setItem('currentPetId', 'mock-pet-1');
        await Promise.all([
          fetchExpenseRecords(),
          fetchExpenseCategories()
        ]);
      }
    } catch (error) {
      console.error('花费追踪页面初始化失败:', error);
    }
  });
});



// 监听折叠状态变化，确保图表正确渲染
watch(isChartCollapsed, async (newValue) => {
  if (!newValue) {
    // 展开时，等待DOM更新后重新渲染图表
    await nextTick();
    setTimeout(() => {
      if (chartRef.value) {
        chartRef.value.resize();
      }
    }, 100);
  }
});

// AI分析相关方法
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

// 处理重新生成分析报告
const handleRegenerateAnalysis = async () => {
  try {
    // 检查是否有保存的配置
    if (!lastAnalysisConfig.value) {
      showMessage('没有找到上次的分析配置，请重新配置', 'warning');
      // 关闭分析报告面板，显示配置面板
      showAiAnalysisDialog.value = false;
      showAiConfigPanel.value = true;
      analysisStartedFromConfig.value = true;
      return;
    }

    // 清空当前分析结果
    aiAnalysisResult.value = '';
    aiAnalysisMetadata.value = {};
    aiAnalysisStatistics.value = null;

    // 开始重新生成（保持在当前面板）
    aiAnalyzing.value = true;

    showMessage('开始重新生成分析报告...', 'info');

    // 根据AI模式选择分析方法
    const provider = lastAnalysisConfig.value.provider;

    if (provider && provider.type === 'webllm') {
      // 使用WebLLM本地分析
      await performWebLLMExpenseAnalysis(lastAnalysisConfig.value);
    } else {
      // 使用云端API分析（流式输出）
      await performStreamingCloudExpenseAnalysis(lastAnalysisConfig.value);
    }

    // 分析完成
    showMessage('重新生成完成！', 'success');

  } catch (error) {
    console.error('重新生成失败:', error);
    showMessage(`重新生成失败: ${error.message}`, 'error');
  } finally {
    aiAnalyzing.value = false;
  }
};

// 处理打开设置页面
const handleOpenSettings = () => {
  showAiConfigPanel.value = false;
  showAnalysisHistoryManager.value = false;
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

    // 保存配置数据，用于重新生成
    lastAnalysisConfig.value = configData;

    // 标记分析是从配置面板启动的
    analysisStartedFromConfig.value = true;
    // 隐藏AI配置面板，显示分析报告面板
    showAiConfigPanel.value = false;
    showAiAnalysisDialog.value = true;
    aiAnalyzing.value = true;
    aiAnalysisResult.value = null; // 重置结果状态

    // 从配置面板获取调试信息方法
    const addDebugInfo = aiConfigPanelRef.value?.addDebugInfo;

    if (addDebugInfo) {
      addDebugInfo('开始执行AI分析...', 'info');
    }

    // 根据AI模式选择分析方法
    const provider = configData.provider;

    if (provider && provider.type === 'webllm') {
      // 使用WebLLM本地分析
      if (addDebugInfo) {
        addDebugInfo(`使用WebLLM本地模式进行分析 - 模型: ${provider.modelKey}`, 'info');
      }
      await performWebLLMExpenseAnalysis(configData, addDebugInfo);
    } else {
      // 使用云端API分析（流式输出）
      if (addDebugInfo) {
        addDebugInfo('使用云端API模式进行分析', 'info');
      }
      await performStreamingCloudExpenseAnalysis(configData, addDebugInfo);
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
    ElMessage.error(`AI分析失败: ${error.message}`);

    const addDebugInfo = aiConfigPanelRef.value?.addDebugInfo;
    if (addDebugInfo) {
      addDebugInfo(`AI分析失败: ${error.message}`, 'error');
    }
  } finally {
    console.log('AI分析完成，设置aiAnalyzing为false');
    aiAnalyzing.value = false;

    // 使用 nextTick 确保状态更新
    await nextTick();

    // 通知配置面板分析结束
    if (aiConfigPanelRef.value) {
      aiConfigPanelRef.value.setAnalyzing(false);
    }

    console.log('分析结束后状态 - analysisStartedFromConfig:', analysisStartedFromConfig.value, 'aiAnalyzing:', aiAnalyzing.value);
  }
};

// 处理分析完成
const handleAnalysisComplete = (result) => {
  ElMessage.success('AI分析完成');
  // 可以在这里处理分析结果
};

// 流式云端API花费分析
const performStreamingCloudExpenseAnalysis = async (configData: any, addDebugInfo?: Function) => {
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
      addDebugInfo(`使用${cloudConfig.provider}进行花费分析`, 'info');
    }

    // 使用配置面板提供的prompt（支持用户修改）
    const promptData = configData.promptPreview;
    if (!promptData) {
      throw new Error('请先生成Prompt预览');
    }

    if (addDebugInfo) {
      addDebugInfo(`使用配置面板的prompt，系统prompt长度: ${promptData.systemPrompt?.length || 0}字符`, 'info');
      addDebugInfo(`用户prompt长度: ${promptData.userPrompt?.length || 0}字符`, 'info');
    }

    // 保存统计数据和prompt数据
    aiAnalysisStatistics.value = configData.dataPreview?.statistics || null;
    aiAnalysisPromptData.value = {
      systemPrompt: promptData.systemPrompt,
      userPrompt: promptData.userPrompt
    };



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
      addDebugInfo('开始接收流式数据...', 'info');
      addDebugInfo(`DeepSeek思考过程设置: ${cloudConfig[cloudConfig.provider]?.showThinking ? '启用' : '禁用'}`, 'info');
    }

    const streamGenerator = simpleAIService.streamChatCompletion(messages, {
      temperature: 0.3,
      maxTokens: 2000
    });

    let fullContent = '';
    let thinkingContent = '';
    let answerContent = '';
    const startTime = Date.now();

    for await (const chunk of streamGenerator) {
      // 处理DeepSeek推理模型的特殊格式
      if (chunk && typeof chunk === 'object') {
        if (chunk.type === 'reasoning' && chunk.isThinking) {
          // 实时显示思考过程
          thinkingContent += chunk.content;

          // 实时更新思考过程到元数据
          aiAnalysisMetadata.value = {
            ...aiAnalysisMetadata.value,
            thinking: thinkingContent,
            hasThinking: true
          };

          // 构建包含元数据的临时对象，让组件能够显示思考过程
          const tempAnalysisWithMetadata = {
            content: fullContent || '', // 当前的最终答案内容（可能为空）
            metadata: aiAnalysisMetadata.value
          };

          aiAnalysisResult.value = tempAnalysisWithMetadata;

          // 让出控制权，确保UI能够实时更新
          await nextTick();
          continue;
        }

        if (chunk.type === 'content' && !chunk.isThinking) {
          // 实时显示最终答案
          answerContent += chunk.content;
          fullContent += chunk.content;

          // 构建包含元数据的完整对象
          const currentAnalysisWithMetadata = {
            content: fullContent,
            metadata: aiAnalysisMetadata.value
          };

          aiAnalysisResult.value = currentAnalysisWithMetadata;

          // 让出控制权，确保UI能够实时更新
          await nextTick();
          continue;
        }

        if (chunk.type === 'final' && chunk.content?.type === 'deepseek_reasoning') {
          // DeepSeek推理模型最终结果
          const parsed = chunk.content;
          thinkingContent = parsed.thinking;
          answerContent = parsed.answer;
          fullContent = parsed.answer; // 显示最终答案

          // 保存思考过程到元数据
          aiAnalysisMetadata.value = {
            ...aiAnalysisMetadata.value,
            thinking: thinkingContent,
            hasThinking: parsed.hasThinking
          };

          // 构建包含元数据的分析结果对象
          const analysisWithMetadata = {
            content: fullContent,
            metadata: aiAnalysisMetadata.value
          };

          aiAnalysisResult.value = analysisWithMetadata;
          break;
        }
      }

      // 尝试两种方式累积内容
      let chunkText = '';
      if (typeof chunk === 'string') {
        chunkText = chunk;
      } else if (chunk && chunk.content) {
        chunkText = chunk.content;
      }

      if (chunkText) {
        fullContent += chunkText;
        // 实时更新显示内容（与体重追踪页面保持一致）
        aiAnalysisResult.value = fullContent;
      }
    }

    // 流式传输完成，更新最终结果
    const config = cloudConfig[cloudConfig.provider];
    const totalTime = Date.now() - startTime;
    const estimatedTokens = Math.ceil(fullContent.length / 4); // 粗略估算token数量

    // 创建包含metadata的结果对象（与体重追踪页面保持一致）
    const analysisWithMetadata = {
      content: fullContent,
      metadata: {
        provider: cloudConfig.provider,
        model: config.model || getDefaultModelName(cloudConfig.provider),
        tokenUsage: estimatedTokens,
        duration: totalTime,
        timestamp: new Date().toISOString(),
        dataOptimization: configData.dataPreview?.metadata,
        promptType: 'professional_expense_analysis',
        // 合并思考过程信息
        ...(aiAnalysisMetadata.value || {})
      }
    };

    aiAnalysisResult.value = analysisWithMetadata;

    if (addDebugInfo) {
      addDebugInfo(`${cloudConfig.provider}专业花费分析完成，用时${totalTime}ms`, 'success');
    }

  } catch (error) {
    throw error;
  }
};

// WebLLM本地花费分析
const performWebLLMExpenseAnalysis = async (configData: any, addDebugInfo?: Function) => {
  try {
    // 导入WebLLM服务
    const { getWebLLMService } = await import('@/services/webllmService');

    if (addDebugInfo) {
      addDebugInfo('初始化WebLLM服务...', 'info');
    }

    const webllmService = await getWebLLMService();
    const provider = configData.provider;
    const modelKey = provider.modelKey;

    if (addDebugInfo) {
      addDebugInfo(`使用模型: ${modelKey}`, 'info');
    }

    // 使用配置面板提供的prompt（支持用户修改）
    const promptData = configData.promptPreview;
    if (!promptData) {
      throw new Error('请先生成Prompt预览');
    }

    if (addDebugInfo) {
      addDebugInfo(`使用配置面板的prompt进行WebLLM分析`, 'info');
    }

    // 保存统计数据和prompt数据
    aiAnalysisStatistics.value = configData.dataPreview?.statistics || null;
    aiAnalysisPromptData.value = {
      systemPrompt: promptData.systemPrompt,
      userPrompt: promptData.userPrompt
    };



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
      maxTokens: 2000
    });

    const totalTime = Date.now() - startTime;

    if (addDebugInfo) {
      addDebugInfo(`WebLLM分析完成，用时${totalTime}ms`, 'info');
    }

    // 处理分析结果
    let analysisContent;
    if (result?.choices?.[0]?.message?.content) {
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
        dataOptimization: configData.dataPreview?.metadata,
        promptType: 'professional_expense_analysis'
      }
    };

    aiAnalysisResult.value = analysisWithMetadata;

    if (addDebugInfo) {
      addDebugInfo('WebLLM花费分析完成', 'success');
    }

  } catch (error) {
    throw error;
  }
};

// 导出导入相关方法
const openExportDialog = () => {
  showExportDialog.value = true;
};

const openImportDialog = () => {
  showImportDialog.value = true;
};

const handleExportSuccess = (result: any) => {
  ElMessage.success(`导出成功！文件名: ${result.filename}`);
};

const handleImportSuccess = async (result: any) => {
  ElMessage.success(`导入成功！共导入 ${result.recordCount} 条记录`);

  // 刷新数据
  await fetchExpenseRecords();
};

// 获取默认模型名称
const getDefaultModelName = (provider: string) => {
  const defaultModels = {
    'openai': 'gpt-3.5-turbo',
    'zhipu': 'glm-4',
    'tongyi': 'qwen-turbo',
    'claude': 'claude-3-haiku',
    'deepseek': 'deepseek-chat',
    'volcengine': 'doubao-lite-4k'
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

// 保存AI分析报告到Supabase数据库
const saveAnalysisReport = async () => {
  if (!aiAnalysisResult.value) return;

  savingReport.value = true;
  try {
    // 获取分析内容
    const analysisContent = getAnalysisText(aiAnalysisResult.value);
    const metadata = getAnalysisMetadata(aiAnalysisResult.value);

    const reportData = {
      petId: currentPetId.value,
      petName: currentPetInfo.value?.name || '未知宠物',
      analysisContent: analysisContent,
      metadata: {
        ...metadata,
        recordCount: expenseRecords.value.length,
        petSpecies: currentPetInfo.value?.species || '未知',
        petBirthDate: currentPetInfo.value?.birth_date || null,
        analysisType: 'expense',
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
    ElMessage.error('保存分析报告失败');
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
  } else if (aiAnalysisResult.value.content) {
    analysisContent = aiAnalysisResult.value.content;
  }

  // 生成Markdown内容
  const markdownContent = generateMarkdownExpenseReport(petInfo, analysisContent, reportDate);

  const blob = new Blob([markdownContent], {
    type: 'text/markdown;charset=utf-8'
  });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = `${petInfo?.name || '宠物'}-花费分析报告-${reportDate.toISOString().split('T')[0]}.md`;
  link.click();
  URL.revokeObjectURL(url);

  ElMessage.success('AI分析报告已导出为Markdown文档');
};

// 生成Markdown格式的花费分析报告
const generateMarkdownExpenseReport = (petInfo, analysisContent, reportDate) => {
  const formatDate = (date) => date.toLocaleDateString('zh-CN', {
    year: 'numeric',
    month: 'long',
    day: 'numeric'
  });

  const metadata = getAnalysisMetadata(aiAnalysisResult.value);

  return `# 🐾 ${petInfo?.name || '宠物'} - AI花费分析报告

## 📊 报告信息

- **宠物姓名**: ${petInfo?.name || '未知'}
- **品种**: ${petInfo?.species || '未知'}
- **报告日期**: ${formatDate(reportDate)}
- **分析引擎**: ${metadata?.provider || '未知'}
- **数据记录数**: ${expenseRecords.value.length}条

---

## 💰 分析结果

${analysisContent}

---

## 📝 报告说明

- 本报告基于宠物的历史花费记录生成
- 分析结果仅供参考，具体消费决策请结合实际情况
- 建议定期记录和分析宠物花费，以便更好地管理预算

---

*报告生成时间: ${reportDate.toLocaleString('zh-CN')}*
*由 Hay!Pet 宠物管理系统 AI分析功能生成*`;
};

onBeforeUnmount(() => {
  window.removeEventListener('currentPetChanged', handleCurrentPetChanged);
  document.removeEventListener('keydown', handleEscKey);
});
</script>

<style scoped>
.expense-tracking-view {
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

/* 页面标题区域 */
.page-header {
  margin-bottom: 24px;
}

.header-content {
  display: flex;
  justify-content: space-between;
  align-items: center;
  padding: 0 4px;
}

.page-title {
  font-size: 28px;
  font-weight: 600;
  color: #303133;
  margin: 0;
  background: linear-gradient(135deg, #409EFF, #67C23A);
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  background-clip: text;
}

.header-actions {
  display: flex;
  gap: 12px;
}

.add-expense-btn {
  background: linear-gradient(135deg, #409EFF, #67C23A);
  border: none;
  border-radius: 12px;
  padding: 12px 24px;
  font-size: 16px;
  font-weight: 500;
  transition: all 0.3s ease;
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
}

.add-expense-btn:hover {
  transform: translateY(-2px);
  box-shadow: 0 6px 20px rgba(64, 158, 255, 0.4);
}

.add-icon {
  margin-right: 8px;
  font-size: 18px;
}

.btn-text {
  font-size: 16px;
}

/* 时间控制面板 */
.time-controls-section {
  margin-bottom: 24px;
}

.time-controls-card {
  border-radius: 12px;
  border: none;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.1);
}

.time-controls-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.controls-title-section {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.controls-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
}

.current-period-info {
  font-size: 14px;
  color: #909399;
}

.controls-actions {
  display: flex;
  gap: 16px;
  align-items: center;
}

/* 快速记账面板 */
.quick-expense-section {
  margin-bottom: 24px;
}

.quick-expense-card {
  border-radius: 12px;
  border: none;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.1);
  background: linear-gradient(135deg, #f8f9fa 0%, #ffffff 100%);
}

.quick-expense-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
}

.quick-expense-header-right {
  display: flex;
  align-items: center;
  gap: 16px;
}

.quick-expense-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
}

.detailed-entry-btn {
  flex-shrink: 0;
  background: linear-gradient(135deg, #909399, #606266);
  border: none;
  border-radius: 6px;
  padding: 8px 16px;
  font-weight: 500;
  transition: all 0.3s ease;
  color: white;
}

.detailed-entry-btn:hover:not(:disabled) {
  transform: translateY(-1px);
  box-shadow: 0 4px 12px rgba(144, 147, 153, 0.3);
  background: linear-gradient(135deg, #606266, #909399);
}

.quick-expense-content {
  display: flex;
  flex-direction: column;
  gap: 24px;
}

.section-label {
  font-size: 14px;
  font-weight: 500;
  color: #606266;
  margin-bottom: 12px;
}

/* 分类标签面板 */
.category-tags-section {
  margin-bottom: 20px;
}

.category-tags-container {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  align-items: center;
}

.all-category-tag {
  margin-right: 8px;
}

.draggable-categories {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  align-items: center;
}

/* 拖拽状态样式 */
.is-dragging {
  opacity: 0.8;
  transform: rotate(5deg);
  transition: all 0.3s ease;
}

.ghost {
  opacity: 0.5;
  background: #f0f9ff;
  border: 2px dashed #409EFF;
}

/* AddButton 组件自带样式，无需额外定义 */

/* 快速输入区域 */
.quick-input-section {
  background: #f8f9fa;
  border-radius: 8px;
  padding: 16px;
  border: 1px solid #e4e7ed;
}

.quick-input-form {
  display: flex;
  gap: 12px;
  align-items: center;
  margin-bottom: 8px;
}

.quick-action-buttons {
  display: flex;
  gap: 8px;
  align-items: center;
}

.amount-input {
  width: 120px;
  flex-shrink: 0;
}

.description-input {
  flex: 1;
  min-width: 150px;
}

.quick-add-btn {
  flex-shrink: 0;
  background: linear-gradient(135deg, #67C23A, #409EFF);
  border: none;
  border-radius: 6px;
  padding: 8px 16px;
  font-weight: 500;
  transition: all 0.3s ease;
}

.quick-add-btn:hover:not(:disabled) {
  transform: translateY(-1px);
  box-shadow: 0 4px 12px rgba(103, 194, 58, 0.3);
}

.quick-add-btn:disabled {
  background: #c0c4cc;
  cursor: not-allowed;
}

.category-hint {
  text-align: center;
  margin-top: 8px;
}

.selected-category-hint {
  font-size: 12px;
  color: #909399;
}

.selected-category-hint .category-name {
  color: #409EFF;
  font-weight: 500;
}

.no-category-hint {
  font-size: 12px;
  color: #909399;
  padding: 8px 12px;
  background: #f8f9fa;
  border-radius: 6px;
  border: 1px dashed #e4e7ed;
}

/* 快速金额选择 */
.quick-amounts-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(80px, 1fr));
  gap: 12px;
}

.quick-amount-btn {
  border: 2px solid #e4e7ed;
  border-radius: 8px;
  padding: 12px 16px;
  font-size: 14px;
  font-weight: 500;
  color: #606266;
  background: white;
  transition: all 0.3s ease;
  min-height: 44px;
}

.quick-amount-btn:hover {
  border-color: #409EFF;
  color: #409EFF;
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.2);
}

.quick-amount-btn.selected {
  border-color: #409EFF;
  background: linear-gradient(135deg, #409EFF, #67C23A);
  color: white;
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
}

/* 快速类别选择 */
.quick-categories-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(100px, 1fr));
  gap: 12px;
}

.quick-category-btn {
  border: 2px solid #e4e7ed;
  border-radius: 8px;
  padding: 12px 8px;
  background: white;
  transition: all 0.3s ease;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 6px;
  min-height: 64px;
  color: #606266;
}

.quick-category-btn:hover {
  border-color: var(--category-color);
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.1);
}

.quick-category-btn.selected {
  border-color: var(--category-color);
  background: var(--category-color);
  color: white;
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.2);
}

.category-icon {
  font-size: 20px;
}

.category-name {
  font-size: 12px;
  font-weight: 500;
}

/* 快速提交区域 */
.quick-submit-section {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 16px;
  background: #f8f9fa;
  border-radius: 8px;
  gap: 16px;
}

.quick-form-preview {
  flex: 1;
}

.preview-text {
  font-size: 16px;
  font-weight: 500;
  color: #303133;
}

.preview-placeholder {
  font-size: 14px;
  color: #909399;
}

.quick-submit-btn {
  background: linear-gradient(135deg, #67C23A, #409EFF);
  border: none;
  border-radius: 8px;
  padding: 12px 24px;
  font-size: 14px;
  font-weight: 500;
  transition: all 0.3s ease;
  min-width: 120px;
}

.quick-submit-btn:hover:not(:disabled) {
  transform: translateY(-2px);
  box-shadow: 0 6px 20px rgba(103, 194, 58, 0.4);
}

.quick-submit-btn:disabled {
  background: #c0c4cc;
  cursor: not-allowed;
}

/* 花费概览区域样式已移至上方动画部分 */

.expense-chart-card {
  border-radius: 12px;
  border: none;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.1);
  margin-bottom: 24px;
}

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
  font-size: 18px;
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
  border: none;
  font-weight: 600;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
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

.dialog-footer {
  display: flex;
  justify-content: flex-end;
  gap: 12px;
}

/* 响应式设计 */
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

  .chart-type-selector {
    order: 1;
  }

  .collapse-btn {
    order: 3;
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

  .chart-type-selector {
    order: 1;
  }

  .collapse-btn {
    order: 3;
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

/* 图表类型选择器样式 */
.chart-type-selector {
  flex-shrink: 0;
}

/* 折叠按钮样式 */
.collapse-btn {
  color: #606266;
  transition: all 0.3s ease;
}

.collapse-btn:hover {
  color: #409EFF;
  background: rgba(64, 158, 255, 0.1);
}

.chart-controls-right {
  display: flex;
  align-items: center;
  gap: 12px;
}

.collapse-btn {
  color: #909399;
  font-size: 13px;
  padding: 4px 8px;
  border-radius: 4px;
  transition: all 0.2s ease;
}

.collapse-btn:hover {
  background: #f5f7fa;
  color: #409EFF;
}

/* 图表类型切换样式 */
.chart-type-selector {
  display: flex;
  align-items: center;
}

.chart-type-selector :deep(.enhanced-view-toggle) {
  background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
  border-radius: 8px;
  padding: 2px;
  box-shadow: 0 2px 8px rgba(102, 126, 234, 0.3);
}

.chart-type-selector :deep(.toggle-option) {
  border-radius: 6px;
  font-weight: 500;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
}

.chart-type-selector :deep(.toggle-option.active) {
  background: white;
  color: #667eea;
  box-shadow: 0 2px 6px rgba(0, 0, 0, 0.15);
  transform: translateY(-1px);
}

.chart-type-selector :deep(.toggle-option:not(.active)) {
  color: rgba(255, 255, 255, 0.8);
}

.chart-type-selector :deep(.toggle-option:not(.active):hover) {
  color: white;
  background: rgba(255, 255, 255, 0.1);
}

/* 时间维度切换样式 */
.time-dimension-selector {
  display: flex;
  align-items: center;
  margin-left: 16px;
}

.time-dimension-selector :deep(.enhanced-view-toggle) {
  background: #f8f9fa;
  border: 1px solid #e9ecef;
  border-radius: 6px;
  padding: 2px;
}

.time-dimension-selector :deep(.toggle-option) {
  border-radius: 4px;
  font-weight: 500;
  color: #6c757d;
  transition: all 0.2s ease;
}

.time-dimension-selector :deep(.toggle-option.active) {
  background: #409EFF;
  color: white;
  box-shadow: 0 1px 3px rgba(64, 158, 255, 0.3);
}

.time-dimension-selector :deep(.toggle-option:not(.active):hover) {
  background: #e9ecef;
  color: #495057;
}

.chart-content {
  padding: 0;
  position: relative;
  min-height: 400px;
  overflow: hidden;
  transition: all 0.5s cubic-bezier(0.4, 0, 0.2, 1);
  opacity: 1;
}

.chart-content > * {
  transition: all 0.3s ease-in-out;
}

/* 展开时的渐入动画 */
.chart-content.expanding {
  opacity: 0;
  animation: chartFadeIn 0.5s ease-out 0.3s forwards;
}

@keyframes chartFadeIn {
  from {
    opacity: 0;
    transform: translateY(10px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

/* 优化的折叠动画 */
.expense-overview-section {
  transition: all 0.5s cubic-bezier(0.4, 0, 0.2, 1);
  margin-bottom: 24px;
}

.expense-overview-section.chart-collapsed {
  margin-bottom: 12px;
}

.expense-records-section {
  transition: all 0.5s cubic-bezier(0.4, 0, 0.2, 1);
  margin-bottom: 24px;
}

.expense-records-section.chart-collapsed {
  transform: translateY(-12px);
  transition-delay: 0.2s; /* 延迟历史记录面板的移动 */
}

/* Element Plus 折叠过渡优化 */
.el-collapse-transition {
  transition: all 0.5s cubic-bezier(0.4, 0, 0.2, 1) !important;
}

/* 图表容器动画 */
.chart-container {
  transition: all 0.3s ease-in-out;
}

/* 折叠时的图表优化 */
.expense-chart {
  transition: all 0.3s ease-in-out;
}

.chart-container {
  width: 100%;
  height: 400px;
  min-height: 300px;
  position: relative;
  transition: all 0.3s ease-in-out;
}

.expense-chart {
  height: 100% !important;
  width: 100% !important;
  cursor: pointer;
  transition: all 0.3s ease-in-out;
}

.expense-chart:hover {
  transform: scale(1.01);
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

.total-expense .stat-icon {
  background: linear-gradient(135deg, #E6A23C, #F56C6C);
}

.average-expense .stat-icon {
  background: linear-gradient(135deg, #409EFF, #67C23A);
}

.highest-expense .stat-icon {
  background: linear-gradient(135deg, #909399, #606266);
}

.current-period-expense .stat-icon {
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
  transform: translateY(-4px) scale(1.01);
}

/* 循环指示器 */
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
  opacity: 0;
  transition: all 0.3s ease;
  box-shadow: 0 2px 6px rgba(0, 0, 0, 0.1);
}

.clickable-stat-card:hover .cycle-indicator {
  opacity: 1;
  transform: rotate(180deg);
}

/* 循环提示文字 */
.cycle-hint {
  font-size: 11px;
  color: #67C23A;
  margin-top: 4px;
  opacity: 0;
  transition: all 0.3s ease;
  font-weight: 500;
}

.clickable-stat-card:hover .cycle-hint {
  opacity: 1;
}

/* 图片上传相关样式 */
.image-upload-section {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.image-uploader {
  border: 2px dashed #d9d9d9;
  border-radius: 8px;
  width: 120px;
  height: 120px;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.3s ease;
}

.image-uploader:hover {
  border-color: #409EFF;
}

.upload-placeholder {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  color: #8c939d;
}

.upload-icon {
  font-size: 28px;
}

.upload-text {
  font-size: 12px;
}

.image-preview {
  position: relative;
  width: 100%;
  height: 100%;
  border-radius: 6px;
  overflow: hidden;
}

.preview-image {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.image-overlay {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(0, 0, 0, 0.5);
  display: flex;
  align-items: center;
  justify-content: center;
  opacity: 0;
  transition: opacity 0.3s ease;
}

.image-preview:hover .image-overlay {
  opacity: 1;
}

.overlay-icon {
  color: white;
  font-size: 20px;
}

.image-actions {
  display: flex;
  gap: 8px;
}

/* 快速记账图片上传样式 */
.quick-image-upload-container {
  position: relative;
  flex-shrink: 0;
}

.quick-image-uploader {
  flex-shrink: 0;
}

.quick-image-btn {
  position: relative;
  overflow: hidden;
  transition: all 0.3s ease;
  width: 100px !important;
  min-width: 100px;
  max-width: 100px;
}

/* 按钮内部进度条填充效果 */
.button-progress-fill {
  position: absolute;
  top: 0;
  left: 0;
  height: 100%;
  background: linear-gradient(90deg, #409EFF, #67C23A);
  transition: width 0.3s ease;
  z-index: 1;
  border-radius: inherit;
}

.button-progress-fill::after {
  content: '';
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: linear-gradient(90deg, transparent, rgba(255, 255, 255, 0.4), transparent);
  animation: button-progress-shine 1.5s infinite;
}

@keyframes button-progress-shine {
  0% { transform: translateX(-100%); }
  100% { transform: translateX(100%); }
}

.button-content {
  position: relative;
  z-index: 2;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 4px;
  width: 100%;
}

/* 上传时文字变为白色 */
.quick-image-btn.uploading .button-content {
  color: white;
  text-shadow: 0 1px 2px rgba(0, 0, 0, 0.3);
}

.button-text {
  white-space: nowrap;
}

/* 上传状态下的按钮样式 */
.quick-image-btn.uploading {
  pointer-events: none;
  cursor: not-allowed;
}

/* 悬浮预览面板样式 */
.image-tooltip {
  position: absolute;
  bottom: 100%;
  left: 50%;
  transform: translateX(-50%);
  margin-bottom: 8px;
  z-index: 1000;
  animation: tooltip-fade-in 0.2s ease-out;
}

@keyframes tooltip-fade-in {
  from {
    opacity: 0;
    transform: translateX(-50%) translateY(10px);
  }
  to {
    opacity: 1;
    transform: translateX(-50%) translateY(0);
  }
}

.tooltip-content {
  background: white;
  border-radius: 8px;
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.15);
  padding: 12px;
  border: 1px solid #e4e7ed;
  width: 100%;
}

/* 单张图片布局 */
.image-tooltip.images-1 {
  min-width: 200px;
  max-width: 300px;
}

/* 两张图片布局 */
.image-tooltip.images-2 {
  min-width: 350px;
  max-width: 400px;
}

/* 三张图片布局 */
.image-tooltip.images-3 {
  min-width: 450px;
  max-width: 500px;
}

.images-grid {
  display: grid;
  gap: 12px;
}

/* 单张图片网格 */
.images-1 .images-grid {
  grid-template-columns: 1fr;
}

/* 两张图片网格 */
.images-2 .images-grid {
  grid-template-columns: 1fr 1fr;
}

/* 三张图片网格 */
.images-3 .images-grid {
  grid-template-columns: 1fr 1fr 1fr;
}

.image-item {
  position: relative;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
}

.tooltip-image {
  width: 80px;
  height: 80px;
  object-fit: cover;
  border-radius: 6px;
  flex-shrink: 0;
}

.image-overlay {
  position: absolute;
  top: 2px;
  right: 2px;
  opacity: 0;
  transition: opacity 0.2s ease;
}

.image-item:hover .image-overlay {
  opacity: 1;
}

.delete-btn {
  width: 20px;
  height: 20px;
  padding: 0;
  background: rgba(245, 108, 108, 0.9);
  border: none;
  color: white;
}

.delete-btn:hover {
  background: #f56c6c;
}

.image-info {
  text-align: center;
  min-width: 0;
  width: 100%;
}

.file-name {
  font-size: 12px;
  font-weight: 500;
  color: #303133;
  margin: 0 0 2px 0;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
  line-height: 1.3;
}

.file-size {
  font-size: 11px;
  color: #909399;
  margin: 0;
}

.tooltip-arrow {
  position: absolute;
  top: 100%;
  left: 50%;
  transform: translateX(-50%);
  width: 0;
  height: 0;
  border-left: 6px solid transparent;
  border-right: 6px solid transparent;
  border-top: 6px solid white;
}

.tooltip-arrow::before {
  content: '';
  position: absolute;
  top: -7px;
  left: -6px;
  width: 0;
  height: 0;
  border-left: 6px solid transparent;
  border-right: 6px solid transparent;
  border-top: 6px solid #e4e7ed;
}

/* 表格图片相关样式 */
.image-cell {
  display: flex;
  justify-content: center;
  align-items: center;
}

.expense-images-preview {
  display: flex;
  align-items: center;
  gap: 4px;
}

.expense-image-preview {
  width: 40px;
  height: 40px;
  border-radius: 4px;
  overflow: hidden;
  cursor: pointer;
  transition: transform 0.2s ease;
  position: relative;
}

.expense-image-preview:hover {
  transform: scale(1.1);
}

.expense-thumbnail {
  width: 100%;
  height: 100%;
  object-fit: cover;
}

.additional-images-indicator {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 24px;
  height: 24px;
  background: #409EFF;
  color: white;
  border-radius: 50%;
  font-size: 10px;
  font-weight: 600;
  cursor: pointer;
  transition: all 0.2s ease;
}

.additional-images-indicator:hover {
  background: #337ecc;
  transform: scale(1.1);
}

.image-count {
  line-height: 1;
}

.no-image {
  color: #c0c4cc;
  font-size: 12px;
}

/* 多图片上传样式 */
.multi-image-upload {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.uploaded-images {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 16px;
  max-width: 100%;
}

.uploaded-image-item {
  position: relative;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  padding: 12px;
  border: 1px solid #e4e7ed;
  border-radius: 12px;
  background: #fafafa;
  transition: all 0.2s ease;
  min-height: 160px;
}

.uploaded-image-item:hover {
  border-color: #409EFF;
  background: #f0f9ff;
}

.uploaded-preview-image {
  width: 80px;
  height: 80px;
  object-fit: cover;
  border-radius: 8px;
  cursor: pointer;
  flex-shrink: 0;
}

.uploaded-image-item .image-overlay {
  position: absolute;
  top: 4px;
  right: 4px;
  opacity: 0;
  transition: opacity 0.2s ease;
}

.uploaded-image-item:hover .image-overlay {
  opacity: 1;
}

.remove-image-btn {
  width: 24px;
  height: 24px;
  padding: 0;
  background: rgba(245, 108, 108, 0.9);
  border: none;
  color: white;
}

.remove-image-btn:hover {
  background: #f56c6c;
}

.image-info {
  text-align: center;
  width: 100%;
}

.image-name {
  font-size: 11px;
  color: #606266;
  word-break: break-all;
  line-height: 1.2;
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
  text-align: center;
  margin-top: 4px;
}

.upload-placeholder.disabled {
  background: #f5f7fa;
  color: #c0c4cc;
  cursor: not-allowed;
}

.upload-placeholder.disabled .upload-icon {
  color: #c0c4cc;
}

/* 图片预览对话框样式 */
.image-preview-container {
  display: flex;
  justify-content: center;
  align-items: center;
  padding: 20px;
}

.preview-full-image {
  max-width: 100%;
  max-height: 70vh;
  object-fit: contain;
  border-radius: 8px;
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
}



.stat-label {
  display: block;
  font-size: 14px;
  color: #909399;
  margin-bottom: 8px;
  font-weight: 500;
}

.stat-value {
  font-size: 24px;
  font-weight: 700;
  color: #303133;
  line-height: 1.2;
  margin-bottom: 4px;
}

.stat-date {
  font-size: 12px;
  color: #C0C4CC;
  font-weight: 400;
}

/* 记录表格区域样式已移至上方动画部分 */

.expense-records-section .el-card__body {
  transition: opacity 0.3s ease-in-out;
  min-height: 200px;
}

.table-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 16px;
}

.table-title-section {
  display: flex;
  align-items: center;
  gap: 12px;
  flex: 1;
  flex-wrap: wrap;
}

.record-info {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-left: auto;
}

.page-info {
  font-size: 12px;
  color: #909399;
  background: #f5f7fa;
  padding: 2px 8px;
  border-radius: 12px;
}

.page-size-btn {
  color: #606266;
  transition: all 0.3s ease;
}

.page-size-btn:hover {
  color: #409EFF;
  background: rgba(64, 158, 255, 0.1);
}

/* 分页组件样式 */
.pagination-container {
  display: flex;
  justify-content: center;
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
  background: #409EFF;
  color: white;
}

.table-pagination :deep(.el-pager li.is-active) {
  background: #409EFF;
  color: white;
  font-weight: 600;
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
  display: flex;
  align-items: center;
  gap: 8px;
  margin-top: 16px;
  flex-wrap: wrap;
}

.preset-label {
  font-size: 14px;
  color: #909399;
  margin-right: 8px;
}

/* 隐私保护按钮样式 */
.privacy-toggle-btn {
  color: #909399;
  transition: all 0.3s ease;
  padding: 4px 8px;
  border-radius: 6px;
}

.privacy-toggle-btn:hover {
  color: #409EFF;
  background: rgba(64, 158, 255, 0.1);
  transform: scale(1.05);
}

.privacy-toggle-btn:active {
  transform: scale(0.95);
}

/* 导出导入按钮组样式 */
.export-import-group {
  display: flex;
  align-items: center;
  gap: 8px;
}

.export-import-group .btn-text {
  margin-left: 4px;
}

/* 隐私模式图片占位符样式 */
.privacy-image-placeholder {
  display: flex;
  justify-content: center;
  align-items: center;
}

.privacy-placeholder-grid {
  display: flex;
  gap: 4px;
  align-items: center;
}

.privacy-placeholder-item {
  width: 32px;
  height: 32px;
  background: #f5f7fa;
  border: 1px solid #e4e7ed;
  border-radius: 4px;
  display: flex;
  align-items: center;
  justify-content: center;
  transition: all 0.3s ease;
}

.privacy-placeholder-item:hover {
  background: #ecf5ff;
  border-color: #b3d8ff;
}

.privacy-image-icon {
  color: #c0c4cc;
  font-size: 16px;
}

/* 不同数量图片的占位符布局 */
.privacy-placeholder-grid.images-count-1 {
  justify-content: center;
}

.privacy-placeholder-grid.images-count-2 {
  justify-content: center;
}

.privacy-placeholder-grid.images-count-3 {
  justify-content: center;
}

.table-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
}

.filter-status {
  font-size: 14px;
  color: #409EFF;
  background: #e3f2fd;
  padding: 2px 8px;
  border-radius: 12px;
  font-weight: 500;
}

.record-count {
  font-size: 12px;
  color: #909399;
  background: #f5f7fa;
  padding: 2px 8px;
  border-radius: 10px;
}

.table-actions {
  display: flex;
  align-items: center;
  gap: 12px;
}

.clear-filter-btn {
  border-radius: 16px;
  padding: 4px 12px;
  font-size: 12px;
  height: 28px;
}

.delete-batch-btn {
  background: linear-gradient(135deg, #F56C6C, #E6A23C);
  border: none;
  border-radius: 8px;
  padding: 8px 16px;
  font-size: 14px;
  font-weight: 500;
  transition: all 0.3s ease;
}

.delete-batch-btn:hover {
  transform: translateY(-1px);
  box-shadow: 0 4px 12px rgba(245, 108, 108, 0.3);
}

.delete-icon {
  margin-right: 6px;
}

/* 表格样式 */
.column-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  width: 100%;
}

.sort-buttons {
  display: flex;
  gap: 4px;
  margin-left: 8px;
}

.date-cell {
  display: flex;
  align-items: center;
  gap: 8px;
}

.date-icon {
  color: #409EFF;
  font-size: 16px;
}

.amount-cell {
  display: flex;
  justify-content: center;
  align-items: center;
  width: 100%;
}

.amount-tag {
  font-weight: 600;
  font-size: 14px;
}

/* 强制表格列居中对齐 */
:deep(.el-table .cell) {
  text-align: center;
}

/* 日期列保持左对齐 */
:deep(.el-table .date-cell) {
  text-align: left;
  justify-content: flex-start;
}

.description-text {
  color: #606266;
  line-height: 1.4;
}

.action-buttons {
  display: flex;
  gap: 8px;
  justify-content: center;
}

/* 表格行样式 */
:deep(.el-table .alternate-row) {
  background-color: #fafafa;
}

:deep(.el-table .alternate-row:hover > td) {
  background-color: #f0f9ff !important;
}

/* 对话框样式 */
.amount-input-group {
  display: flex;
  align-items: center;
  gap: 12px;
}

.amount-btn {
  color: #409EFF;
  font-size: 16px;
  padding: 6px;
  border-radius: 6px;
  transition: all 0.2s ease;
  min-width: 32px;
  height: 32px;
  display: flex;
  align-items: center;
  justify-content: center;
}

.amount-btn:hover {
  background: #e3f2fd;
  color: #1976d2;
  transform: scale(1.1);
}

.unit-label {
  font-size: 16px;
  color: #606266;
  font-weight: 500;
}

/* 响应式设计 */

/* 大屏幕桌面端 (≥1200px) */
@media (min-width: 1200px) {
  .stats-grid {
    grid-template-columns: repeat(4, 1fr);
    gap: 24px;
  }

  .quick-amounts-grid {
    grid-template-columns: repeat(6, 1fr);
  }

  .quick-categories-grid {
    grid-template-columns: repeat(6, 1fr);
  }

  .chart-controls {
    flex-direction: row;
    gap: 20px;
  }

  .chart-controls-left,
  .chart-controls-right {
    flex-direction: row;
    gap: 16px;
  }
}

/* 平板端 (768px - 1199px) */
@media (min-width: 769px) and (max-width: 1199px) {
  .expense-tracking-view {
    padding: 18px;
  }

  .stats-grid {
    grid-template-columns: repeat(2, 1fr);
    gap: 18px;
  }

  .quick-amounts-grid {
    grid-template-columns: repeat(4, 1fr);
  }

  .quick-categories-grid {
    grid-template-columns: repeat(4, 1fr);
  }

  .chart-card-header {
    flex-wrap: wrap;
    gap: 12px;
  }

  .chart-controls {
    flex-direction: row;
    gap: 16px;
  }

  .chart-controls-left,
  .chart-controls-right {
    flex-direction: row;
    gap: 12px;
  }

  /* 平板端表格优化 */
  .expense-chart {
    height: 350px;
  }

  .stat-content {
    padding: 20px;
  }
}

/* 移动端 (≤768px) */
@media (max-width: 768px) {
  .expense-tracking-view {
    padding: 12px;
  }

  .header-content {
    flex-direction: column;
    gap: 16px;
    align-items: stretch;
  }

  .page-title {
    font-size: 26px;
    text-align: center;
  }

  .add-expense-btn {
    width: 100%;
    justify-content: center;
  }

  .stats-grid {
    grid-template-columns: 1fr;
    gap: 16px;
  }

  .stat-content {
    padding: 18px;
  }

  .table-header {
    flex-direction: column;
    gap: 12px;
    align-items: stretch;
  }

  .table-title-section {
    flex-direction: column;
    align-items: flex-start;
    gap: 8px;
  }

  .table-actions {
    justify-content: flex-start;
  }

  .quick-input-form {
    flex-direction: column;
    gap: 12px;
  }

  .amount-input,
  .description-input {
    width: 100%;
  }

  .category-tags-container {
    justify-content: center;
  }

  .chart-card-header {
    flex-direction: column;
    align-items: stretch;
    gap: 12px;
  }

  .chart-controls {
    flex-direction: column;
    gap: 12px;
  }

  .chart-controls-left,
  .chart-controls-right {
    flex-direction: column;
    gap: 8px;
    width: 100%;
  }

  .quick-amounts-grid {
    grid-template-columns: repeat(3, 1fr);
    gap: 8px;
  }

  .quick-categories-grid {
    grid-template-columns: repeat(3, 1fr);
    gap: 8px;
  }

  .quick-submit-section {
    flex-direction: column;
    gap: 12px;
    text-align: center;
  }

  .quick-submit-btn {
    width: 100%;
  }

  .expense-chart {
    height: 300px;
  }

  /* 移动端表格滚动优化 */
  .expense-records-section :deep(.el-table) {
    font-size: 14px;
  }

  .expense-records-section :deep(.el-table th) {
    padding: 8px 4px;
  }

  .expense-records-section :deep(.el-table td) {
    padding: 8px 4px;
  }

  /* 移动端分页优化 */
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

  .record-info {
    flex-direction: column;
    align-items: flex-start;
    gap: 4px;
  }

  .page-info {
    font-size: 11px;
  }

  /* 移动端多图片上传优化 */
  .uploaded-images {
    grid-template-columns: repeat(2, 1fr);
    gap: 12px;
  }

  .uploaded-image-item {
    min-height: 140px;
    padding: 10px;
  }

  .uploaded-preview-image {
    width: 70px;
    height: 70px;
  }

  .amount-tag {
    font-size: 12px;
    padding: 2px 6px;
  }

  .date-cell {
    flex-direction: column;
    gap: 2px;
    align-items: flex-start;
  }

  .date-icon {
    display: none;
  }
}

/* 小屏移动端 (≤480px) */
@media (max-width: 480px) {
  .expense-tracking-view {
    padding: 8px;
  }

  .page-title {
    font-size: 22px;
  }

  .add-expense-btn {
    padding: 12px 16px;
    font-size: 14px;
  }

  .stat-content {
    padding: 16px;
    flex-direction: column;
    text-align: center;
    gap: 12px;
  }

  .stat-icon {
    width: 40px;
    height: 40px;
    font-size: 20px;
    margin: 0 auto;
  }

  .stat-value {
    font-size: 18px;
  }

  .stat-label {
    font-size: 13px;
  }

  .quick-amounts-grid {
    grid-template-columns: repeat(2, 1fr);
    gap: 6px;
  }

  .quick-categories-grid {
    grid-template-columns: repeat(2, 1fr);
    gap: 6px;
  }

  .quick-amount-btn,
  .quick-category-btn {
    padding: 10px 8px;
    font-size: 12px;
    min-height: 40px;
  }

  .expense-chart {
    height: 250px;
  }

  .chart-title {
    font-size: 16px;
  }

  .period-title {
    font-size: 12px;
    padding: 2px 8px;
  }

  /* 极小屏幕表格优化 */
  .expense-records-section :deep(.el-table) {
    font-size: 12px;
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

  .column-header {
    flex-direction: column;
    gap: 4px;
  }

  .sort-buttons {
    margin-left: 0;
  }

  .action-buttons {
    flex-direction: column;
    gap: 4px;
  }

  /* 小屏幕多图片上传优化 */
  .uploaded-images {
    grid-template-columns: 1fr;
    gap: 10px;
  }

  .uploaded-image-item {
    min-height: 120px;
    padding: 8px;
    flex-direction: row;
    text-align: left;
  }

  .uploaded-preview-image {
    width: 60px;
    height: 60px;
  }

  .image-info {
    flex: 1;
    text-align: left;
    margin-left: 12px;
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

/* Element Plus Tooltip 自定义样式 */
:deep(.image-preview-tooltip) {
  max-width: 300px !important;
  padding: 12px !important;
}

.tooltip-image-preview {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.tooltip-content {
  background: white;
  border-radius: 12px;
  box-shadow: 0 8px 32px rgba(0, 0, 0, 0.15);
  padding: 16px;
  border: 1px solid #e4e7ed;
  backdrop-filter: blur(10px);
}

.tooltip-image-preview {
  display: flex;
  justify-content: center;
  align-items: center;
}



.tooltip-preview-image {
  width: 150px;
  height: 150px;
  object-fit: cover;
  border-radius: 8px;
  border: 2px solid #f0f0f0;
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.1);
}

.tooltip-preview-image:hover {
  transform: scale(1.05);
}

/* 图片预览相关样式 */
.clickable-image {
  cursor: pointer;
  transition: all 0.3s ease;
}

.clickable-image:hover {
  transform: scale(1.05);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
}

.uploaded-preview-image.clickable-image {
  border-radius: 8px;
}

/* 确保vue3-photo-preview在对话框之上 */
:deep(.PhotoSlider) {
  z-index: 3000 !important; /* 高于Element Plus对话框的z-index */
}

:deep(.photo-slider) {
  z-index: 3000 !important;
}

/* 确保所有可能的vue3-photo-preview相关类都有足够高的z-index */
:deep(.PhotoView) {
  z-index: 3000 !important;
}

:deep(.PhotoView-Slider) {
  z-index: 3000 !important;
}

:deep(.PhotoView-PhotoWrap) {
  z-index: 3000 !important;
}

/* 全局确保vue3-photo-preview组件在最顶层 */
:global(.PhotoView-Portal) {
  z-index: 3000 !important;
}

/* 图片网格布局优化 */
.uploaded-images-grid {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(140px, 1fr));
  gap: 16px;
  margin-bottom: 16px;
  max-width: 100%;
}

/* 响应式网格布局 */
@media (max-width: 768px) {
  .uploaded-images-grid {
    grid-template-columns: repeat(auto-fit, minmax(120px, 1fr));
    gap: 12px;
  }
}

.uploaded-image-item {
  position: relative;
  background: #f8f9fa;
  border-radius: 12px;
  overflow: hidden;
  border: 2px solid #e9ecef;
  transition: all 0.3s ease;
  aspect-ratio: 1;
}

.uploaded-image-item:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 24px rgba(0, 0, 0, 0.12);
  border-color: #409EFF;
}

.image-container {
  position: relative;
  width: 100%;
  height: 100%;
  display: flex;
  align-items: center;
  justify-content: center;
}

.uploaded-preview-image {
  width: 100%;
  height: 100%;
  object-fit: cover;
  display: block;
  border-radius: 10px;
}

.image-overlay {
  position: absolute;
  top: 4px;
  right: 4px;
  opacity: 0;
  transition: opacity 0.3s ease;
}

.uploaded-image-item:hover .image-overlay {
  opacity: 1;
}

.remove-image-btn {
  background: rgba(255, 255, 255, 0.9) !important;
  border: none !important;
  box-shadow: 0 2px 4px rgba(0, 0, 0, 0.1);
}

/* 加载状态覆盖层 */
.image-loading-overlay {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(255, 255, 255, 0.9);
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  z-index: 10;
}

.loading-text {
  margin-top: 8px;
  font-size: 12px;
  color: #409EFF;
}

.image-info {
  position: absolute;
  bottom: 0;
  left: 0;
  right: 0;
  background: linear-gradient(transparent, rgba(0, 0, 0, 0.7));
  padding: 12px 8px 8px;
  text-align: center;
  opacity: 0;
  transition: opacity 0.3s ease;
}

.uploaded-image-item:hover .image-info {
  opacity: 1;
}

.image-name {
  font-size: 11px;
  color: white;
  display: block;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
  margin-bottom: 2px;
}

.image-size {
  font-size: 10px;
  color: rgba(255, 255, 255, 0.8);
  display: block;
}

/* 上传区域样式 */
.upload-area {
  margin-top: 12px;
}

.upload-placeholder {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  min-height: 120px;
  border: 2px dashed #dcdfe6;
  border-radius: 12px;
  background: #fafbfc;
  cursor: pointer;
  transition: all 0.3s ease;
  padding: 16px;
}

.upload-placeholder:hover:not(.disabled) {
  border-color: #409EFF;
  background: #f0f9ff;
  transform: translateY(-1px);
}

.upload-placeholder.disabled {
  cursor: not-allowed;
  opacity: 0.6;
  background: #f5f5f5;
}

.upload-icon {
  font-size: 28px;
  color: #8c939d;
  margin-bottom: 8px;
  transition: all 0.3s ease;
}

.upload-placeholder:hover:not(.disabled) .upload-icon {
  color: #409EFF;
  transform: scale(1.1);
}

.upload-text {
  font-size: 14px;
  color: #606266;
  font-weight: 500;
  margin-bottom: 4px;
}

.upload-hint {
  font-size: 12px;
  color: #909399;
}

/* 上传限制提示 */
.upload-limit-tip {
  display: flex;
  align-items: center;
  gap: 6px;
  margin-top: 8px;
  padding: 8px 12px;
  background: #fff3cd;
  border: 1px solid #ffeaa7;
  border-radius: 6px;
  font-size: 12px;
  color: #856404;
}

/* 统一图片上传样式 */
.unified-image-upload {
  display: flex;
  flex-direction: column;
  gap: 12px;
  width: 100%;
  overflow: hidden; /* 防止溢出 */
  padding: 0; /* 确保没有额外的内边距 */
  margin: 0; /* 确保没有额外的外边距 */
}

.unified-images-grid {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  gap: 12px;
  margin-bottom: 8px;
  width: 100%;
  max-width: 450px; /* 增加最大宽度以适应对话框 */
  box-sizing: border-box;
  grid-auto-rows: minmax(140px, auto); /* 确保行高一致 */
}

.unified-image-slot {
  display: flex;
  flex-direction: column;
  gap: 8px;
  width: 100%;
  min-width: 0; /* 防止flex子项溢出 */
  max-width: 140px; /* 限制最大宽度 */
  box-sizing: border-box;
}

.unified-image-container {
  position: relative !important;
  width: 100% !important;
  height: 120px !important; /* 固定高度 */
  min-height: 120px !important; /* 最小高度 */
  max-height: 120px !important; /* 最大高度 */
  aspect-ratio: 1 !important;
  border-radius: 8px;
  overflow: hidden;
  border: 2px solid #e4e7ed;
  transition: all 0.3s ease;
  background: #fafbfc;
  flex-shrink: 0 !important; /* 防止收缩 */
  box-sizing: border-box !important;
}

.unified-image-container:hover {
  border-color: #409EFF;
  box-shadow: 0 6px 16px rgba(64, 158, 255, 0.2);
}

.unified-image-container:hover .unified-preview-image {
  transform: scale(1.05); /* 图片轻微放大而不是容器移动 */
}

.unified-preview-image {
  width: 100%;
  height: 100%;
  object-fit: contain; /* 改回 contain 避免裁切 */
  cursor: pointer;
  background: #f8f9fa;
  display: block; /* 确保图片正确显示 */
  transition: transform 0.3s ease; /* 添加平滑过渡 */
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
  flex-shrink: 0; /* 防止收缩 */
}

.unified-image-name {
  flex: 1;
  font-size: 12px;
  color: #606266;
  line-height: 1.2;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  min-width: 0; /* 允许文本收缩 */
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
  height: 120px !important; /* 固定高度，与图片容器一致 */
  min-height: 120px !important; /* 最小高度 */
  max-height: 120px !important; /* 最大高度 */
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
  flex-shrink: 0 !important; /* 防止收缩 */
  box-sizing: border-box !important; /* 确保边框包含在尺寸内 */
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
  flex-shrink: 0; /* 防止收缩 */
}

.unified-upload-hint {
  font-size: 10px;
  color: #909399;
  text-align: center;
  line-height: 1.2;
}

.unified-upload-tips {
  font-size: 12px;
  color: #909399;
  text-align: center;
  line-height: 1.4;
  margin-top: 4px;
}

/* 对话框标题居中 */
:deep(.el-dialog__header) {
  text-align: center;
  background: linear-gradient(135deg, #f8f9ff 0%, #f0f2ff 100%);
  padding: 20px 24px;
  border-radius: 12px 12px 0 0;
}

:deep(.el-dialog__title) {
  font-weight: 600;
  color: #303133;
  font-size: 16px;
}

:deep(.el-dialog) {
  border-radius: 12px;
  overflow: hidden;
}

/* 响应式优化 */
@media (max-width: 480px) {
  .unified-images-grid {
    grid-template-columns: repeat(2, 1fr) !important;
    gap: 10px !important;
    max-width: 300px !important; /* 移动端减小最大宽度 */
  }

  .unified-image-container,
  .empty-slot .unified-upload-container {
    height: 100px !important; /* 移动端减小高度 */
    min-height: 100px !important;
    max-height: 100px !important;
  }

  .unified-upload-icon {
    font-size: 20px;
  }

  .unified-upload-text {
    font-size: 11px;
  }

  .unified-image-name {
    font-size: 11px;
  }

  .unified-delete-btn {
    width: 20px;
    height: 20px;
    min-height: 20px;
  }

  /* 移动端对话框宽度 */
  :deep(.el-dialog) {
    width: 95% !important;
    margin: 0 auto;
  }
}

/* 上传提示/进度条容器 */
.upload-tips-container {
  min-height: 48px;
  display: flex;
  align-items: center;
  justify-content: center;
  margin: 12px 0;
}

/* 上传进度条样式 */
.upload-progress-wrapper {
  width: 100%;
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.progress-info {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  color: #606266;
  font-size: 14px;
}

.progress-icon {
  font-size: 16px;
  color: #409EFF;

  &.rotating {
    animation: rotate 2s linear infinite;
  }
}

.progress-text {
  font-weight: 500;
}

/* AI分析相关样式 */
.ai-analysis-btn {
  background: linear-gradient(135deg, #E6A23C, #F56C6C);
  border: none;
  border-radius: 12px;
  padding: 12px 20px;
  font-size: 16px;
  font-weight: 500;
  transition: all 0.3s ease;
  box-shadow: 0 4px 12px rgba(230, 162, 60, 0.3);
  margin-right: 12px; /* 添加右边距 */
}

.ai-analysis-btn:hover {
  transform: translateY(-2px);
  box-shadow: 0 6px 16px rgba(230, 162, 60, 0.4);
}

/* 添加按钮样式 */
.add-btn {
  background: linear-gradient(135deg, #409EFF, #67C23A);
  border: none;
  border-radius: 12px;
  padding: 12px 24px;
  font-size: 16px;
  font-weight: 500;
  transition: all 0.3s ease;
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
}

.add-btn:hover {
  transform: translateY(-2px);
  box-shadow: 0 6px 16px rgba(64, 158, 255, 0.4);
}

.add-icon {
  margin-right: 8px;
}

.btn-text {
  font-weight: 500;
}

/* AI配置面板覆盖层 */
.ai-config-overlay {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(0, 0, 0, 0.5);
  display: flex;
  justify-content: center;
  align-items: center;
  z-index: 2000;
  backdrop-filter: blur(4px);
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
  width: 90%;
  max-width: 1000px;
  max-height: 90vh;
  overflow: hidden;
}

/* AI分析报告面板 */
.analysis-report-panel {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(0, 0, 0, 0.5);
  display: flex;
  justify-content: center;
  align-items: center;
  z-index: 2000;
  backdrop-filter: blur(4px);
  padding: 20px;
  overflow-y: auto;
}

.analysis-report-container {
  width: 90%;
  max-width: 1200px;
}

/* AI历史记录面板 */
.analysis-history-overlay {
  position: fixed;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: rgba(0, 0, 0, 0.5);
  display: flex;
  justify-content: center;
  align-items: center;
  z-index: 2000;
  backdrop-filter: blur(4px);
}

.analysis-history-container {
  width: 90%;
  max-width: 1000px;
  max-height: 90vh;
  overflow: hidden;
}

/* 面板动画 */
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
  transition: all 0.3s ease;
}

.panel-scale-enter-from,
.panel-scale-leave-to {
  opacity: 0;
  transform: scale(0.9) translateY(20px);
}

/* 移动端适配 */
@media (max-width: 768px) {
  .ai-config-container,
  .analysis-report-container,
  .analysis-history-container {
    width: 95%;
  }

  .analysis-report-panel {
    padding: 10px;
    align-items: center;
  }

  .ai-analysis-btn {
    padding: 10px 16px;
    font-size: 14px;
  }
}

.enhanced-progress-bar {
  :deep(.el-progress-bar__outer) {
    background-color: #f0f2f5;
    border-radius: 10px;
    height: 8px;
    box-shadow: inset 0 1px 3px rgba(0, 0, 0, 0.1);
  }

  :deep(.el-progress-bar__inner) {
    border-radius: 10px;
    background: linear-gradient(90deg, #409EFF 0%, #67C23A 100%);
    transition: width 0.4s cubic-bezier(0.4, 0, 0.2, 1);
    box-shadow: 0 2px 6px rgba(64, 158, 255, 0.3);
    position: relative;

    &::after {
      content: '';
      position: absolute;
      top: 0;
      left: 0;
      right: 0;
      bottom: 0;
      background: linear-gradient(90deg, transparent 0%, rgba(255, 255, 255, 0.3) 50%, transparent 100%);
      border-radius: 10px;
      animation: shimmer 2s infinite;
    }
  }
}

/* 过渡动画 */
.upload-transition-enter-active,
.upload-transition-leave-active {
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
}

.upload-transition-enter-from {
  opacity: 0;
  transform: translateY(-10px);
}

.upload-transition-leave-to {
  opacity: 0;
  transform: translateY(10px);
}

/* 动画关键帧 */
@keyframes shimmer {
  0% {
    transform: translateX(-100%);
  }
  100% {
    transform: translateX(100%);
  }
}

@keyframes rotate {
  from {
    transform: rotate(0deg);
  }
  to {
    transform: rotate(360deg);
  }
}
</style>