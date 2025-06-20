<template>
  <div class="photo-album-view">
    <div v-if="!currentPetId" class="no-pet-selected">
      <el-empty description="请先在左侧选择一个宠物以查看或上传照片"></el-empty>
    </div>
    <div v-else>
      <!-- 页面标题和操作按钮 -->
      <div class="page-header">
        <div class="header-content">
          <h2 class="page-title">相册管理</h2>
          <div class="header-actions">
            <el-button
              class="add-photo-btn"
              type="primary"
              size="large"
              @click="openUploadDialog"
            >
              <el-icon class="add-icon"><Plus /></el-icon>
              <span class="btn-text">上传照片</span>
            </el-button>
          </div>
        </div>
      </div>

      <!-- 统计卡片面板 -->
      <div v-if="photos.length > 0" class="stats-section">
        <div class="stats-grid">
          <el-card class="stat-card total-photos" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Picture /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">总照片数</div>
                <div class="stat-value">{{ photos.length }}</div>
                <div class="stat-date">全部照片</div>
              </div>
            </div>
          </el-card>

          <el-card class="stat-card month-photos" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Calendar /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">本月新增</div>
                <div class="stat-value">{{ monthlyPhotos }}</div>
                <div class="stat-date">{{ currentMonthDisplay }}</div>
              </div>
            </div>
          </el-card>

          <el-card class="stat-card favorite-photos" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Star /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">收藏照片</div>
                <div class="stat-value">{{ favoritePhotos }}</div>
                <div class="stat-date">精选收藏</div>
              </div>
            </div>
          </el-card>

          <el-card class="stat-card recent-activity" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Clock /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">最新上传</div>
                <div class="stat-value">{{ recentActivity }}</div>
                <div class="stat-date">{{ latestPhotoDate }}</div>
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
                <div class="filter-header">
                  <div class="filter-header-left">
                    <span class="filter-label">照片分类：</span>
                  </div>

                  <!-- 视图切换和批量操作按钮 -->
                  <div class="filter-header-right">
                    <!-- 批量操作按钮 -->
                    <div v-if="selectedPhotos.length > 0" class="batch-actions-header">
                      <span class="selected-info">已选中 {{ selectedPhotos.length }} 张</span>
                      <div class="batch-actions-buttons">
                        <el-button
                          class="batch-btn favorite-batch-btn"
                          type="warning"
                          size="small"
                          @click="batchToggleFavorite"
                        >
                          <el-icon><Star /></el-icon>
                          {{ isBatchFavorited ? '取消收藏' : '收藏' }}
                        </el-button>
                        <el-button
                          class="batch-btn delete-batch-btn"
                          type="danger"
                          size="small"
                          @click="batchDeletePhotos"
                        >
                          <el-icon><Delete /></el-icon>
                          删除
                        </el-button>
                        <el-button
                          class="batch-btn clear-selection-btn"
                          type="info"
                          size="small"
                          @click="clearSelection"
                        >
                          <el-icon><Close /></el-icon>
                          取消选择
                        </el-button>
                      </div>
                    </div>

                    <!-- 视图切换按钮 -->
                    <el-button-group class="view-toggle">
                      <el-button
                        :type="viewMode === 'grid' ? 'primary' : 'default'"
                        @click="handleViewModeChange('grid')"
                        size="small"
                        class="view-btn"
                      >网格</el-button>
                      <el-button
                        :type="viewMode === 'timeline' ? 'primary' : 'default'"
                        @click="handleViewModeChange('timeline')"
                        size="small"
                        class="view-btn"
                      >时间线</el-button>
                      <el-button
                        :type="viewMode === 'waterfall' ? 'primary' : 'default'"
                        @click="handleViewModeChange('waterfall')"
                        size="small"
                        class="view-btn"
                      >瀑布流</el-button>
                    </el-button-group>
                  </div>
                </div>
                <div class="categories-container">
                  <!-- 全部标签（不可拖拽） -->
                  <div
                    @click="handleCategoryFilter('')"
                    class="category-tag clickable-tag all-tag"
                    :class="{ 'is-active': selectedCategories.length === 0 }"
                  >
                    <div class="tag-content">
                      <span class="tag-text">全部</span>
                    </div>
                  </div>

                  <!-- 可拖拽的分类标签 -->
                  <draggable
                    v-model="photoCategories"
                    v-bind="dragOptions"
                    @start="onDragStart"
                    @end="onDragEnd"
                    item-key="id"
                    :key="photoCategories.length"
                    class="draggable-container"
                  >
                    <template #item="{ element: category }">
                      <div
                        @click="handleCategoryFilter(category.id)"
                        @contextmenu.prevent="showCategoryContextMenu($event, category)"
                        class="category-tag clickable-tag draggable-tag"
                        :class="{
                          'is-active': selectedCategories.includes(category.id),
                          'is-dragging': isDragging
                        }"
                        :style="selectedCategories.includes(category.id) ? {
                          background: `linear-gradient(135deg, ${category.color} 0%, ${adjustBrightness(category.color, 20)} 100%)`,
                          borderColor: 'rgba(255, 255, 255, 0.3)'
                        } : {
                          background: `linear-gradient(135deg, ${adjustBrightness(category.color, 80)} 0%, ${adjustBrightness(category.color, 90)} 100%)`,
                          color: category.color,
                          borderColor: adjustBrightness(category.color, 60)
                        }"
                      >
                        <div class="tag-content">
                          <span class="tag-text">{{ category.name }}</span>
                          <div class="tag-actions" v-show="!isDragging">
                            <el-icon
                              @click.stop="editCategory(category)"
                              class="edit-category-icon"
                            >
                              <Edit />
                            </el-icon>
                            <el-icon
                              @click.stop="deleteCategory(category.id)"
                              class="delete-category-icon"
                            >
                              <Close />
                            </el-icon>
                          </div>
                        </div>
                      </div>
                    </template>
                  </draggable>

                  <!-- 收藏筛选标签 -->
                  <div
                    @click="toggleFavoriteFilter"
                    class="category-tag clickable-tag favorite-category-tag"
                    :class="{ 'is-active': selectedTags.includes('favorite') }"
                  >
                    <div class="tag-content">
                      <el-icon class="tag-icon"><Star /></el-icon>
                      <span class="tag-text">收藏</span>
                    </div>
                  </div>

                  <!-- 无标签筛选标签 -->
                  <div
                    @click="toggleUntaggedFilter"
                    class="category-tag clickable-tag untagged-category-tag"
                    :class="{ 'is-active': selectedTags.includes('untagged') }"
                  >
                    <div class="tag-content">
                      <el-icon class="tag-icon"><Document /></el-icon>
                      <span class="tag-text">无标签</span>
                    </div>
                  </div>

                  <!-- 添加按钮（不可拖拽） -->
                  <div
                    @click="showAddCategoryDialog = true"
                    class="add-category-tag"
                    title="添加新分类"
                  >
                    <el-icon class="add-icon">
                      <Plus />
                    </el-icon>
                  </div>
                </div>
              </div>


            </div>
          </div>
        </el-card>
      </div>

      <!-- 照片展示区域 -->
      <div class="photos-section">

        <!-- 视图切换动画容器 -->
        <transition name="view-fade" mode="out-in">
          <!-- 瀑布流视图 -->
          <div v-if="viewMode === 'waterfall'" key="waterfall" class="waterfall-view">
            <PhotoProvider
              v-if="filteredPhotos.length > 0"
            >
              <div
                class="photos-masonry photos-container"
                @mousedown="startSelection"
                @mousemove="updateSelection"
                @mouseup="endSelection"
                @mouseleave="endSelection"
              >
                <!-- 框选选择框 -->
                <div class="selection-box" :style="getSelectionBoxStyle('waterfall')"></div>

                <div
                  v-for="photo in filteredPhotos"
                  :key="photo.id"
                  class="unified-photo-card waterfall-variant"
                  :class="{ 'selected': selectedPhotos.some(p => p.id === photo.id) }"
                  :data-photo-id="photo.id"
                  @touchstart.passive="handleTouchStart($event, photo)"
                >
                  <!-- 图片容器 -->
                  <div class="photo-container">
                    <PhotoConsumer
                      :intro="getPhotoIntro(photo)"
                      :src="photo.url"
                    >
                      <img
                        :src="photo.url"
                        :alt="photo.name || '无标题'"
                        class="photo-image"
                        loading="lazy"
                        @error="handleImageError"
                      />
                    </PhotoConsumer>

                    <!-- 悬浮遮罩层 -->
                    <div class="photo-overlay">
                      <!-- 顶部操作区 -->
                      <div class="overlay-top">
                        <div class="photo-checkbox" @click.stop="togglePhotoSelection(photo)">
                          <el-checkbox
                            :model-value="selectedPhotos.some(p => p.id === photo.id)"
                          />
                        </div>

                        <div class="photo-favorite" @click.stop="toggleFavorite(photo)">
                          <el-icon :class="{ 'is-favorite': photo.is_favorite }">
                            <StarFilled v-if="photo.is_favorite" />
                            <Star v-else />
                          </el-icon>
                        </div>
                      </div>

                      <!-- 底部信息区 -->
                      <div class="overlay-bottom">
                        <div class="photo-info">
                          <div class="photo-title">{{ photo.name || '无标题' }}</div>
                          <div v-if="photo.caption" class="photo-caption">{{ photo.caption }}</div>

                          <!-- 分类标签 -->
                          <div v-if="photo.tags && photo.tags.length > 0" class="photo-tags">
                            <el-tag
                              v-for="tag in photo.tags.slice(0, 2)"
                              :key="tag.id"
                              size="small"
                              :color="tag.color"
                              effect="light"
                              class="photo-tag"
                            >
                              {{ tag.name }}
                            </el-tag>
                            <el-tag
                              v-if="photo.tags.length > 2"
                              size="small"
                              type="info"
                              effect="plain"
                              class="photo-tag-more"
                              :title="photo.tags.slice(2).map(t => t.name).join(', ')"
                            >
                              +{{ photo.tags.length - 2 }}
                            </el-tag>
                          </div>
                        </div>

                        <!-- 操作按钮 -->
                        <div class="photo-actions">
                          <el-button size="small" type="primary" @click.stop="editPhoto(photo)">
                            <el-icon><Edit /></el-icon>
                          </el-button>
                          <el-button size="small" type="danger" @click.stop="deletePhoto(photo)">
                            <el-icon><Delete /></el-icon>
                          </el-button>
                        </div>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </PhotoProvider>
            <div v-else class="empty-state">
              <div class="empty-content">
                <div class="empty-icon">📸</div>
                <h3 class="empty-title">暂无照片</h3>
                <p class="empty-description">
                  {{ selectedCategories.length > 0 || selectedTags.length > 0 ? '当前筛选条件下暂无照片' : '还没有上传任何照片，快来记录美好时光吧！' }}
                </p>
                <el-button
                  type="primary"
                  @click="openUploadDialog"
                  class="empty-action-btn"
                >
                  <el-icon><Plus /></el-icon>
                  上传第一张照片
                </el-button>
              </div>
            </div>
          </div>

          <!-- 传统网格视图 -->
          <div v-else-if="viewMode === 'grid'" key="grid" class="grid-view">
            <PhotoProvider
              v-if="filteredPhotos.length > 0"
            >
              <div
                class="photos-grid photos-container"
                @mousedown="startSelection"
                @mousemove="updateSelection"
                @mouseup="endSelection"
                @mouseleave="endSelection"
              >
                <!-- 框选选择框 -->
                <div class="selection-box" :style="getSelectionBoxStyle('grid')"></div>

                <div
                  v-for="photo in filteredPhotos"
                  :key="photo.id"
                  class="unified-photo-card"
                  :class="{ 'selected': selectedPhotos.some(p => p.id === photo.id) }"
                  :data-photo-id="photo.id"
                  @touchstart.passive="handleTouchStart($event, photo)"
                >
                  <!-- 图片容器 -->
                  <div class="photo-container">
                    <PhotoConsumer
                      :src="photo.url"
                      :intro="getPhotoIntro(photo)"
                    >
                      <el-image
                        :src="photo.url"
                        class="photo-image"
                        fit="cover"
                      >
                        <template #error>
                          <div class="image-error">
                            <el-icon><Picture /></el-icon>
                            <span>加载失败</span>
                          </div>
                        </template>
                      </el-image>
                    </PhotoConsumer>

                    <!-- 悬浮遮罩层 -->
                    <div class="photo-overlay">
                      <!-- 顶部操作区 -->
                      <div class="overlay-top">
                        <div class="photo-checkbox" @click.stop="togglePhotoSelection(photo)">
                          <el-checkbox
                            :model-value="selectedPhotos.some(p => p.id === photo.id)"
                          />
                        </div>
                        <div class="photo-favorite" @click.stop="toggleFavorite(photo)">
                          <el-icon :class="{ 'is-favorite': photo.is_favorite }">
                            <StarFilled v-if="photo.is_favorite" />
                            <Star v-else />
                          </el-icon>
                        </div>
                      </div>

                      <!-- 底部信息区 -->
                      <div class="overlay-bottom">
                        <div class="photo-info">
                          <div class="photo-title">{{ photo.name || '无标题' }}</div>
                          <div v-if="photo.caption" class="photo-caption">{{ photo.caption }}</div>

                          <!-- 分类标签 -->
                          <div v-if="photo.tags && photo.tags.length > 0" class="photo-tags">
                            <el-tag
                              v-for="tag in photo.tags.slice(0, 2)"
                              :key="tag.id"
                              size="small"
                              :color="tag.color"
                              effect="light"
                              class="photo-tag"
                            >
                              {{ tag.name }}
                            </el-tag>
                            <el-tag
                              v-if="photo.tags.length > 2"
                              size="small"
                              type="info"
                              effect="plain"
                              class="photo-tag-more"
                              :title="photo.tags.slice(2).map(t => t.name).join(', ')"
                            >
                              +{{ photo.tags.length - 2 }}
                            </el-tag>
                          </div>
                        </div>

                        <!-- 操作按钮 -->
                        <div class="photo-actions">
                          <el-button size="small" type="primary" @click.stop="editPhoto(photo)">
                            <el-icon><Edit /></el-icon>
                          </el-button>
                          <el-button size="small" type="danger" @click.stop="deletePhoto(photo)">
                            <el-icon><Delete /></el-icon>
                          </el-button>
                        </div>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </PhotoProvider>
            <div v-else class="empty-state">
              <div class="empty-content">
                <div class="empty-icon">📸</div>
                <h3 class="empty-title">暂无照片</h3>
                <p class="empty-description">
                  {{ selectedCategories.length > 0 || selectedTags.length > 0 ? '当前筛选条件下暂无照片' : '还没有上传任何照片，快来记录美好时光吧！' }}
                </p>
                <el-button
                  type="primary"
                  @click="openUploadDialog"
                  class="empty-action-btn"
                >
                  <el-icon><Plus /></el-icon>
                  上传第一张照片
                </el-button>
              </div>
            </div>
          </div>

          <!-- 时间线视图 -->
          <div v-else-if="viewMode === 'timeline'" key="timeline" class="timeline-view">
            <PhotoProvider
              v-if="filteredPhotos.length > 0"
            >
              <el-timeline class="photo-timeline">
                <el-timeline-item
                  v-for="(group, date, groupIndex) in timelineGroups"
                  :key="date"
                  :timestamp="formatFriendlyDate(date)"
                  placement="top"
                  size="large"
                  type="primary"
                  :icon="Camera"
                  class="timeline-item"
                >
                  <!-- 时间节点标题 -->
                  <template #dot>
                    <div class="timeline-dot">
                      <el-icon class="timeline-icon">
                        <Camera />
                      </el-icon>
                    </div>
                  </template>

                  <!-- 日期统计信息 -->
                  <div class="timeline-header">
                    <h3 class="timeline-date-title">{{ formatFriendlyDate(date) }}</h3>
                    <div class="timeline-stats">
                      <el-tag type="info" size="small">
                        {{ group.length }} 张照片
                      </el-tag>
                      <el-tag v-if="getDayFavoriteCount(group) > 0" type="warning" size="small">
                        {{ getDayFavoriteCount(group) }} 张收藏
                      </el-tag>
                    </div>
                  </div>

                  <!-- 照片网格 -->
                  <div
                    class="timeline-photos-grid photos-container"
                    :data-timeline-group="groupIndex"
                    @mousedown="startSelection"
                    @mousemove="updateSelection"
                    @mouseup="endSelection"
                    @mouseleave="endSelection"
                  >
                    <!-- 框选选择框 -->
                    <div class="selection-box" :style="getSelectionBoxStyle(`timeline-${groupIndex}`)"></div>

                    <div
                      v-for="photo in group"
                      :key="photo.id"
                      class="unified-photo-card timeline-variant"
                      :class="{ 'selected': selectedPhotos.some(p => p.id === photo.id) }"
                      :data-photo-id="photo.id"
                      @touchstart.passive="handleTouchStart($event, photo)"
                    >
                      <!-- 图片容器 -->
                      <div class="photo-container">
                        <PhotoConsumer
                          :intro="getPhotoIntro(photo)"
                          :src="photo.url"
                        >
                          <el-image
                            :src="photo.url"
                            :alt="photo.name || '无标题'"
                            class="photo-image"
                            fit="cover"
                          >
                            <template #error>
                              <div class="image-error">
                                <el-icon><Picture /></el-icon>
                                <span>加载失败</span>
                              </div>
                            </template>
                          </el-image>
                        </PhotoConsumer>

                        <!-- 悬浮遮罩层 -->
                        <div class="photo-overlay">
                          <!-- 顶部操作区 -->
                          <div class="overlay-top">
                            <div class="photo-checkbox" @click.stop="togglePhotoSelection(photo)">
                              <el-checkbox
                                :model-value="selectedPhotos.some(p => p.id === photo.id)"
                              />
                            </div>
                            <div class="photo-favorite" @click.stop="toggleFavorite(photo)">
                              <el-icon :class="{ 'is-favorite': photo.is_favorite }">
                                <StarFilled v-if="photo.is_favorite" />
                                <Star v-else />
                              </el-icon>
                            </div>
                          </div>

                          <!-- 底部信息区 -->
                          <div class="overlay-bottom">
                            <div class="photo-info">
                              <div class="photo-title">{{ photo.name || '无标题' }}</div>
                              <div class="photo-time">{{ formatTime(photo.created_at) }}</div>
                              <div v-if="photo.caption" class="photo-caption">{{ photo.caption }}</div>

                              <!-- 分类标签 -->
                              <div v-if="photo.tags && photo.tags.length > 0" class="photo-tags">
                                <el-tag
                                  v-for="tag in photo.tags.slice(0, 2)"
                                  :key="tag.id"
                                  size="small"
                                  :color="tag.color"
                                  effect="light"
                                  class="photo-tag"
                                >
                                  {{ tag.name }}
                                </el-tag>
                                <el-tag
                                  v-if="photo.tags.length > 2"
                                  size="small"
                                  type="info"
                                  effect="plain"
                                  class="photo-tag-more"
                                  :title="photo.tags.slice(2).map(t => t.name).join(', ')"
                                >
                                  +{{ photo.tags.length - 2 }}
                                </el-tag>
                              </div>
                            </div>

                            <!-- 操作按钮 -->
                            <div class="photo-actions">
                              <el-button size="small" type="primary" @click.stop="editPhoto(photo)">
                                <el-icon><Edit /></el-icon>
                              </el-button>
                              <el-button size="small" type="danger" @click.stop="deletePhoto(photo)">
                                <el-icon><Delete /></el-icon>
                              </el-button>
                            </div>
                          </div>
                        </div>
                      </div>
                    </div>
                  </div>
                </el-timeline-item>
              </el-timeline>
            </PhotoProvider>
            <div v-else class="empty-state">
              <div class="empty-content">
                <div class="empty-icon">📸</div>
                <h3 class="empty-title">暂无照片</h3>
                <p class="empty-description">
                  {{ selectedCategories.length > 0 || selectedTags.length > 0 ? '当前筛选条件下暂无照片' : '还没有上传任何照片，快来记录美好时光吧！' }}
                </p>
                <el-button
                  type="primary"
                  @click="openUploadDialog"
                  class="empty-action-btn"
                >
                  <el-icon><Plus /></el-icon>
                  上传第一张照片
                </el-button>
              </div>
            </div>
          </div>
        </transition>
      </div>

      <!-- 上传照片对话框 -->
      <el-dialog v-model="showUploadDialog" title="上传照片" width="500px">
        <el-form :model="newPhoto" label-width="80px">
          <el-form-item label="选择照片">
            <el-upload
              ref="uploadRef"
              :auto-upload="false"
              :on-change="handleFileChange"
              :file-list="newPhoto.fileList"
              accept="image/*"
              multiple
              :limit="10"
              list-type="picture-card"
            >
              <el-icon><Plus /></el-icon>
            </el-upload>
          </el-form-item>
          <el-form-item label="照片描述">
            <el-input v-model="newPhoto.caption" placeholder="为照片添加描述（可选）" type="textarea" :rows="3" />
          </el-form-item>
          <el-form-item label="照片分类">
            <div class="tag-selector">
              <el-select
                v-model="newPhoto.tags"
                placeholder="选择分类（可多选）"
                style="width: 100%;"
                multiple
                collapse-tags
                collapse-tags-tooltip
                clearable
                :max-collapse-tags="2"
              >
                <el-option
                  v-for="category in photoCategories"
                  :key="category.id"
                  :label="category.name"
                  :value="category.id"
                >
                  <div class="category-option">
                    <span
                      class="category-color-dot"
                      :style="{ backgroundColor: category.color }"
                    ></span>
                    <span>{{ category.name }}</span>
                  </div>
                </el-option>
              </el-select>
            </div>
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showUploadDialog = false">取消</el-button>
            <el-button type="primary" @click="uploadPhotos">上传</el-button>
          </span>
        </template>
      </el-dialog>

      <!-- 添加/编辑分类对话框 -->
      <el-dialog
        v-model="showAddCategoryDialog"
        :title="currentCategory.id ? '编辑分类' : '添加分类'"
        width="400px"
      >
        <el-form :model="currentCategory" label-width="80px">
          <el-form-item label="分类名称" required>
            <el-input
              v-model="currentCategory.name"
              placeholder="请输入分类名称"
              maxlength="20"
              show-word-limit
            />
          </el-form-item>
          <el-form-item label="分类颜色" required>
            <el-color-picker
              v-model="currentCategory.color"
              :predefine="predefinedColors"
              show-alpha
            />
          </el-form-item>
          <el-form-item label="分类描述">
            <el-input
              v-model="currentCategory.description"
              placeholder="请输入分类描述（可选）"
              type="textarea"
              :rows="2"
            />
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showAddCategoryDialog = false">取消</el-button>
            <el-button type="primary" @click="saveCategory">保存</el-button>
          </span>
        </template>
      </el-dialog>

      <!-- 编辑照片对话框 -->
      <el-dialog
        v-model="showEditPhotoDialog"
        title="编辑照片信息"
        width="500px"
      >
        <el-form :model="editingPhoto" label-width="80px">
          <el-form-item label="照片名称">
            <el-input
              v-model="editingPhoto.name"
              placeholder="请输入照片名称"
              maxlength="50"
              show-word-limit
            />
          </el-form-item>
          <el-form-item label="照片描述">
            <el-input
              v-model="editingPhoto.caption"
              placeholder="请输入照片描述"
              type="textarea"
              :rows="3"
              maxlength="200"
              show-word-limit
            />
          </el-form-item>
          <el-form-item label="拍摄日期">
            <el-date-picker
              v-model="editingPhoto.taken_at"
              type="datetime"
              placeholder="选择拍摄日期"
              format="YYYY-MM-DD HH:mm:ss"
              value-format="YYYY-MM-DD HH:mm:ss"
              style="width: 100%;"
            />
          </el-form-item>
          <el-form-item label="照片分类">
            <div class="tag-selector">
              <el-select
                v-model="editingPhoto.tags"
                placeholder="选择分类（可多选）"
                style="width: 100%;"
                multiple
                collapse-tags
                collapse-tags-tooltip
                clearable
                :max-collapse-tags="2"
              >
                <el-option
                  v-for="category in photoCategories"
                  :key="category.id"
                  :label="category.name"
                  :value="category.id"
                >
                  <div class="category-option">
                    <span
                      class="category-color-dot"
                      :style="{ backgroundColor: category.color }"
                    ></span>
                    <span>{{ category.name }}</span>
                  </div>
                </el-option>
              </el-select>
            </div>
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showEditPhotoDialog = false">取消</el-button>
            <el-button type="primary" @click="savePhotoEdit">保存</el-button>
          </span>
        </template>
      </el-dialog>





      <!-- 右键菜单 -->
      <div
        v-if="showContextMenu"
        class="context-menu"
        :style="contextMenuStyle"
        @click.stop
      >
        <div class="context-menu-item" @click="editCategory(contextMenuCategory)">
          <el-icon><Edit /></el-icon>
          编辑
        </div>
        <div class="context-menu-item danger" @click="deleteCategory(contextMenuCategory.id)">
          <el-icon><Delete /></el-icon>
          删除
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, onUnmounted, inject, watch, computed, nextTick } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { Plus, Delete, Edit, Picture, Calendar, Star, StarFilled, Clock, Close, Document, Camera } from '@element-plus/icons-vue';
import draggable from 'vuedraggable';
import { LazyImg, Waterfall } from 'vue-waterfall-plugin-next';
import 'vue-waterfall-plugin-next/dist/style.css';
import { PhotoProvider, PhotoConsumer } from 'vue3-photo-preview';
import 'vue3-photo-preview/dist/index.css';

// 错误处理
const handlePhotoError = (error) => {
  console.warn('PhotoConsumer error:', error);
};

// 处理组件错误
const handleComponentError = (error, instance, info) => {
  console.warn('Component error:', error, info);
  return false; // 阻止错误传播
};

// 处理图片加载错误
const handleImageError = (event) => {
  console.warn('Image load error:', event.target.src);
  event.target.style.display = 'none';
};

const supabase = inject('supabase');

// 响应式数据
const photos = ref([]);
const photoCategories = ref([]);
const selectedPhotos = ref([]);
const selectedCategories = ref([]);
const viewMode = ref('grid'); // waterfall, grid, timeline
const showUploadDialog = ref(false);
const showAddCategoryDialog = ref(false);
const showEditPhotoDialog = ref(false);
const showContextMenu = ref(false);
const contextMenuStyle = ref({});
const contextMenuCategory = ref(null);
const isDragging = ref(false);

// 框选功能相关数据
const isSelecting = ref(false);
const selectionBox = ref({
  startX: 0,
  startY: 0,
  endX: 0,
  endY: 0,
  visible: false
});
const photoRefs = ref(new Map());

// 表单数据
const newPhoto = ref({
  fileList: [],
  caption: '',
  tags: []
});

const currentCategory = ref({
  id: null,
  name: '',
  color: '#409EFF',
  description: ''
});

const editingPhoto = ref({
  id: null,
  name: '',
  caption: '',
  taken_at: '',
  tags: []
});

// 拖拽配置
const dragOptions = {
  animation: 300,
  group: 'photo-categories',
  disabled: false,
  ghostClass: 'ghost'
};

// 预定义颜色
const predefinedColors = [
  '#409EFF', '#67C23A', '#E6A23C', '#F56C6C',
  '#909399', '#9C27B0', '#FF9800', '#4CAF50',
  '#2196F3', '#FF5722', '#795548', '#607D8B'
];

const currentPetId = ref(localStorage.getItem('currentPetId'));
const BUCKET_NAME = 'pet-media';

// 特殊标签相关数据（收藏、无标签等）
const selectedTags = ref([]);



// 计算属性
const filteredPhotos = computed(() => {
  let filtered = photos.value;

  // 按分类筛选 (OR逻辑 - 照片只要包含任一选中的分类即可显示)
  if (selectedCategories.value.length > 0) {
    filtered = filtered.filter(photo => {
      if (!photo.tags || photo.tags.length === 0) return false;
      const photoTagIds = photo.tags.map(tag => tag.id);
      return selectedCategories.value.some(categoryId => photoTagIds.includes(categoryId));
    });
  }

  // 特殊标签筛选 (AND逻辑)
  if (selectedTags.value.length > 0) {
    filtered = filtered.filter(photo => {
      return selectedTags.value.every(tagId => {
        if (tagId === 'favorite') {
          return photo.is_favorite;
        }
        if (tagId === 'untagged') {
          // 无标签：既没有标签也没有收藏
          return (!photo.tags || photo.tags.length === 0) && !photo.is_favorite;
        }
        // 其他特殊标签的处理逻辑可以在这里添加
        return false;
      });
    });
  }

  return filtered;
});

const monthlyPhotos = computed(() => {
  const currentMonth = new Date().getMonth();
  const currentYear = new Date().getFullYear();
  return photos.value.filter(photo => {
    const photoDate = new Date(photo.created_at);
    return photoDate.getMonth() === currentMonth && photoDate.getFullYear() === currentYear;
  }).length;
});

const favoritePhotos = computed(() => {
  return photos.value.filter(photo => photo.is_favorite).length;
});

const currentMonthDisplay = computed(() => {
  return new Date().toLocaleDateString('zh-CN', { year: 'numeric', month: 'long' });
});

const recentActivity = computed(() => {
  if (photos.value.length === 0) return '无照片';
  const latestPhoto = photos.value.reduce((latest, current) => {
    const latestDate = new Date(latest.created_at);
    const currentDate = new Date(current.created_at);
    return currentDate > latestDate ? current : latest;
  });
  return latestPhoto.name || '最新照片';
});



const latestPhotoDate = computed(() => {
  if (photos.value.length === 0) return '无记录';
  const latestPhoto = photos.value.reduce((latest, current) => {
    const latestDate = new Date(latest.created_at);
    const currentDate = new Date(current.created_at);
    return currentDate > latestDate ? current : latest;
  });
  return formatDate(latestPhoto.created_at);
});

const previewList = computed(() => {
  return filteredPhotos.value.map(photo => photo.url);
});

const isBatchFavorited = computed(() => {
  return selectedPhotos.value.length > 0 && selectedPhotos.value.every(photo => photo.is_favorite);
});

const timelineGroups = computed(() => {
  const groups = {};
  filteredPhotos.value.forEach(photo => {
    // 使用拍摄日期或上传日期进行分组
    const dateToUse = photo.taken_at || photo.created_at;
    const date = formatDateForGrouping(dateToUse);
    if (!groups[date]) {
      groups[date] = [];
    }
    groups[date].push(photo);
  });

  // 按日期排序（最新的在前）
  const sortedGroups = {};
  Object.keys(groups)
    .sort((a, b) => new Date(b) - new Date(a))
    .forEach(date => {
      // 每个日期内的照片按时间排序（最新的在前）
      sortedGroups[date] = groups[date].sort((a, b) => {
        const dateA = new Date(a.taken_at || a.created_at);
        const dateB = new Date(b.taken_at || b.created_at);
        return dateB - dateA;
      });
    });

  return sortedGroups;
});

// 瀑布流照片数据
const waterfallPhotos = computed(() => {
  return filteredPhotos.value.map(photo => ({
    id: photo.id,
    url: photo.url, // 这是 img-selector 指定的字段
    name: photo.name || '无标题',
    caption: photo.caption || '',
    created_at: photo.created_at,
    is_favorite: photo.is_favorite || false,
    category_id: photo.category_id,
    tags: photo.tags || [],
    // 保留原始数据
    ...photo
  }));
});

// 工具函数
const formatDate = (dateStr) => {
  if (!dateStr) return '';
  return new Date(dateStr).toLocaleDateString();
};

// 清理文件名，移除特殊字符和中文字符
const sanitizeFileName = (fileName) => {
  if (!fileName) return 'untitled.jpg';

  // 获取文件扩展名
  const lastDotIndex = fileName.lastIndexOf('.');
  const name = lastDotIndex > 0 ? fileName.substring(0, lastDotIndex) : fileName;
  const extension = lastDotIndex > 0 ? fileName.substring(lastDotIndex).toLowerCase() : '.jpg';

  // 清理文件名：只保留ASCII字母、数字、连字符和下划线
  let cleanName = name
    .replace(/[^a-zA-Z0-9\-_]/g, '_') // 只保留ASCII字母数字和安全字符
    .replace(/_{2,}/g, '_') // 多个连续下划线替换为单个
    .replace(/^_+|_+$/g, ''); // 移除开头和结尾的下划线

  // 限制长度并确保不为空
  cleanName = cleanName.substring(0, 30) || 'photo';

  // 确保扩展名是安全的，只保留常见的图片扩展名
  const allowedExtensions = ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp', '.tiff'];
  const safeExtension = allowedExtensions.includes(extension) ? extension : '.jpg';

  return cleanName + safeExtension;
};

const formatFullDateTime = (dateStr) => {
  if (!dateStr) return '';
  return new Date(dateStr).toLocaleString();
};

const formatTime = (dateStr) => {
  if (!dateStr) return '';
  return new Date(dateStr).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
};

// 用于分组的日期格式化（YYYY-MM-DD）
const formatDateForGrouping = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  return date.toISOString().split('T')[0];
};

// 友好的日期显示
const formatFriendlyDate = (dateStr) => {
  if (!dateStr) return '';

  const date = new Date(dateStr);
  const today = new Date();
  const yesterday = new Date(today);
  yesterday.setDate(yesterday.getDate() - 1);

  // 重置时间部分以便比较日期
  const dateOnly = new Date(date.getFullYear(), date.getMonth(), date.getDate());
  const todayOnly = new Date(today.getFullYear(), today.getMonth(), today.getDate());
  const yesterdayOnly = new Date(yesterday.getFullYear(), yesterday.getMonth(), yesterday.getDate());

  if (dateOnly.getTime() === todayOnly.getTime()) {
    return '今天';
  } else if (dateOnly.getTime() === yesterdayOnly.getTime()) {
    return '昨天';
  } else {
    // 显示为 "2025年6月19日"
    return date.toLocaleDateString('zh-CN', {
      year: 'numeric',
      month: 'long',
      day: 'numeric'
    });
  }
};

// 获取某天的收藏照片数量
const getDayFavoriteCount = (photos) => {
  return photos.filter(photo => photo.is_favorite).length;
};

const adjustBrightness = (color, percent) => {
  const hex = color.replace('#', '');
  const r = parseInt(hex.substr(0, 2), 16);
  const g = parseInt(hex.substr(2, 2), 16);
  const b = parseInt(hex.substr(4, 2), 16);

  const factor = percent / 100;
  const newR = Math.round(r + (255 - r) * factor);
  const newG = Math.round(g + (255 - g) * factor);
  const newB = Math.round(b + (255 - b) * factor);

  const toHex = (n) => {
    const hex = n.toString(16);
    return hex.length === 1 ? '0' + hex : hex;
  };

  return `#${toHex(newR)}${toHex(newG)}${toHex(newB)}`;
};

const getPhotoIndex = (photoId) => {
  return filteredPhotos.value.findIndex(photo => photo.id === photoId);
};

const getPhotoIntro = (photo) => {
  let intro = photo.name || '无标题';
  const description = photo.caption || photo.description;
  if (description) {
    intro += `\n\n${description}`;
  }
  if (photo.taken_at) {
    const takenDate = new Date(photo.taken_at).toLocaleString();
    intro += `\n\n拍摄时间: ${takenDate}`;
  }
  return intro;
};

// 图片预览功能
const previewPhoto = (photo) => {
  // 简单的图片预览，可以后续集成更复杂的预览组件
  window.open(photo.url, '_blank');
};

// 事件处理函数
const handleViewModeChange = (mode) => {
  viewMode.value = mode;
};

const handleCategoryFilter = (categoryId) => {
  if (categoryId === '') {
    // 点击"全部"标签，清除所有分类选择
    selectedCategories.value = [];
  } else {
    // 切换分类选择状态
    const index = selectedCategories.value.indexOf(categoryId);
    if (index > -1) {
      // 如果已选中，则取消选择
      selectedCategories.value.splice(index, 1);
    } else {
      // 如果未选中，则添加到选择列表
      selectedCategories.value.push(categoryId);
    }
  }

  // 清除特殊标签筛选，确保分类筛选和特殊标签筛选不会冲突
  selectedTags.value = [];
};

const selectPhoto = (photo) => {
  const index = selectedPhotos.value.findIndex(p => p.id === photo.id);
  if (index > -1) {
    selectedPhotos.value.splice(index, 1);
  } else {
    selectedPhotos.value.push(photo);
  }
};

const togglePhotoSelection = (photo) => {
  console.log('togglePhotoSelection called with photo:', photo.name || photo.id);
  selectPhoto(photo);
  console.log('Selected photos count:', selectedPhotos.value.length);
};



// 清空选择
const clearSelection = () => {
  console.log('Clearing selection');
  selectedPhotos.value = [];
};



// 键盘快捷键处理
const handleKeydown = (event) => {
  // Ctrl+A 全选
  if (event.ctrlKey && event.key === 'a') {
    event.preventDefault();
    selectedPhotos.value = [...filteredPhotos.value];
  }
  // Escape 取消选择
  else if (event.key === 'Escape') {
    clearSelection();
    endSelection();
  }
  // Delete 删除选中的照片
  else if (event.key === 'Delete' && selectedPhotos.value.length > 0) {
    batchDeletePhotos();
  }
};

// 框选功能
const currentContainer = ref(null);
const activeContainerId = ref(null); // 当前活动的容器ID
const selectionModifiers = ref({
  shift: false,
  ctrl: false
});

const startSelection = (event) => {
  // 只在容器的空白区域开始框选
  // 检查点击的是否是容器本身或者空白区域
  const isContainer = event.target.classList.contains('photos-container') ||
                     event.target.classList.contains('photos-masonry') ||
                     event.target.classList.contains('photos-grid') ||
                     event.target.classList.contains('timeline-photos-grid');

  if (!isContainer) {
    return;
  }

  // 记录键盘修饰键状态
  selectionModifiers.value = {
    shift: event.shiftKey,
    ctrl: event.ctrlKey || event.metaKey // Mac 上的 Cmd 键
  };

  isSelecting.value = true;
  currentContainer.value = event.currentTarget;

  // 为容器分配唯一ID并记录当前活动容器
  if (!event.currentTarget.dataset.containerId) {
    // 为时间线容器使用特殊的ID格式
    if (event.currentTarget.hasAttribute('data-timeline-group')) {
      const groupIndex = event.currentTarget.getAttribute('data-timeline-group');
      event.currentTarget.dataset.containerId = `timeline-${groupIndex}`;
    } else if (event.currentTarget.classList.contains('photos-masonry')) {
      event.currentTarget.dataset.containerId = 'waterfall';
    } else if (event.currentTarget.classList.contains('photos-grid')) {
      event.currentTarget.dataset.containerId = 'grid';
    } else {
      event.currentTarget.dataset.containerId = `container-${Date.now()}-${Math.random().toString(36).substr(2, 9)}`;
    }
  }
  activeContainerId.value = event.currentTarget.dataset.containerId;

  const rect = event.currentTarget.getBoundingClientRect();
  selectionBox.value = {
    startX: event.clientX - rect.left + event.currentTarget.scrollLeft,
    startY: event.clientY - rect.top + event.currentTarget.scrollTop,
    endX: event.clientX - rect.left + event.currentTarget.scrollLeft,
    endY: event.clientY - rect.top + event.currentTarget.scrollTop,
    visible: true
  };

  // 添加选择状态类
  event.currentTarget.classList.add('selecting');

  // 添加全局事件监听器
  document.addEventListener('mousemove', handleGlobalMouseMove);
  document.addEventListener('mouseup', handleGlobalMouseUp);

  // 阻止默认行为和事件冒泡
  event.preventDefault();
  event.stopPropagation();
};

const updateSelection = (event) => {
  if (!isSelecting.value) return;

  const rect = event.currentTarget.getBoundingClientRect();
  selectionBox.value.endX = event.clientX - rect.left + event.currentTarget.scrollLeft;
  selectionBox.value.endY = event.clientY - rect.top + event.currentTarget.scrollTop;

  // 实时更新选中的照片
  updateSelectedPhotosInBox();
};

// 全局鼠标移动处理
const handleGlobalMouseMove = (event) => {
  if (!isSelecting.value || !currentContainer.value) return;

  // 更新修饰键状态（用户可能在拖拽过程中按下或释放修饰键）
  selectionModifiers.value = {
    shift: event.shiftKey,
    ctrl: event.ctrlKey || event.metaKey
  };

  const rect = currentContainer.value.getBoundingClientRect();
  selectionBox.value.endX = event.clientX - rect.left + currentContainer.value.scrollLeft;
  selectionBox.value.endY = event.clientY - rect.top + currentContainer.value.scrollTop;

  // 实时更新选中的照片
  updateSelectedPhotosInBox();
};

// 全局鼠标释放处理
const handleGlobalMouseUp = (event) => {
  if (!isSelecting.value) return;

  endSelection();
};

const endSelection = (event) => {
  if (!isSelecting.value) return;

  isSelecting.value = false;
  selectionBox.value.visible = false;

  // 移除全局事件监听器
  document.removeEventListener('mousemove', handleGlobalMouseMove);
  document.removeEventListener('mouseup', handleGlobalMouseUp);

  // 移除选择状态类
  if (currentContainer.value) {
    currentContainer.value.classList.remove('selecting');
  } else {
    // 如果没有容器引用，查找并移除所有选择状态类
    document.querySelectorAll('.photos-container.selecting').forEach(container => {
      container.classList.remove('selecting');
    });
  }

  currentContainer.value = null;
  activeContainerId.value = null; // 清除活动容器ID
};

const updateSelectedPhotosInBox = () => {
  if (!selectionBox.value.visible || !currentContainer.value) return;

  const box = {
    left: Math.min(selectionBox.value.startX, selectionBox.value.endX),
    top: Math.min(selectionBox.value.startY, selectionBox.value.endY),
    right: Math.max(selectionBox.value.startX, selectionBox.value.endX),
    bottom: Math.max(selectionBox.value.startY, selectionBox.value.endY)
  };

  // 使用当前活动的容器
  const activeContainer = currentContainer.value;
  const photoElements = activeContainer.querySelectorAll('.unified-photo-card');
  const containerRect = activeContainer.getBoundingClientRect();

  // 找出框选区域内的照片
  const photosInBox = [];
  photoElements.forEach((element, index) => {
    const rect = element.getBoundingClientRect();
    const relativeRect = {
      left: rect.left - containerRect.left + activeContainer.scrollLeft,
      top: rect.top - containerRect.top + activeContainer.scrollTop,
      right: rect.right - containerRect.left + activeContainer.scrollLeft,
      bottom: rect.bottom - containerRect.top + activeContainer.scrollTop
    };

    // 检查照片是否与选择框相交
    const isIntersecting = !(
      relativeRect.right < box.left ||
      relativeRect.left > box.right ||
      relativeRect.bottom < box.top ||
      relativeRect.top > box.bottom
    );

    if (isIntersecting) {
      const photoId = element.getAttribute('data-photo-id');
      const photo = filteredPhotos.value.find(p => p.id.toString() === photoId);
      if (photo) {
        photosInBox.push(photo);
      }
    }
  });

  // 根据修饰键状态决定选择行为
  if (selectionModifiers.value.ctrl) {
    // Ctrl + 框选：减选模式 - 从当前选择中移除框选区域内的照片
    selectedPhotos.value = selectedPhotos.value.filter(photo =>
      !photosInBox.some(boxPhoto => boxPhoto.id === photo.id)
    );
  } else if (selectionModifiers.value.shift) {
    // Shift + 框选：加选模式 - 将框选区域内的照片添加到当前选择
    const newPhotos = photosInBox.filter(photo =>
      !selectedPhotos.value.some(selected => selected.id === photo.id)
    );
    selectedPhotos.value = [...selectedPhotos.value, ...newPhotos];
  } else {
    // 默认框选：替换模式 - 清空当前选择，仅选中框选区域内的照片
    selectedPhotos.value = [...photosInBox];
  }
};

// 计算选择框样式 - 支持多容器
const getSelectionBoxStyle = (containerId) => {
  // 只有当前活动容器才显示选择框
  if (!selectionBox.value.visible || !activeContainerId.value) {
    return { display: 'none' };
  }

  // 简化匹配逻辑：直接比较容器ID
  if (activeContainerId.value !== containerId) {
    return { display: 'none' };
  }

  const left = Math.min(selectionBox.value.startX, selectionBox.value.endX);
  const top = Math.min(selectionBox.value.startY, selectionBox.value.endY);
  const width = Math.abs(selectionBox.value.endX - selectionBox.value.startX);
  const height = Math.abs(selectionBox.value.endY - selectionBox.value.startY);

  return {
    position: 'absolute',
    left: `${left}px`,
    top: `${top}px`,
    width: `${width}px`,
    height: `${height}px`,
    border: '2px dashed #409EFF',
    backgroundColor: 'rgba(64, 158, 255, 0.1)',
    pointerEvents: 'none',
    zIndex: 1000
  };
};

// 触摸设备交互处理
const handleTouchStart = (event, photo) => {
  // 检测是否为触摸设备
  if ('ontouchstart' in window) {
    const card = event.currentTarget;
    card.classList.add('touch-active');

    // 设置定时器，3秒后自动隐藏遮罩
    setTimeout(() => {
      card.classList.remove('touch-active');
    }, 3000);
  }
};

const toggleFavorite = async (photo) => {
  try {
    const { error } = await supabase
      .from('photos')
      .update({ is_favorite: !photo.is_favorite })
      .eq('id', photo.id);

    if (error) throw error;

    photo.is_favorite = !photo.is_favorite;
    ElMessage.success(photo.is_favorite ? '已添加到收藏' : '已取消收藏');
  } catch (error) {
    console.error('更新收藏状态失败:', error);
    ElMessage.error('操作失败: ' + error.message);
  }
};

const batchToggleFavorite = async () => {
  if (selectedPhotos.value.length === 0) return;

  try {
    const newFavoriteState = !isBatchFavorited.value;
    const photoIds = selectedPhotos.value.map(photo => photo.id);

    const { error } = await supabase
      .from('photos')
      .update({ is_favorite: newFavoriteState })
      .in('id', photoIds);

    if (error) throw error;

    selectedPhotos.value.forEach(photo => {
      photo.is_favorite = newFavoriteState;
    });

    ElMessage.success(`已${newFavoriteState ? '添加到' : '取消'}收藏 ${selectedPhotos.value.length} 张照片`);
    selectedPhotos.value = [];
  } catch (error) {
    console.error('批量更新收藏状态失败:', error);
    ElMessage.error('操作失败: ' + error.message);
  }
};

const batchDeletePhotos = async () => {
  if (selectedPhotos.value.length === 0) {
    ElMessage.warning('请先选择要删除的照片');
    return;
  }

  try {
    await ElMessageBox.confirm(
      `确定要删除选中的 ${selectedPhotos.value.length} 张照片吗？此操作不可恢复。`,
      '批量删除确认',
      {
        confirmButtonText: '确定删除',
        cancelButtonText: '取消',
        type: 'warning',
      }
    );

    const photoIds = selectedPhotos.value.map(photo => photo.id);

    const { error } = await supabase
      .from('photos')
      .delete()
      .in('id', photoIds);

    if (error) throw error;

    ElMessage.success(`成功删除 ${selectedPhotos.value.length} 张照片`);
    selectedPhotos.value = [];
    fetchPhotos();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('批量删除照片失败:', error);
      ElMessage.error('批量删除照片失败: ' + error.message);
    }
  }
};

const deletePhoto = async (photo) => {
  try {
    await ElMessageBox.confirm(
      '确定要删除这张照片吗？此操作不可恢复。',
      '删除确认',
      {
        confirmButtonText: '确定删除',
        cancelButtonText: '取消',
        type: 'warning',
      }
    );

    const { error } = await supabase
      .from('photos')
      .delete()
      .eq('id', photo.id);

    if (error) throw error;

    ElMessage.success('照片删除成功');
    fetchPhotos();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除照片失败:', error);
      ElMessage.error('删除照片失败: ' + error.message);
    }
  }
};

const editPhoto = (photo) => {
  editingPhoto.value = {
    id: photo.id,
    name: photo.name || '',
    caption: photo.caption || photo.description || '',
    taken_at: photo.taken_at || photo.created_at,
    category_id: photo.category_id || '',
    tags: photo.tags ? photo.tags.map(tag => tag.id) : []
  };
  showEditPhotoDialog.value = true;
};

const savePhotoEdit = async () => {
  try {
    if (!editingPhoto.value.name.trim()) {
      ElMessage.warning('请输入照片名称');
      return;
    }

    const { error } = await supabase
      .from('photos')
      .update({
        name: editingPhoto.value.name.trim(),
        caption: editingPhoto.value.caption?.trim() || null,
        taken_at: editingPhoto.value.taken_at || null,
        updated_at: new Date().toISOString()
      })
      .eq('id', editingPhoto.value.id);

    if (error) throw error;

    // 更新分类关联
    const currentPhoto = photos.value.find(p => p.id === editingPhoto.value.id);
    const currentCategoryIds = currentPhoto?.tags?.map(tag => tag.id) || [];
    const newCategoryIds = editingPhoto.value.tags;

    // 找出需要添加和删除的分类
    const categoriesToAdd = newCategoryIds.filter(categoryId => !currentCategoryIds.includes(categoryId));
    const categoriesToRemove = currentCategoryIds.filter(categoryId => !newCategoryIds.includes(categoryId));

    // 删除不需要的分类关联
    if (categoriesToRemove.length > 0) {
      const { error: removeError } = await supabase
        .from('photo_category_relations')
        .delete()
        .eq('photo_id', editingPhoto.value.id)
        .in('category_id', categoriesToRemove);

      if (removeError) {
        console.error('删除分类关联失败:', removeError);
      }
    }

    // 添加新的分类关联
    if (categoriesToAdd.length > 0) {
      const categoryRelations = categoriesToAdd.map(categoryId => ({
        photo_id: editingPhoto.value.id,
        category_id: categoryId
      }));

      const { error: addError } = await supabase
        .from('photo_category_relations')
        .insert(categoryRelations);

      if (addError) {
        console.error('添加分类关联失败:', addError);
      }
    }

    // 重新获取照片数据以更新标签显示
    await fetchPhotos();

    showEditPhotoDialog.value = false;
    ElMessage.success('照片信息更新成功');
  } catch (error) {
    console.error('更新照片信息失败:', error);
    ElMessage.error('更新失败: ' + error.message);
  }
};

// 分类管理函数
const onDragStart = () => {
  isDragging.value = true;
};

const onDragEnd = async () => {
  isDragging.value = false;

  // 更新排序
  try {
    const updates = photoCategories.value.map((category, index) => ({
      id: category.id,
      sort_order: index
    }));

    for (const update of updates) {
      const { error } = await supabase
        .from('photo_categories')
        .update({ sort_order: update.sort_order })
        .eq('id', update.id);

      if (error) throw error;
    }

    ElMessage.success('分类排序已更新');
  } catch (error) {
    console.error('更新分类排序失败:', error);
    ElMessage.error('更新排序失败: ' + error.message);
    fetchCategories(); // 重新获取数据
  }
};

const showCategoryContextMenu = (event, category) => {
  contextMenuCategory.value = category;
  contextMenuStyle.value = {
    position: 'fixed',
    left: `${event.clientX}px`,
    top: `${event.clientY}px`,
    zIndex: 9999
  };
  showContextMenu.value = true;

  // 点击其他地方关闭菜单
  const closeMenu = () => {
    showContextMenu.value = false;
    document.removeEventListener('click', closeMenu);
  };

  setTimeout(() => {
    document.addEventListener('click', closeMenu);
  }, 100);
};

const editCategory = (category) => {
  currentCategory.value = { ...category };
  showAddCategoryDialog.value = true;
};

const deleteCategory = async (categoryId) => {
  try {
    await ElMessageBox.confirm(
      '确定要删除这个分类吗？分类下的照片将变为未分类。',
      '删除确认',
      {
        confirmButtonText: '确定删除',
        cancelButtonText: '取消',
        type: 'warning',
      }
    );

    const { error } = await supabase
      .from('photo_categories')
      .delete()
      .eq('id', categoryId);

    if (error) throw error;

    ElMessage.success('分类删除成功');
    fetchCategories();

    // 如果当前选中的分类被删除，从选择列表中移除
    const index = selectedCategories.value.indexOf(categoryId);
    if (index > -1) {
      selectedCategories.value.splice(index, 1);
    }
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除分类失败:', error);
      ElMessage.error('删除分类失败: ' + error.message);
    }
  }
};









const toggleFavoriteFilter = () => {
  const favoriteIndex = selectedTags.value.indexOf('favorite');
  if (favoriteIndex > -1) {
    selectedTags.value.splice(favoriteIndex, 1);
  } else {
    selectedTags.value.push('favorite');
  }

  // 清除分类筛选，确保分类筛选和特殊标签筛选不会冲突
  selectedCategories.value = [];
};

const toggleUntaggedFilter = () => {
  const untaggedIndex = selectedTags.value.indexOf('untagged');
  if (untaggedIndex > -1) {
    selectedTags.value.splice(untaggedIndex, 1);
  } else {
    selectedTags.value.push('untagged');
  }

  // 清除分类筛选，确保分类筛选和特殊标签筛选不会冲突
  selectedCategories.value = [];
};



const getTagById = (tagId) => {
  // 现在统一使用分类数据
  return photoCategories.value.find(category => category.id === tagId);
};







// 数据获取函数
const fetchPhotos = async () => {
  if (!currentPetId.value) {
    photos.value = [];
    return;
  }

  try {
    // 获取照片及其分类信息
    const { data, error } = await supabase
      .from('photos')
      .select(`
        *,
        photo_category_relations (
          photo_categories (
            id,
            name,
            color
          )
        )
      `)
      .eq('pet_id', currentPetId.value)
      .order('created_at', { ascending: false });

    if (error) throw error;

    // 处理分类数据结构
    photos.value = (data || []).map(photo => ({
      ...photo,
      tags: photo.photo_category_relations?.map(relation => relation.photo_categories) || []
    }));
  } catch (error) {
    console.error('获取照片列表失败:', error);
    ElMessage.error('获取照片列表失败: ' + error.message);
    photos.value = [];
  }
};

const fetchCategories = async () => {
  try {
    const { data, error } = await supabase
      .from('photo_categories')
      .select('*')
      .order('sort_order', { ascending: true });

    if (error) throw error;
    photoCategories.value = data || [];
  } catch (error) {
    console.error('获取分类列表失败:', error);
    ElMessage.error('获取分类列表失败: ' + error.message);
    photoCategories.value = [];
  }
};

const openUploadDialog = () => {
  newPhoto.value = {
    fileList: [],
    caption: '',
    tags: []
  };
  showUploadDialog.value = true;
};

const handleFileChange = (file, fileList) => {
  newPhoto.value.fileList = fileList;
};

const uploadPhotos = async () => {
  if (newPhoto.value.fileList.length === 0) {
    ElMessage.warning('请先选择要上传的照片');
    return;
  }

  if (!currentPetId.value) {
    ElMessage.error('请先选择一个宠物');
    return;
  }

  try {
    const uploadPromises = newPhoto.value.fileList.map(async (fileItem) => {
      const file = fileItem.raw;

      // 清理文件名
      const cleanFileName = sanitizeFileName(file.name);
      const timestamp = Date.now();
      const fileName = `${currentPetId.value}/${timestamp}_${cleanFileName}`;

      console.log('原始文件名:', file.name);
      console.log('清理后文件名:', cleanFileName);
      console.log('最终存储路径:', fileName);

      // 验证文件路径长度和字符
      if (fileName.length > 200) {
        throw new Error('文件路径过长');
      }

      // 验证文件类型
      if (!file.type.startsWith('image/')) {
        throw new Error('只能上传图片文件');
      }

      // 上传到 Supabase Storage
      const { data: uploadData, error: uploadError } = await supabase.storage
        .from(BUCKET_NAME)
        .upload(fileName, file, {
          contentType: file.type,
          cacheControl: '3600',
          upsert: false
        });

      if (uploadError) {
        console.error('上传错误详情:', uploadError);
        throw new Error(`文件上传失败: ${uploadError.message || uploadError.error || '未知错误'}`);
      }

      // 获取公开URL
      const { data: { publicUrl } } = supabase.storage
        .from(BUCKET_NAME)
        .getPublicUrl(uploadData.path);

      // 保存照片记录到数据库
      const photoData = {
        pet_id: currentPetId.value,
        url: publicUrl,
        name: newPhoto.value.caption || file.name, // 保持原始文件名用于显示
        caption: newPhoto.value.caption,
        size: file.size,
        type: file.type,
        storage_path: uploadData.path,
        is_favorite: false
      };

      const { data, error } = await supabase
        .from('photos')
        .insert([photoData])
        .select();

      if (error) throw error;

      // 保存分类关联
      if (newPhoto.value.tags.length > 0) {
        const categoryRelations = newPhoto.value.tags.map(categoryId => ({
          photo_id: data[0].id,
          category_id: categoryId
        }));

        const { error: categoryError } = await supabase
          .from('photo_category_relations')
          .insert(categoryRelations);

        if (categoryError) {
          console.error('保存分类关联失败:', categoryError);
          // 不抛出错误，因为照片已经保存成功
        }
      }

      return data[0];
    });

    await Promise.all(uploadPromises);

    ElMessage.success(`成功上传 ${newPhoto.value.fileList.length} 张照片！`);
    showUploadDialog.value = false;
    newPhoto.value.fileList = [];
    fetchPhotos();
  } catch (error) {
    console.error('上传照片失败:', error);
    ElMessage.error('上传失败: ' + error.message);
  }
};

const saveCategory = async () => {
  if (!currentCategory.value.name.trim()) {
    ElMessage.error('分类名称不能为空');
    return;
  }

  try {
    const categoryData = {
      name: currentCategory.value.name.trim(),
      color: currentCategory.value.color,
      description: currentCategory.value.description || null,
      sort_order: currentCategory.value.id ? currentCategory.value.sort_order : photoCategories.value.length
    };

    if (currentCategory.value.id) {
      // 编辑分类
      const { error } = await supabase
        .from('photo_categories')
        .update(categoryData)
        .eq('id', currentCategory.value.id);

      if (error) throw error;
      ElMessage.success('分类更新成功');
    } else {
      // 新增分类
      const { error } = await supabase
        .from('photo_categories')
        .insert([categoryData]);

      if (error) throw error;
      ElMessage.success('分类添加成功');
    }

    showAddCategoryDialog.value = false;
    currentCategory.value = {
      id: null,
      name: '',
      color: '#409EFF',
      description: ''
    };
    fetchCategories();
  } catch (error) {
    console.error('保存分类失败:', error);
    ElMessage.error('保存分类失败: ' + error.message);
  }
};

// 监听当前宠物变化
watch(() => currentPetId.value, (newPetId) => {
  if (newPetId) {
    fetchPhotos();
  } else {
    photos.value = [];
  }
});

// 生命周期
onMounted(() => {
  console.log('PhotoAlbumView mounted');

  // 如果没有宠物ID，尝试从localStorage重新获取
  if (!currentPetId.value) {
    const storedPetId = localStorage.getItem('currentPetId');
    if (storedPetId) {
      currentPetId.value = storedPetId;
    }
  }

  fetchPhotos();
  fetchCategories();

  // 添加键盘事件监听器
  document.addEventListener('keydown', handleKeydown);

  // 验证组件设置
  nextTick(() => {
    console.log('PhotoAlbumView: Components loaded successfully');
  });

  // 监听宠物切换事件
  window.addEventListener('currentPetChanged', (event) => {
    currentPetId.value = event.detail.petId;
  });
});

// 组件卸载时清理事件监听器
onUnmounted(() => {
  document.removeEventListener('keydown', handleKeydown);
  document.removeEventListener('mousemove', handleGlobalMouseMove);
  document.removeEventListener('mouseup', handleGlobalMouseUp);
});
</script>

<style scoped>
.photo-album-view {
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
.add-photo-btn {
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

.add-photo-btn::before {
  content: '';
  position: absolute;
  top: 0;
  left: -100%;
  width: 100%;
  height: 100%;
  background: linear-gradient(90deg, transparent, rgba(255, 255, 255, 0.2), transparent);
  transition: left 0.5s;
}

.add-photo-btn:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 20px rgba(64, 158, 255, 0.4);
}

.add-photo-btn:hover::before {
  left: 100%;
}

.add-photo-btn:active {
  transform: translateY(0);
  box-shadow: 0 2px 8px rgba(64, 158, 255, 0.3);
}

.delete-batch-btn, .favorite-batch-btn {
  background: linear-gradient(135deg, #F56C6C 0%, #FF6B9D 50%, #C44569 100%);
  border: none;
  border-radius: 12px;
  padding: 12px 24px;
  font-weight: 600;
  font-size: 14px;
  box-shadow: 0 4px 12px rgba(245, 108, 108, 0.3);
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
}

.favorite-batch-btn {
  background: linear-gradient(135deg, #E6A23C 0%, #F7BA2A 50%, #EA8010 100%);
  box-shadow: 0 4px 12px rgba(230, 162, 60, 0.3);
}

.delete-batch-btn:hover, .favorite-batch-btn:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 20px rgba(245, 108, 108, 0.4);
}

.favorite-batch-btn:hover {
  box-shadow: 0 8px 20px rgba(230, 162, 60, 0.4);
}

.delete-batch-btn:active, .favorite-batch-btn:active {
  transform: translateY(0);
  box-shadow: 0 2px 8px rgba(245, 108, 108, 0.3);
}

.favorite-batch-btn:active {
  box-shadow: 0 2px 8px rgba(230, 162, 60, 0.3);
}

.add-icon, .delete-icon, .star-icon {
  margin-right: 8px;
  transition: transform 0.3s ease;
}

.add-photo-btn:hover .add-icon {
  transform: rotate(90deg) scale(1.1);
}

.delete-batch-btn:hover .delete-icon {
  transform: scale(1.1);
}

.favorite-batch-btn:hover .star-icon {
  transform: scale(1.1);
}

.btn-text {
  position: relative;
  z-index: 1;
}

/* 统计卡片网格 */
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

.total-photos .stat-icon {
  background: linear-gradient(135deg, #409EFF, #67C23A);
}

.month-photos .stat-icon {
  background: linear-gradient(135deg, #67C23A, #85CE61);
}

.favorite-photos .stat-icon {
  background: linear-gradient(135deg, #E6A23C, #F7BA2A);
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
  padding: 0;
}

.filter-left {
  width: 100%;
}

.filter-group {
  padding: 20px;
}

.filter-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 16px;
  flex-wrap: wrap;
  gap: 12px;
}

.filter-header-left {
  display: flex;
  align-items: center;
  gap: 12px;
  flex-wrap: wrap;
}

.filter-header-right {
  display: flex;
  align-items: center;
  gap: 16px;
  flex-wrap: wrap;
}

/* 批量操作按钮区域 */
.batch-actions-header {
  display: flex;
  align-items: center;
  gap: 12px;
  flex-wrap: wrap;
}

.selected-info {
  font-size: 14px;
  color: #606266;
  font-weight: 500;
  white-space: nowrap;
}

.batch-actions-buttons {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}

.batch-btn {
  border-radius: 8px;
  font-weight: 500;
  transition: all 0.3s ease;
  border: none;
  padding: 6px 12px;
  font-size: 13px;
}

.batch-btn:hover {
  transform: translateY(-1px);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
}

.batch-btn:active {
  transform: translateY(0);
}

.batch-btn.favorite-batch-btn {
  background: linear-gradient(135deg, #E6A23C 0%, #F7BA2A 100%);
  color: white;
}

.batch-btn.favorite-batch-btn:hover {
  background: linear-gradient(135deg, #D19E11 0%, #E6A23C 100%);
}

.batch-btn.delete-batch-btn {
  background: linear-gradient(135deg, #F56C6C 0%, #FF6B9D 100%);
  color: white;
}

.batch-btn.delete-batch-btn:hover {
  background: linear-gradient(135deg, #E85A5A 0%, #F56C6C 100%);
}

.batch-btn.clear-selection-btn {
  background: linear-gradient(135deg, #909399 0%, #B3B6BC 100%);
  color: white;
}

.batch-btn.clear-selection-btn:hover {
  background: linear-gradient(135deg, #7D8088 0%, #909399 100%);
}

.filter-label {
  font-size: 16px;
  font-weight: 600;
  color: #303133;
  background: linear-gradient(135deg, #409EFF, #67C23A);
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  background-clip: text;
}

.view-toggle {
  border-radius: 8px;
  overflow: hidden;
}

.view-btn {
  border-radius: 0;
  border: 1px solid #DCDFE6;
  background: white;
  color: #606266;
  transition: all 0.3s ease;
}

.view-btn:hover {
  background: linear-gradient(135deg, rgba(64, 158, 255, 0.1), rgba(103, 194, 58, 0.1));
  color: #409EFF;
  border-color: #409EFF;
}

.view-btn.is-type-primary {
  background: linear-gradient(135deg, #409EFF, #67C23A);
  color: white;
  border-color: #409EFF;
}

/* 分类标签容器 */
.categories-container {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  align-items: center;
}

.draggable-container {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
}

.category-tag, .add-category-tag {
  display: inline-flex;
  align-items: center;
  padding: 8px 16px;
  border-radius: 20px;
  border: 2px solid transparent;
  cursor: pointer;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
  font-size: 14px;
  font-weight: 500;
  position: relative;
  overflow: hidden;
}

.category-tag {
  min-height: 36px;
}

.clickable-tag:hover {
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
}

.all-tag {
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
  color: #495057;
  border-color: #dee2e6;
}

.all-tag.is-active {
  background: linear-gradient(135deg, #409EFF 0%, #67C23A 100%);
  color: white;
  border-color: rgba(255, 255, 255, 0.3);
}

.draggable-tag {
  position: relative;
}

.draggable-tag.is-dragging {
  opacity: 0.5;
  transform: rotate(5deg);
}

.tag-content {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 100%;
  position: relative;
  transition: all 0.3s ease;
}

.tag-text {
  transition: all 0.3s ease;
  text-align: center;
  flex: 1;
}

.tag-actions {
  display: flex;
  gap: 4px;
  margin-left: 8px;
  opacity: 0;
  transform: translateX(10px);
  transition: all 0.3s ease;
}

.draggable-tag:hover .tag-text {
  transform: translateX(-8px);
}

.draggable-tag:hover .tag-actions {
  opacity: 1;
  transform: translateX(0);
}

.edit-category-icon, .delete-category-icon {
  font-size: 14px;
  padding: 2px;
  border-radius: 50%;
  transition: all 0.3s ease;
}

.edit-category-icon:hover {
  background: rgba(255, 255, 255, 0.2);
  transform: scale(1.1);
}

.delete-category-icon:hover {
  background: rgba(255, 255, 255, 0.2);
  color: #ff4757;
  transform: scale(1.1);
}

.add-category-tag {
  background: linear-gradient(135deg, #f8f9fa 0%, #e9ecef 100%);
  color: #6c757d;
  border: 2px dashed #dee2e6;
  min-width: 40px;
  min-height: 36px;
  justify-content: center;
}

.add-category-tag:hover {
  background: linear-gradient(135deg, #409EFF 0%, #67C23A 100%);
  color: white;
  border-color: transparent;
}

.add-category-tag .add-icon {
  font-size: 16px;
  transition: transform 0.3s ease;
}

.add-category-tag:hover .add-icon {
  transform: rotate(90deg) scale(1.1);
}

/* 收藏筛选标签样式 */
.favorite-category-tag {
  background: linear-gradient(135deg, rgba(245, 108, 108, 0.1) 0%, rgba(245, 108, 108, 0.2) 100%);
  border-color: #F56C6C;
  color: #F56C6C;
}

.favorite-category-tag:hover {
  background: linear-gradient(135deg, rgba(245, 108, 108, 0.2) 0%, rgba(245, 108, 108, 0.3) 100%);
  border-color: #F56C6C;
  color: #F56C6C;
  transform: translateY(-1px);
}

.favorite-category-tag.is-active {
  background: linear-gradient(135deg, #F56C6C 0%, #FF7F7F 100%);
  border-color: rgba(255, 255, 255, 0.3);
  color: white;
  font-weight: 600;
  box-shadow: 0 4px 12px rgba(245, 108, 108, 0.4);
}

.favorite-category-tag .tag-icon {
  font-size: 14px;
  margin-right: 4px;
}

/* 无标签筛选标签样式 */
.untagged-category-tag {
  background: linear-gradient(135deg, rgba(144, 147, 153, 0.1) 0%, rgba(144, 147, 153, 0.2) 100%);
  border-color: #909399;
  color: #909399;
}

.untagged-category-tag:hover {
  background: linear-gradient(135deg, rgba(144, 147, 153, 0.2) 0%, rgba(144, 147, 153, 0.3) 100%);
  border-color: #909399;
  color: #909399;
  transform: translateY(-1px);
}

.untagged-category-tag.is-active {
  background: linear-gradient(135deg, #909399 0%, #A6A9AD 100%);
  border-color: rgba(255, 255, 255, 0.3);
  color: white;
  font-weight: 600;
  box-shadow: 0 4px 12px rgba(144, 147, 153, 0.4);
}

.untagged-category-tag .tag-icon {
  font-size: 14px;
  margin-right: 4px;
}

/* 照片展示区域 */
.photos-section {
  margin-bottom: 24px;
}



.batch-actions {
  display: flex;
  gap: 12px;
}

/* 瀑布流视图 */
.waterfall-view {
  width: 100%;
}

.photos-waterfall {
  padding: 24px;
  background: white;
  border-radius: 12px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
  min-height: 400px;
  width: 100%;
  overflow: visible; /* 改为visible确保悬浮元素不被裁切 */
  position: relative;
  z-index: 1;
}

/* 传统网格视图 */
.grid-view {
  width: 100%;
}

.photos-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(300px, 1fr));
  gap: 24px;
  padding: 24px;
  background: white;
  border-radius: 12px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
  min-height: 400px;
  overflow: visible; /* 确保悬浮元素不被裁切 */
  position: relative;
  z-index: 1;
}

/* 统一照片卡片样式 */
.unified-photo-card {
  background: white;
  border-radius: 12px;
  overflow: hidden;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
  transition: all 0.4s cubic-bezier(0.4, 0, 0.2, 1);
  cursor: pointer;
  position: relative;
  border: 1px solid transparent;
  margin-bottom: 16px;
  break-inside: avoid;
}

.unified-photo-card:hover {
  transform: translateY(-6px);
  box-shadow: 0 12px 32px rgba(0, 0, 0, 0.15);
  border-color: rgba(64, 158, 255, 0.2);
}

.unified-photo-card.selected {
  border: 2px solid #409EFF;
  box-shadow: 0 0 0 4px rgba(64, 158, 255, 0.2);
  transform: translateY(-6px);
}

/* 瀑布流容器 */
.waterfall-view {
  padding: 20px;
  background: #f8f9fa;
}

/* 自定义瀑布流布局 */
.photos-masonry {
  columns: 5;
  column-gap: 16px;
  max-width: 1400px;
  margin: 0 auto;
}

@media (max-width: 1200px) {
  .photos-masonry {
    columns: 4;
  }
}

@media (max-width: 900px) {
  .photos-masonry {
    columns: 3;
  }
}

@media (max-width: 600px) {
  .photos-masonry {
    columns: 2;
  }
}

@media (max-width: 400px) {
  .photos-masonry {
    columns: 1;
  }
}

/* 瀑布流变体 */
.unified-photo-card.waterfall-variant {
  margin-bottom: 16px !important;
}

/* 时间线变体 */
.unified-photo-card.timeline-variant {
  margin-bottom: 0 !important;
}

/* 强制移除任何可能的子元素样式冲突 */
.unified-photo-card > *:not(.photo-container) {
  display: none !important;
}

/* 照片容器 */
.photo-container {
  position: relative;
  overflow: hidden;
  width: 100%;
  height: 100%;
  /* 确保容器只包含图片和遮罩层 */
  display: flex;
  flex-direction: column;
}

/* 强制移除任何可能的额外内容 */
.photo-container > *:not(.photo-image):not(.photo-overlay):not(.PhotoConsumer) {
  display: none !important;
}

/* 照片图片 */
.photo-image {
  width: 100%;
  height: 240px; /* 网格视图固定高度 */
  object-fit: cover;
  transition: transform 0.4s cubic-bezier(0.4, 0, 0.2, 1);
  display: block;
  border: none !important;
  background: transparent !important;
  border-radius: 12px;
}

/* 确保网格视图的卡片高度与图片一致 */
.grid-view .unified-photo-card {
  height: 240px;
}

.grid-view .photo-container {
  height: 100%;
}

.unified-photo-card.waterfall-variant .photo-image {
  height: auto; /* 瀑布流自适应高度 */
}

.unified-photo-card.timeline-variant .photo-image {
  height: 160px; /* 时间线视图高度 */
}

.unified-photo-card:hover .photo-image {
  transform: scale(1.1);
  filter: brightness(1.05) contrast(1.05);
}

/* 卡片整体悬浮效果 */
.unified-photo-card {
  transition: all 0.4s cubic-bezier(0.25, 0.46, 0.45, 0.94);
  border-radius: 12px;
  overflow: hidden;
  position: relative;
}

.unified-photo-card:hover {
  transform: translateY(-4px);
  box-shadow: 0 12px 32px rgba(0, 0, 0, 0.15);
}

.unified-photo-card::before {
  content: '';
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: linear-gradient(135deg, rgba(255, 255, 255, 0.1), rgba(255, 255, 255, 0.05));
  opacity: 0;
  transition: opacity 0.3s ease;
  pointer-events: none;
  z-index: 1;
  border-radius: 12px;
}

.unified-photo-card:hover::before {
  opacity: 1;
}

/* 悬浮遮罩层 */
.photo-overlay {
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: linear-gradient(
    135deg,
    rgba(0, 0, 0, 0.7) 0%,
    rgba(0, 0, 0, 0.3) 30%,
    rgba(0, 0, 0, 0.1) 50%,
    rgba(0, 0, 0, 0.3) 70%,
    rgba(0, 0, 0, 0.8) 100%
  );
  opacity: 0;
  transition: all 0.4s cubic-bezier(0.25, 0.46, 0.45, 0.94);
  display: flex;
  flex-direction: column;
  justify-content: space-between;
  padding: 16px;
  border-radius: 12px;
  backdrop-filter: blur(2px);
  z-index: 5;
  overflow: visible;
  pointer-events: none; /* 让遮罩层不阻挡点击事件 */
}

.unified-photo-card:hover .photo-overlay {
  opacity: 1;
  backdrop-filter: blur(4px);
  z-index: 20; /* 悬浮时提升层级 */
}

/* 让遮罩层内的控件能够接收点击事件 */
.photo-overlay > * {
  pointer-events: auto;
}

/* 遮罩层顶部区域 */
.overlay-top {
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 12px;
}

/* 选择框 - 简化为纯图标，与收藏按钮尺寸匹配 */
.photo-checkbox {
  background: none;
  border: none;
  padding: 0;
  transition: all 0.3s ease;
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  position: relative;
  z-index: 10;
  width: 28px;
  height: 28px;
  flex-shrink: 0;
}

.photo-checkbox:hover {
  transform: scale(1.1);
}

/* Element Plus 复选框样式覆盖 - 填充式设计，与收藏按钮匹配 */
.photo-checkbox :deep(.el-checkbox) {
  margin: 0;
  padding: 0;
  width: 28px;
  height: 28px;
  display: flex;
  align-items: center;
  justify-content: center;
}

.photo-checkbox :deep(.el-checkbox__input) {
  margin: 0;
  padding: 0;
  width: 28px;
  height: 28px;
}

/* 未选中状态：透明背景 + 白色边框 */
.photo-checkbox :deep(.el-checkbox__inner) {
  width: 28px;
  height: 28px;
  border: 2px solid rgba(255, 255, 255, 0.9);
  border-radius: 6px;
  background: transparent;
  transition: all 0.3s ease;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.2);
  position: relative;
}

/* 选中状态：纯色填充，无对号 */
.photo-checkbox :deep(.el-checkbox__input.is-checked .el-checkbox__inner) {
  background: #409EFF;
  border-color: #409EFF;
  box-shadow: 0 2px 8px rgba(64, 158, 255, 0.3);
}

/* 隐藏对号图标 */
.photo-checkbox :deep(.el-checkbox__inner::after) {
  display: none;
}

/* 悬停效果 - 简化 */
.photo-checkbox:hover :deep(.el-checkbox__inner) {
  border-color: rgba(255, 255, 255, 1);
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.3);
}

.photo-checkbox:hover :deep(.el-checkbox__input.is-checked .el-checkbox__inner) {
  background: #66b1ff;
  border-color: #66b1ff;
}

/* 收藏按钮 - 简化为纯图标 */
.photo-favorite {
  background: none;
  border: none;
  width: 28px;
  height: 28px;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  transition: all 0.3s ease;
  position: relative;
  z-index: 10;
  flex-shrink: 0;
}

.photo-favorite:hover {
  transform: scale(1.2);
}

.photo-favorite .el-icon {
  font-size: 20px;
  color: rgba(255, 255, 255, 0.9);
  transition: all 0.3s ease;
  filter: drop-shadow(0 2px 4px rgba(0, 0, 0, 0.5));
}

/* 已收藏状态 - 简约风格 */
.photo-favorite .el-icon.is-favorite {
  color: #F7BA2A;
}

.photo-favorite:hover .el-icon {
  transform: scale(1.1);
  filter: drop-shadow(0 3px 6px rgba(0, 0, 0, 0.6));
}

.photo-favorite:hover .el-icon.is-favorite {
  color: #FFD700;
}

/* 点击反馈效果 */
.photo-favorite:active {
  transform: scale(1.05);
}

.photo-favorite:hover .el-icon.is-favorite {
  color: #FFD700;
  filter: drop-shadow(0 3px 8px rgba(247, 186, 42, 0.8));
}

/* 遮罩层底部区域 */
.overlay-bottom {
  display: flex;
  justify-content: space-between;
  align-items: flex-end;
  gap: 16px;
}

/* 照片信息 */
.photo-info {
  flex: 1;
  color: white;
  min-width: 0; /* 确保文本截断正常工作 */
}

.photo-title {
  font-size: 16px;
  font-weight: 700;
  margin-bottom: 6px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  text-shadow: 0 2px 6px rgba(0, 0, 0, 0.7);
  background: linear-gradient(135deg, #ffffff, #f0f0f0);
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  background-clip: text;
  filter: drop-shadow(0 2px 4px rgba(0, 0, 0, 0.5));
}

.photo-time {
  font-size: 12px;
  opacity: 0.95;
  margin-bottom: 8px;
  text-shadow: 0 1px 3px rgba(0, 0, 0, 0.6);
  color: #E8E8E8 !important;
  font-weight: 500;
  letter-spacing: 0.3px;
}

.photo-caption {
  font-size: 13px;
  line-height: 1.5;
  margin-bottom: 10px;
  opacity: 0.92;
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
  text-shadow: 0 1px 3px rgba(0, 0, 0, 0.6);
  color: #F5F5F5;
  font-weight: 400;
}

/* 分类标签 */
.photo-tags {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  margin-top: 8px;
  z-index: 5;
  position: relative;
}

.photo-tag {
  display: inline-flex;
  align-items: center;
  padding: 4px 10px !important;
  background: rgba(255, 255, 255, 0.95) !important;
  color: #333 !important;
  border: 1px solid rgba(255, 255, 255, 0.8) !important;
  border-radius: 12px;
  font-size: 11px;
  font-weight: 500;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.15);
  backdrop-filter: blur(8px);
  transition: all 0.3s cubic-bezier(0.25, 0.46, 0.45, 0.94);
  position: relative;
  overflow: hidden;
  max-width: 80px;
  text-overflow: ellipsis;
  white-space: nowrap;
  cursor: default;
}

/* 渐变色彩效果 */
.photo-tag::before {
  content: '';
  position: absolute;
  top: 0;
  left: 0;
  right: 0;
  bottom: 0;
  background: linear-gradient(135deg, #409EFF 0%, #67C23A 50%, #E6A23C 100%);
  opacity: 0;
  transition: opacity 0.3s ease;
  z-index: -1;
}

.photo-tag:hover {
  transform: translateY(-1px) scale(1.02);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.25);
  color: white !important;
}

.photo-tag:hover::before {
  opacity: 1;
}

.photo-tag-more {
  display: inline-flex;
  align-items: center;
  padding: 4px 10px !important;
  background: rgba(255, 255, 255, 0.9) !important;
  color: #666 !important;
  border: 1px solid rgba(255, 255, 255, 0.6) !important;
  border-radius: 12px;
  font-size: 11px;
  font-weight: 500;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
  backdrop-filter: blur(8px);
  transition: all 0.3s cubic-bezier(0.25, 0.46, 0.45, 0.94);
  cursor: help;
  position: relative;
}

.photo-tag-more:hover {
  background: rgba(255, 255, 255, 1) !important;
  color: #333 !important;
  transform: translateY(-1px) scale(1.02);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.2);
}

/* 操作按钮 */
.photo-actions {
  display: flex;
  gap: 6px;
  flex-shrink: 0;
  align-items: flex-end;
  z-index: 10;
  position: relative;
}

.photo-actions .el-button {
  width: 32px;
  height: 32px;
  padding: 0 !important;
  border-radius: 6px;
  backdrop-filter: blur(8px);
  border: 1px solid rgba(255, 255, 255, 0.6) !important;
  background: rgba(255, 255, 255, 0.9) !important;
  transition: all 0.3s ease;
  position: relative;
  display: flex !important;
  align-items: center;
  justify-content: center;
  flex-shrink: 0;
}

.photo-actions .el-button:hover {
  transform: scale(1.1);
  background: rgba(255, 255, 255, 1) !important;
  border-color: rgba(255, 255, 255, 0.8) !important;
}

.photo-actions .el-button:active {
  transform: scale(0.95);
}

.photo-actions .el-button .el-icon {
  font-size: 14px;
  color: #666 !important;
  transition: all 0.3s ease;
}

/* 编辑按钮特殊样式 */
.photo-actions .el-button--primary {
  background: rgba(255, 255, 255, 0.9) !important;
  border-color: rgba(64, 158, 255, 0.6) !important;
}

.photo-actions .el-button--primary .el-icon {
  color: #409EFF !important;
}

.photo-actions .el-button--primary:hover {
  background: rgba(255, 255, 255, 1) !important;
  border-color: #409EFF !important;
}

.photo-actions .el-button--primary:hover .el-icon {
  color: #409EFF !important;
}

/* 删除按钮特殊样式 */
.photo-actions .el-button--danger {
  background: rgba(255, 255, 255, 0.9) !important;
  border-color: rgba(245, 108, 108, 0.6) !important;
}

.photo-actions .el-button--danger .el-icon {
  color: #F56C6C !important;
}

.photo-actions .el-button--danger:hover {
  background: rgba(255, 255, 255, 1) !important;
  border-color: #F56C6C !important;
}

.photo-actions .el-button--danger:hover .el-icon {
  color: #F56C6C !important;
}

/* Element Plus 按钮样式强制覆盖 */
.photo-actions .el-button:focus,
.photo-actions .el-button:focus-visible {
  outline: none !important;
}

.photo-actions .el-button.is-disabled {
  opacity: 0.5 !important;
  cursor: not-allowed !important;
}

/* 确保图标居中 */
.photo-actions .el-button .el-icon {
  margin: 0 !important;
  vertical-align: middle;
}



/* 移除任何可能的额外文本或信息显示 */
:deep(.waterfall-item) > *:not(.unified-photo-card) {
  display: none !important;
}



/* 图片容器样式 */
.photo-container {
  position: relative;
  width: 100%;
  height: 100%;
}

/* 确保网格视图也没有额外信息 */
.photos-grid .unified-photo-card > *:not(.photo-container) {
  display: none !important;
}

/* 确保照片容器占满整个卡片 */
.photo-container {
  width: 100%;
  height: 100%;
  position: relative;
}

/* PhotoConsumer 样式优化 */
:deep(.PhotoConsumer) {
  display: block;
  width: 100%;
  cursor: pointer;
}

:deep(.PhotoConsumer img) {
  transition: transform 0.4s cubic-bezier(0.4, 0, 0.2, 1);
}

.unified-photo-card:hover :deep(.PhotoConsumer img) {
  transform: scale(1.08);
}

/* 框选功能样式 */
.photos-container {
  position: relative;
  user-select: none;
}

.selection-box {
  position: absolute;
  border: 1px solid #409EFF;
  background-color: rgba(64, 158, 255, 0.08);
  pointer-events: none;
  z-index: 1000;
  border-radius: 2px;
  transition: none;
}

/* 防止在框选时触发其他交互 */
.photos-container.selecting .unified-photo-card {
  pointer-events: none;
}

.photos-container.selecting .unified-photo-card .photo-overlay {
  pointer-events: none;
}

/* 图片错误状态 */
.image-error {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  height: 100%;
  background: linear-gradient(135deg, #f5f7fa, #e8eaed);
  color: #909399;
  gap: 8px;
  border-radius: 8px;
}

.image-error .el-icon {
  font-size: 32px;
  opacity: 0.6;
}

.image-error span {
  font-size: 12px;
  font-weight: 500;
}



/* 空状态样式 */
.empty-state {
  display: flex;
  justify-content: center;
  align-items: center;
  min-height: 400px;
  background: white;
  border-radius: 12px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
}

.empty-content {
  text-align: center;
  max-width: 400px;
  padding: 40px 20px;
}

.empty-icon {
  font-size: 64px;
  margin-bottom: 20px;
  opacity: 0.6;
}

.empty-title {
  font-size: 20px;
  font-weight: 600;
  color: #303133;
  margin-bottom: 12px;
  background: linear-gradient(135deg, #409EFF, #67C23A);
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  background-clip: text;
}

.empty-description {
  font-size: 14px;
  color: #909399;
  line-height: 1.6;
  margin-bottom: 24px;
}

.empty-action-btn {
  background: linear-gradient(135deg, #409EFF, #67C23A);
  border: none;
  padding: 12px 24px;
  font-size: 14px;
  font-weight: 500;
  border-radius: 8px;
  transition: all 0.3s ease;
}

.empty-action-btn:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 20px rgba(64, 158, 255, 0.3);
}

/* 视图切换动画 */
.view-fade-enter-active, .view-fade-leave-active {
  transition: all 0.4s cubic-bezier(0.4, 0, 0.2, 1);
}

.view-fade-enter-from {
  opacity: 0;
  transform: translateY(20px);
}

.view-fade-leave-to {
  opacity: 0;
  transform: translateY(-20px);
}

/* 响应式设计 */
@media (max-width: 768px) {
  .photo-album-view {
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

  .add-photo-btn, .delete-batch-btn, .favorite-batch-btn {
    padding: 10px 20px;
    font-size: 13px;
  }

  .btn-text {
    display: none;
  }

  .add-icon, .delete-icon, .star-icon {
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

  .filter-header {
    flex-direction: column;
    gap: 12px;
    align-items: flex-start;
  }

  .filter-header-left {
    width: 100%;
  }

  .filter-header-right {
    width: 100%;
    justify-content: space-between;
    margin-top: 8px;
  }

  .batch-actions-header {
    order: -1;
    margin-bottom: 8px;
  }

  .batch-actions-buttons {
    gap: 6px;
  }

  .batch-btn {
    padding: 5px 10px;
    font-size: 12px;
  }

  .view-toggle .view-btn {
    padding: 6px 12px;
    font-size: 12px;
  }

  .categories-container {
    gap: 8px;
  }

  .category-tag, .add-category-tag {
    padding: 6px 12px;
    font-size: 12px;
    min-height: 32px;
  }

  .photos-waterfall {
    padding: 16px;
  }

  .photos-grid {
    grid-template-columns: repeat(auto-fill, minmax(240px, 1fr));
    gap: 16px;
    padding: 16px;
  }

  .grid-view .photo-image {
    height: 180px;
  }

  .grid-view .unified-photo-card {
    height: 180px;
  }

  .grid-view .image-error {
    height: 180px;
  }

  .image-error {
    height: 160px;
  }


}

@media (max-width: 480px) {
  .photo-album-view {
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

  .add-photo-btn, .delete-batch-btn, .favorite-batch-btn {
    padding: 8px 16px;
    font-size: 12px;
    border-radius: 10px;
  }

  .header-actions {
    gap: 12px;
  }

  .photos-waterfall {
    padding: 12px;
  }

  .photos-grid {
    grid-template-columns: 1fr;
    gap: 12px;
    padding: 12px;
  }

  .grid-view .photo-image {
    height: 160px;
  }

  .grid-view .unified-photo-card {
    height: 160px;
  }

  .grid-view .image-error {
    height: 160px;
  }

  .image-error {
    height: 140px;
  }



  .category-tag, .add-category-tag {
    padding: 4px 8px;
    font-size: 11px;
    min-height: 28px;
  }

  .filter-group {
    padding: 16px;
  }
}

/* 拖拽样式 */
.ghost {
  opacity: 0.5;
  background: #c8ebfb;
  transform: rotate(5deg);
}

/* 右键菜单样式 */
.context-menu {
  position: fixed;
  background: white;
  border: 1px solid #EBEEF5;
  border-radius: 8px;
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
  padding: 8px 0;
  min-width: 120px;
  z-index: 9999;
}

.context-menu-item {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px 16px;
  cursor: pointer;
  transition: background-color 0.3s ease;
  font-size: 14px;
  color: #606266;
}

.context-menu-item:hover {
  background-color: #F5F7FA;
}

.context-menu-item.danger {
  color: #F56C6C;
}

.context-menu-item.danger:hover {
  background-color: #FEF0F0;
}

/* vue3-photo-preview 样式自定义 */
:deep(.PhotoView-Portal) {
  z-index: 9999;
}

:deep(.PhotoView-Backdrop) {
  background: rgba(0, 0, 0, 0.85);
  backdrop-filter: blur(10px);
}

:deep(.PhotoView-PhotoWrap) {
  border-radius: 12px;
  overflow: hidden;
}

:deep(.PhotoView-Toolbar) {
  background: linear-gradient(135deg, rgba(64, 158, 255, 0.9), rgba(103, 194, 58, 0.9));
  backdrop-filter: blur(10px);
  border-radius: 12px;
  margin: 20px;
  padding: 12px 20px;
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.3);
}

:deep(.PhotoView-Toolbar .PhotoView-ToolbarIcon) {
  color: white;
  background: rgba(255, 255, 255, 0.2);
  border-radius: 8px;
  transition: all 0.3s ease;
  width: 40px;
  height: 40px;
  display: flex;
  align-items: center;
  justify-content: center;
}

:deep(.PhotoView-Toolbar .PhotoView-ToolbarIcon:hover) {
  background: rgba(255, 255, 255, 0.3);
  transform: scale(1.1);
}

:deep(.PhotoView-Slider) {
  border-radius: 12px;
}

:deep(.PhotoView-SliderArrow) {
  background: linear-gradient(135deg, rgba(64, 158, 255, 0.9), rgba(103, 194, 58, 0.9));
  backdrop-filter: blur(10px);
  border-radius: 50%;
  width: 50px;
  height: 50px;
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.3);
  transition: all 0.3s ease;
}

:deep(.PhotoView-SliderArrow:hover) {
  transform: scale(1.1);
  box-shadow: 0 6px 25px rgba(0, 0, 0, 0.4);
}

:deep(.PhotoView-SliderArrow svg) {
  color: white;
  width: 24px;
  height: 24px;
}

/* 加载动画 */
:deep(.PhotoView-Loading) {
  color: #409EFF;
}

/* 图片信息显示 */
:deep(.PhotoView-PhotoIntro) {
  background: linear-gradient(135deg, rgba(64, 158, 255, 0.9), rgba(103, 194, 58, 0.9));
  backdrop-filter: blur(10px);
  border-radius: 12px;
  margin: 20px;
  padding: 16px 20px;
  color: white;
  font-size: 16px;
  font-weight: 500;
  box-shadow: 0 4px 20px rgba(0, 0, 0, 0.3);
  white-space: pre-line;
}

/* Element Plus 时间线视图样式 */
.timeline-view {
  padding: 20px;
  background: #f8f9fa;
}

.photo-timeline {
  max-width: 1200px;
  margin: 0 auto;
}

/* Element Plus Timeline 组件样式覆盖 */
:deep(.el-timeline-item__timestamp) {
  display: none; /* 隐藏默认时间戳，使用自定义头部 */
}

:deep(.el-timeline-item__wrapper) {
  padding-left: 60px; /* 增加左边距为自定义节点留出空间 */
  position: relative;
}

:deep(.el-timeline-item__tail) {
  border-left: 3px solid #E4E7ED;
  left: 20px; /* 调整连接线位置 */
}

:deep(.el-timeline-item__node) {
  background-color: transparent;
  border: none;
  left: 0; /* 重置节点位置 */
  transform: none;
}

:deep(.el-timeline-item__content) {
  margin: 0; /* 移除默认边距 */
}

/* 时间线项目样式 */
.timeline-item {
  margin-bottom: 60px; /* 增加项目间距 */
}

:deep(.el-timeline-item:last-child .el-timeline-item__tail) {
  display: none; /* 隐藏最后一项的连接线 */
}

/* 自定义时间线节点 */
.timeline-dot {
  width: 40px;
  height: 40px;
  border-radius: 50%;
  background: linear-gradient(135deg, #409EFF, #67C23A);
  display: flex;
  align-items: center;
  justify-content: center;
  box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
  border: 3px solid white;
  position: absolute;
  left: 0;
  top: 0;
  z-index: 2;
}

.timeline-icon {
  color: white;
  font-size: 18px;
}

/* 时间线头部 */
.timeline-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 20px;
  margin-left: -60px; /* 向左偏移以对齐时间线节点 */
  padding: 16px 20px 16px 80px; /* 左边距为节点留出空间 */
  background: white;
  border-radius: 12px;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
  position: relative;
}

.timeline-date-title {
  margin: 0;
  font-size: 20px;
  font-weight: 600;
  color: #303133;
  background: linear-gradient(135deg, #409EFF, #67C23A);
  -webkit-background-clip: text;
  -webkit-text-fill-color: transparent;
  background-clip: text;
}

.timeline-stats {
  display: flex;
  gap: 8px;
}

/* 照片网格 */
.timeline-photos-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(220px, 1fr));
  gap: 20px;
  padding: 0 20px;
  margin-left: -60px; /* 向左偏移以对齐时间线节点 */
  padding-left: 80px; /* 为节点留出空间 */
  overflow: visible; /* 确保悬浮元素不被裁切 */
  position: relative;
  z-index: 1;
}

/* 时间线模式下的照片卡片特殊处理 */
.timeline-photos-grid .unified-photo-card {
  position: relative;
  z-index: 2;
}

.timeline-photos-grid .unified-photo-card .photo-overlay {
  z-index: 15; /* 确保在时间线元素之上 */
}

/* 移动端适配 */
@media (max-width: 768px) {
  .unified-photo-card {
    margin-bottom: 12px;
  }

  .photo-image {
    height: 180px; /* 移动端调整高度 */
  }

  .unified-photo-card.timeline-variant .photo-image {
    height: 140px;
  }

  .photo-overlay {
    padding: 14px;
    background: linear-gradient(
      135deg,
      rgba(0, 0, 0, 0.75) 0%,
      rgba(0, 0, 0, 0.35) 30%,
      rgba(0, 0, 0, 0.15) 50%,
      rgba(0, 0, 0, 0.35) 70%,
      rgba(0, 0, 0, 0.85) 100%
    );
  }

  .photo-favorite {
    width: 38px;
    height: 38px;
  }

  .photo-checkbox {
    width: 26px;
    height: 26px;
  }

  .photo-checkbox :deep(.el-checkbox) {
    width: 26px;
    height: 26px;
  }

  .photo-checkbox :deep(.el-checkbox__input) {
    width: 26px;
    height: 26px;
  }

  .photo-checkbox :deep(.el-checkbox__inner) {
    width: 26px;
    height: 26px;
  }

  .photo-favorite {
    width: 26px;
    height: 26px;
  }

  .photo-favorite .el-icon {
    font-size: 18px;
  }

  .photo-actions {
    gap: 6px;
  }

  .photo-actions .el-button {
    width: 34px;
    height: 34px;
    border-radius: 8px;
  }

  .photo-title {
    font-size: 15px;
    margin-bottom: 5px;
  }

  .photo-caption {
    font-size: 12px;
    line-height: 1.4;
  }

  .photo-time {
    font-size: 11px;
    margin-bottom: 6px;
  }

  .photo-tags {
    gap: 4px;
    margin-top: 6px;
  }

  .photo-tag {
    font-size: 10px;
    padding: 3px 8px !important;
    border-radius: 10px;
    max-width: 70px;
  }

  .photo-tag-more {
    font-size: 10px;
    padding: 3px 8px !important;
    border-radius: 10px;
  }
}

/* 小屏幕适配 */
@media (max-width: 480px) {
  .photos-grid {
    grid-template-columns: 1fr;
    gap: 12px;
    padding: 12px;
  }

  .photo-image {
    height: 160px;
  }

  .grid-view .unified-photo-card {
    height: 160px;
  }

  .unified-photo-card.timeline-variant .photo-image {
    height: 120px;
  }

  .photo-overlay {
    padding: 12px;
    background: linear-gradient(
      135deg,
      rgba(0, 0, 0, 0.8) 0%,
      rgba(0, 0, 0, 0.4) 30%,
      rgba(0, 0, 0, 0.2) 50%,
      rgba(0, 0, 0, 0.4) 70%,
      rgba(0, 0, 0, 0.9) 100%
    );
  }

  .overlay-bottom {
    gap: 10px;
  }

  .photo-favorite {
    width: 34px;
    height: 34px;
  }

  .photo-checkbox {
    width: 24px;
    height: 24px;
  }

  .photo-checkbox :deep(.el-checkbox) {
    width: 24px;
    height: 24px;
  }

  .photo-checkbox :deep(.el-checkbox__input) {
    width: 24px;
    height: 24px;
  }

  .photo-checkbox :deep(.el-checkbox__inner) {
    width: 24px;
    height: 24px;
  }

  .photo-favorite {
    width: 24px;
    height: 24px;
  }

  .photo-favorite .el-icon {
    font-size: 16px;
  }

  .photo-actions {
    gap: 4px;
  }

  .photo-actions .el-button {
    width: 30px;
    height: 30px;
    border-radius: 8px;
  }

  .photo-title {
    font-size: 14px;
    margin-bottom: 4px;
  }

  .photo-caption {
    font-size: 11px;
    line-height: 1.3;
    margin-bottom: 6px;
  }

  .photo-time {
    font-size: 10px;
    margin-bottom: 5px;
  }

  .photo-tags {
    gap: 3px;
    margin-top: 5px;
  }

  .photo-tag {
    font-size: 9px;
    padding: 2px 6px !important;
    border-radius: 8px;
    max-width: 60px;
  }

  .photo-tag-more {
    font-size: 9px;
    padding: 2px 6px !important;
    border-radius: 8px;
  }

  .timeline-photos-grid {
    grid-template-columns: repeat(auto-fill, minmax(140px, 1fr));
    gap: 12px;
    padding-left: 60px;
  }
}

/* 响应式设计 - 时间线视图 */
@media (max-width: 768px) {
  .timeline-view {
    padding: 15px;
  }

  :deep(.el-timeline-item__wrapper) {
    padding-left: 50px; /* 移动端减少左边距 */
  }

  :deep(.el-timeline-item__tail) {
    left: 15px; /* 调整连接线位置 */
  }

  .timeline-dot {
    width: 30px;
    height: 30px;
  }

  .timeline-icon {
    font-size: 14px;
  }

  .timeline-photos-grid {
    grid-template-columns: repeat(auto-fill, minmax(160px, 1fr));
    gap: 15px;
    margin-left: -50px; /* 移动端调整偏移 */
    padding-left: 65px; /* 为较小的节点留出空间 */
    padding-right: 10px;
  }

  .photo-image {
    height: 140px;
  }

  .timeline-header {
    flex-direction: column;
    align-items: flex-start;
    gap: 12px;
    margin-left: -50px; /* 移动端调整偏移 */
    padding: 12px 16px 12px 65px; /* 为较小的节点留出空间 */
  }

  .timeline-date-title {
    font-size: 18px;
  }

  .timeline-stats {
    align-self: stretch;
    justify-content: flex-end;
  }

  .timeline-item {
    margin-bottom: 30px;
  }

  .photo-info {
    padding: 12px;
  }

  .photo-favorite {
    width: 32px;
    height: 32px;
  }

  .photo-actions .el-button {
    width: 28px;
    height: 28px;
  }
}

/* 触摸设备优化 */
@media (hover: none) and (pointer: coarse) {
  .unified-photo-card .photo-overlay {
    opacity: 0;
    transition: opacity 0.3s cubic-bezier(0.25, 0.46, 0.45, 0.94);
    background: linear-gradient(
      135deg,
      rgba(0, 0, 0, 0.85) 0%,
      rgba(0, 0, 0, 0.4) 30%,
      rgba(0, 0, 0, 0.2) 50%,
      rgba(0, 0, 0, 0.4) 70%,
      rgba(0, 0, 0, 0.9) 100%
    );
  }

  .unified-photo-card.touch-active .photo-overlay {
    opacity: 1;
    backdrop-filter: blur(6px);
  }

  .photo-checkbox,
  .photo-favorite,
  .photo-actions .el-button {
    min-height: 44px;
    min-width: 44px;
    box-shadow: 0 4px 16px rgba(0, 0, 0, 0.2);
  }

  .photo-checkbox {
    width: 36px;
    height: 36px;
  }

  .photo-checkbox :deep(.el-checkbox) {
    width: 36px;
    height: 36px;
  }

  .photo-checkbox :deep(.el-checkbox__input) {
    width: 36px;
    height: 36px;
  }

  .photo-checkbox :deep(.el-checkbox__inner) {
    width: 36px;
    height: 36px;
  }

  .photo-favorite {
    width: 36px;
    height: 36px;
  }

  .photo-favorite .el-icon {
    font-size: 24px;
  }

  .photo-favorite {
    width: 44px;
    height: 44px;
  }

  .photo-actions .el-button {
    width: 44px;
    height: 44px;
    border-radius: 12px;
  }

  /* 触摸反馈 */
  .photo-checkbox:active,
  .photo-favorite:active,
  .photo-actions .el-button:active {
    transform: scale(0.95);
    transition: transform 0.1s ease;
  }

  /* 增强文字可读性 */
  .photo-title {
    font-size: 16px;
    font-weight: 700;
  }

  .photo-caption {
    font-size: 13px;
    line-height: 1.5;
  }

  .photo-time {
    font-size: 12px;
  }
}

/* 分类选择器样式 */
.category-option {
  display: flex;
  align-items: center;
  gap: 8px;
}

.category-color-dot {
  width: 12px;
  height: 12px;
  border-radius: 50%;
  flex-shrink: 0;
}

/* 多选下拉框标签样式 */
:deep(.el-select__tags) {
  max-width: calc(100% - 30px);
}

:deep(.el-tag) {
  max-width: 120px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

:deep(.el-tag.el-tag--info) {
  background-color: var(--el-color-info-light-9);
  border-color: var(--el-color-info-light-8);
  color: var(--el-color-info);
}



/* 标签相关样式 */
.tags-container {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  align-items: center;
  margin-top: 8px;
}

.tag-item {
  display: inline-flex;
  align-items: center;
  padding: 6px 12px;
  border-radius: 16px;
  border: 2px solid;
  cursor: pointer;
  transition: all 0.3s ease;
  font-size: 13px;
  font-weight: 500;
  gap: 4px;
  min-height: 28px;
}

.tag-item:hover {
  transform: translateY(-1px);
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.15);
}

.tag-item.is-active {
  transform: translateY(-1px);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.25);
  font-weight: 600;
  border-width: 3px;
}

.favorite-tag {
  background: linear-gradient(135deg, #E6A23C 0%, #F7BA2A 100%);
  border-color: #E6A23C;
  color: white;
}

.favorite-tag:not(.is-active) {
  background: transparent;
  color: #E6A23C;
}

.tag-icon {
  font-size: 14px;
}

.tag-text {
  font-weight: 500;
}

.tag-count {
  background: rgba(255, 255, 255, 0.3);
  border-radius: 10px;
  padding: 2px 6px;
  font-size: 11px;
  font-weight: 600;
}

.add-tag-item {
  background: transparent;
  border-color: #DCDFE6;
  color: #909399;
  border-style: dashed;
}

.add-tag-item:hover {
  border-color: #409EFF;
  color: #409EFF;
  background: rgba(64, 158, 255, 0.1);
}





/* 标签选择器 */
.tag-selector {
  width: 100%;
}

.selected-tags {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  margin-bottom: 8px;
  min-height: 24px;
}

.selected-tags .el-tag {
  border-radius: 12px;
  font-weight: 500;
}


</style>
