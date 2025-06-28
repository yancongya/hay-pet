<template>
  <!-- 标签分类容器 -->
  <div class="category-tags-container" v-bind="$attrs">
    <!-- 可拖拽的标签列表 -->
    <draggable
      v-model="petTags"
      v-bind="dragOptions"
      @start="onDragStart"
      @end="onDragEnd"
      item-key="id"
      :key="petTags.length"
      class="draggable-container"
      tag="div"
    >
      <template #item="{ element: tag }">
        <div class="draggable-item">
          <StandardTag
            :text="tag.name"
            :variant="getTagVariant(tag.color)"
            :active="false"
            :editable="true"
            :deletable="true"
            :color="getTagTextColor(tag.color, false)"
            :background-color="getTagBackground(tag.color, false)"
            :border-color="getTagBorderColor(tag.color, false)"
            :class="{
              'is-dragging': isDragging
            }"
            @edit="editTag(tag)"
            @delete="deleteTag(tag.id)"
          />
        </div>
      </template>
    </draggable>

    <!-- 添加标签按钮 -->
    <AddButton
      @click="showAddTagDialog = true"
      tooltip="添加新标签"
      variant="primary"
      size="md"
      animation="rotate"
    />
  </div>

  <!-- 添加标签对话框 -->
  <Teleport to="body">
    <el-dialog
      v-model="showAddTagDialog"
      title="添加新标签"
      width="400px"
      :z-index="3000"
      modal-class="tag-dialog-modal"
      @closed="resetAddForm"
    >
    <div class="dialog-content">
      <!-- 标签名称 -->
      <div class="form-section">
        <label class="form-label">
          <span class="required-star">*</span>
          标签名称
        </label>
        <el-input
          v-model="newTag.name"
          placeholder="请输入标签名称"
          maxlength="20"
          show-word-limit
          clearable
          class="name-input"
          @keyup.enter="handleAddTag"
        />
      </div>

      <!-- 标签颜色 -->
      <div class="form-section">
        <label class="form-label">
          <span class="required-star">*</span>
          标签颜色
        </label>

        <!-- 当前颜色预览 -->
        <div class="current-color-preview">
          <div class="color-display" :style="{ backgroundColor: newTag.color }"></div>
          <span class="color-info">{{ getColorName(newTag.color) }} ({{ newTag.color }})</span>
          <el-color-picker
            v-model="newTag.color"
            @change="handleAddColorPickerChange"
            size="small"
            class="custom-picker"
          />
        </div>

        <!-- 颜色选择网格 -->
        <div class="color-palette">
          <div class="palette-grid">
            <button
              v-for="color in predefinedColors"
              :key="color"
              @click="selectAddColor(color)"
              :class="['color-button', { 'active': newTag.color === color }]"
              :style="{ backgroundColor: color }"
              :title="getColorName(color)"
              type="button"
            >
              <i v-if="newTag.color === color" class="check-icon">✓</i>
            </button>
          </div>
        </div>
      </div>
    </div>
    <template #footer>
      <span class="dialog-footer">
        <el-button @click="showAddTagDialog = false">取消</el-button>
        <el-button type="primary" @click="handleAddTag" :loading="adding">
          添加
        </el-button>
      </span>
    </template>
    </el-dialog>
  </Teleport>

  <!-- 编辑标签对话框 -->
  <Teleport to="body">
    <el-dialog
      v-model="showEditTagDialog"
      title="编辑标签"
      width="400px"
      :z-index="3000"
      modal-class="tag-dialog-modal"
      @closed="resetEditForm"
    >
    <div class="dialog-content">
      <!-- 标签名称 -->
      <div class="form-section">
        <label class="form-label">
          <span class="required-star">*</span>
          标签名称
        </label>
        <el-input
          v-model="editingTag.name"
          placeholder="请输入标签名称"
          maxlength="20"
          show-word-limit
          clearable
          class="name-input"
          @keyup.enter="handleSaveEdit"
        />
      </div>

      <!-- 标签颜色 -->
      <div class="form-section">
        <label class="form-label">
          <span class="required-star">*</span>
          标签颜色
        </label>

        <!-- 当前颜色预览 -->
        <div class="current-color-preview">
          <div class="color-display" :style="{ backgroundColor: editingTag.color }"></div>
          <span class="color-info">{{ getColorName(editingTag.color) }} ({{ editingTag.color }})</span>
          <el-color-picker
            v-model="editingTag.color"
            @change="handleEditColorPickerChange"
            size="small"
            class="custom-picker"
          />
        </div>

        <!-- 颜色选择网格 -->
        <div class="color-palette">
          <div class="palette-grid">
            <button
              v-for="color in predefinedColors"
              :key="color"
              @click="selectEditColor(color)"
              :class="['color-button', { 'active': editingTag.color === color }]"
              :style="{ backgroundColor: color }"
              :title="getColorName(color)"
              type="button"
            >
              <i v-if="editingTag.color === color" class="check-icon">✓</i>
            </button>
          </div>
        </div>
      </div>
    </div>
    <template #footer>
      <span class="dialog-footer">
        <el-button @click="showEditTagDialog = false">取消</el-button>
        <el-button type="primary" @click="handleSaveEdit" :loading="editing">
          保存
        </el-button>
      </span>
    </template>
    </el-dialog>
  </Teleport>
</template>

<script setup>
import { ref, computed, onMounted, watch, nextTick } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { Collection, Check, Close, Plus, Edit } from '@element-plus/icons-vue';
import draggable from 'vuedraggable';
import StandardTag from '@/components/common/StandardTag.vue';
import AddButton from '@/components/common/AddButton.vue';
import { supabase } from '@/utils/supabase';

// 禁用属性继承以避免非props属性警告
defineOptions({
  inheritAttrs: false
});

// Props
const props = defineProps({
  petId: {
    type: String,
    required: true
  }
});

// Emits
const emit = defineEmits(['tags-updated']);

// 响应式数据
const petTags = ref([]);
const loading = ref(false);
const showAddTagDialog = ref(false);
const showEditTagDialog = ref(false);
const adding = ref(false);
const editing = ref(false);
const isDragging = ref(false);

// 新增标签表单
const newTag = ref({
  name: '',
  color: '#409EFF'
});

// 编辑标签表单
const editingTag = ref({
  id: null,
  name: '',
  color: '#409EFF'
});

// 预定义颜色 - 参考TypeManagementDialog的颜色配置
const predefinedColors = [
  // 主要品牌色
  '#409EFF', '#67C23A', '#E6A23C', '#F56C6C', '#909399', '#9C27B0',
  // 活力色彩
  '#FF6B6B', '#4ECDC4', '#45B7D1', '#96CEB4', '#FFEAA7', '#DDA0DD',
  // 专业色调
  '#6C5CE7', '#A29BFE', '#FD79A8', '#FDCB6E', '#E17055', '#74B9FF',
  // 自然色系
  '#00B894', '#00CEC9', '#E84393', '#FF7675', '#81ECEC', '#A29BFE'
];

// 拖拽配置
const dragOptions = {
  animation: 300,
  group: 'pet-tags',
  disabled: false,
  ghostClass: 'ghost'
};



// 工具方法 - 完全复刻事项提醒页面的实现
const getTagVariant = (color) => {
  const colorMap = {
    '#409EFF': 'primary',
    '#67C23A': 'success',
    '#E6A23C': 'warning',
    '#F56C6C': 'danger',
    '#909399': 'info'
  };
  return colorMap[color] || 'primary';
};

const getTagTextColor = (color, isActive) => {
  if (isActive) {
    return '#ffffff';
  }

  // 根据背景色计算文字颜色
  const hex = color.replace('#', '');
  const r = parseInt(hex.substr(0, 2), 16);
  const g = parseInt(hex.substr(2, 2), 16);
  const b = parseInt(hex.substr(4, 2), 16);
  const brightness = (r * 299 + g * 587 + b * 114) / 1000;
  return brightness > 128 ? '#303133' : '#ffffff';
};

const getTagBackground = (color, isActive) => {
  if (isActive) {
    return color;
  }

  // 非激活状态使用浅色背景
  const hex = color.replace('#', '');
  const r = parseInt(hex.substr(0, 2), 16);
  const g = parseInt(hex.substr(2, 2), 16);
  const b = parseInt(hex.substr(4, 2), 16);

  // 生成浅色版本
  const lightR = Math.min(255, r + (255 - r) * 0.8);
  const lightG = Math.min(255, g + (255 - g) * 0.8);
  const lightB = Math.min(255, b + (255 - b) * 0.8);

  return `rgb(${Math.round(lightR)}, ${Math.round(lightG)}, ${Math.round(lightB)})`;
};

const getTagBorderColor = (color, isActive) => {
  if (isActive) {
    return color;
  }

  // 非激活状态使用中等深度的边框
  const hex = color.replace('#', '');
  const r = parseInt(hex.substr(0, 2), 16);
  const g = parseInt(hex.substr(2, 2), 16);
  const b = parseInt(hex.substr(4, 2), 16);

  // 生成中等深度版本
  const mediumR = Math.round(r + (255 - r) * 0.4);
  const mediumG = Math.round(g + (255 - g) * 0.4);
  const mediumB = Math.round(b + (255 - b) * 0.4);

  return `rgb(${mediumR}, ${mediumG}, ${mediumB})`;
};

// 颜色选择相关方法 - 参考TypeManagementDialog的实现
const selectAddColor = (color) => {
  newTag.value.color = color;
};

const selectEditColor = (color) => {
  editingTag.value.color = color;
};

const handleAddColorPickerChange = (color) => {
  if (color) {
    newTag.value.color = color;
  }
};

const handleEditColorPickerChange = (color) => {
  if (color) {
    editingTag.value.color = color;
  }
};

// 获取颜色名称（用于提示）- 参考TypeManagementDialog的实现
const getColorName = (color) => {
  const colorNames = {
    // 主要品牌色
    '#409EFF': '主蓝色',
    '#67C23A': '成功绿',
    '#E6A23C': '警告橙',
    '#F56C6C': '危险红',
    '#909399': '信息灰',
    '#9C27B0': '优雅紫',
    // 活力色彩
    '#FF6B6B': '活力红',
    '#4ECDC4': '薄荷绿',
    '#45B7D1': '天空蓝',
    '#96CEB4': '清新绿',
    '#FFEAA7': '柠檬黄',
    '#DDA0DD': '淡紫色',
    // 专业色调
    '#6C5CE7': '深紫色',
    '#A29BFE': '浅紫色',
    '#FD79A8': '粉红色',
    '#FDCB6E': '金黄色',
    '#E17055': '珊瑚色',
    '#74B9FF': '亮蓝色',
    // 自然色系
    '#00B894': '翡翠绿',
    '#00CEC9': '青绿色',
    '#E84393': '玫红色',
    '#FF7675': '浅红色',
    '#81ECEC': '浅青色',
    '#A29BFE': '浅紫色'
  };
  return colorNames[color] || '自定义颜色';
};

// 事件处理方法 - 完全复刻事项提醒页面的命名和实现
const editTag = (tag) => {
  editingTag.value = {
    id: tag.id,
    name: tag.name,
    color: tag.color
  };
  showEditTagDialog.value = true;
};

const deleteTag = async (tagId) => {
  const tag = petTags.value.find(t => t.id === tagId);
  if (!tag) return;

  try {
    await ElMessageBox.confirm(
      `确定要删除标签 "${tag.name}" 吗？此操作不可恢复。`,
      '确认删除',
      {
        confirmButtonText: '确定删除',
        cancelButtonText: '取消',
        type: 'warning',
      }
    );

    // 先删除关联关系
    const { error: relationError } = await supabase
      .from('pet_tag_relations')
      .delete()
      .eq('pet_id', props.petId)
      .eq('tag_id', tagId);

    if (relationError) throw relationError;

    // 检查是否还有其他宠物使用这个标签
    const { data: otherRelations, error: checkError } = await supabase
      .from('pet_tag_relations')
      .select('id')
      .eq('tag_id', tagId);

    if (checkError) throw checkError;

    // 如果没有其他宠物使用，删除标签本身
    if (!otherRelations || otherRelations.length === 0) {
      const { error: deleteTagError } = await supabase
        .from('pet_tags')
        .delete()
        .eq('id', tagId);

      if (deleteTagError) throw deleteTagError;
    }

    ElMessage.success(`标签 "${tag.name}" 删除成功！`);
    await fetchPetTags();
    emit('tags-updated', petTags.value.map(tag => tag.name));
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除标签失败:', error);
      ElMessage.error('删除标签失败: ' + error.message);
    }
  }
};

const resetAddForm = () => {
  newTag.value = {
    name: '',
    color: '#409EFF'
  };
};

const resetEditForm = () => {
  editingTag.value = {
    id: null,
    name: '',
    color: '#409EFF'
  };
};

// 添加标签
const handleAddTag = async () => {
  const tagName = newTag.value.name.trim();
  if (!tagName) {
    ElMessage.warning('标签名称不能为空');
    return;
  }

  // 检查标签名称是否已存在
  const existingTag = petTags.value.find(tag => tag.name === tagName);
  if (existingTag) {
    ElMessage.warning('标签名称已存在');
    return;
  }

  adding.value = true;
  try {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) throw new Error('用户未登录');

    let tagId;
    let tagColor = newTag.value.color;

    const { data: existingTagArray, error: existingTagError } = await supabase
      .from('pet_tags')
      .select('*')
      .eq('user_id', user.id)
      .eq('name', tagName);

    if (existingTagError) {
      console.error('handleAddTag: 检查现有标签错误:', existingTagError);
      throw existingTagError;
    }

    const existingTag = existingTagArray && existingTagArray.length > 0 ? existingTagArray[0] : null;

    if (existingTag) {
      tagId = existingTag.id;
      tagColor = existingTag.color;
      // 检查是否已经关联到当前宠物
      if (petTags.value.some(tag => tag.name === tagName)) {
        ElMessage.warning(`标签 "${tagName}" 已存在于当前宠物`);
        return;
      }
    } else {
      const tagToInsert = {
        user_id: user.id,
        name: tagName,
        color: tagColor,
        is_active: true,
        sort_index: petTags.value.length
      };

      const { data: newTagResult, error: createError } = await supabase
        .from('pet_tags')
        .insert(tagToInsert)
        .select('id');

      if (createError) {
        console.error('handleAddTag: 插入新标签错误:', createError);
        throw createError;
      }
      tagId = newTagResult[0].id;
    }

    // 获取当前宠物的标签数量，用于设置新标签的排序索引
    const { count } = await supabase
      .from('pet_tag_relations')
      .select('*', { count: 'exact', head: true })
      .eq('pet_id', props.petId);

    const { error: addRelationError } = await supabase
      .from('pet_tag_relations')
      .insert({
        pet_id: props.petId,
        tag_id: tagId,
        sort_index: count || 0
      });

    if (addRelationError) {
      if (addRelationError.code === '23505') {
        ElMessage.warning(`标签 "${tagName}" 已存在于当前宠物！`);
      } else {
        console.error('handleAddTag: 添加关系错误:', addRelationError);
        throw addRelationError;
      }
    }

    ElMessage.success(`标签 "${tagName}" 添加成功！`);
    showAddTagDialog.value = false;
    resetAddForm();
    await fetchPetTags();
    emit('tags-updated', petTags.value.map(tag => tag.name));
  } catch (error) {
    console.error('添加标签失败:', error);
    ElMessage.error('添加标签失败: ' + error.message);
  } finally {
    adding.value = false;
  }
};



const handleSaveEdit = async () => {
  const tagName = editingTag.value.name.trim();
  if (!tagName) {
    ElMessage.warning('标签名称不能为空');
    return;
  }

  // 检查标签名称是否已存在（排除当前编辑的标签）
  const existingTag = petTags.value.find(tag =>
    tag.name === tagName && tag.id !== editingTag.value.id
  );
  if (existingTag) {
    ElMessage.warning('标签名称已存在');
    return;
  }

  editing.value = true;
  try {
    const { error } = await supabase
      .from('pet_tags')
      .update({
        name: tagName,
        color: editingTag.value.color
      })
      .eq('id', editingTag.value.id);

    if (error) throw error;

    ElMessage.success('标签更新成功！');
    showEditTagDialog.value = false;
    resetEditForm();
    await fetchPetTags();
    emit('tags-updated', petTags.value.map(tag => tag.name));
  } catch (error) {
    console.error('更新标签失败:', error);
    ElMessage.error('更新标签失败: ' + error.message);
  } finally {
    editing.value = false;
  }
};





// 拖拽事件处理 - 完全复刻事项提醒页面的实现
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
    // 更新所有标签关系的排序索引
    const updates = petTags.value.map((tag, index) => ({
      pet_id: props.petId,
      tag_id: tag.id,
      sort_index: index
    }));

    // 批量更新排序 - 更新pet_tag_relations表中的sort_index
    for (const update of updates) {
      const { error } = await supabase
        .from('pet_tag_relations')
        .update({ sort_index: update.sort_index })
        .eq('pet_id', update.pet_id)
        .eq('tag_id', update.tag_id);

      if (error) throw error;
    }

    ElMessage.success('标签排序已更新');
  } catch (error) {
    console.error('更新标签排序失败:', error);
    ElMessage.error('更新标签排序失败: ' + error.message);
    // 重新获取数据以恢复原始顺序
    await fetchPetTags();
  }
};

// 获取宠物标签
const fetchPetTags = async () => {
  if (!props.petId) {
    petTags.value = [];
    return;
  }

  try {
    const { data, error } = await supabase
      .from('pet_tag_relations')
      .select(`
        tag_id,
        sort_index,
        pet_tags (
          id,
          name,
          color,
          is_active,
          created_at
        )
      `)
      .eq('pet_id', props.petId)
      .order('sort_index', { ascending: true });

    if (error) throw error;

    petTags.value = data?.map(relation => ({
      id: relation.pet_tags.id,
      name: relation.pet_tags.name,
      color: relation.pet_tags.color,
      created_at: relation.pet_tags.created_at,
      sort_index: relation.sort_index // 使用关系表中的sort_index
    })) || [];

  } catch (error) {
    console.error('获取宠物标签失败:', error);
    ElMessage.error('获取宠物标签失败: ' + error.message);
  }
};

// 生命周期钩子
onMounted(() => {
  fetchPetTags();
});

// 监听petId变化
watch(() => props.petId, () => {
  if (props.petId) {
    fetchPetTags();
  } else {
    petTags.value = [];
  }
}, { immediate: true });
</script>

<style scoped lang="scss">
// 简化的标签分类容器样式
.category-tags-container {
  display: flex;
  flex-wrap: wrap;
  gap: 12px;
  align-items: center;
  padding: 20px;

  .filter-label {
    font-size: 16px;
    font-weight: 500;
    color: #303133;
    margin-right: 8px;
  }

  .draggable-container {
    display: flex;
    flex-wrap: wrap;
    gap: 12px;
  }
}

// 拖拽样式 - 完全复刻事项提醒页面的拖拽交互效果
.draggable-item {
  display: inline-block;
  cursor: move;
  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);

  &:hover {
    cursor: grab;
  }

  &:active {
    cursor: grabbing;
  }
}

// 拖拽状态样式
.is-dragging {
  transform: rotate(5deg) scale(1.05) !important;
  z-index: 1000 !important;
  box-shadow: 0 8px 25px rgba(0, 0, 0, 0.2) !important;
  cursor: grabbing !important;
}

// 拖拽时的幽灵元素样式
.ghost {
  opacity: 0.5;
  background: linear-gradient(135deg, #c8ebfb 0%, #e3f2fd 100%) !important;
  border: 2px dashed #409EFF !important;
  transform: scale(0.95);
  color: #409EFF !important;
}

// 拖拽时隐藏操作按钮
.is-dragging .tag-actions {
  display: none !important;
}

// 对话框样式 - 参考TypeManagementDialog的样式
:deep(.tag-dialog-modal) {
  z-index: 3000 !important;
}

:deep(.el-dialog) {
  z-index: 3000 !important;
  --el-dialog-border-radius: 12px;
}

:deep(.el-overlay) {
  z-index: 2999 !important;
}

// 对话框内容样式
.dialog-content {
  padding: 0;
}

// 表单区域
.form-section {
  margin-bottom: 24px;
}

.form-label {
  display: block;
  font-size: 14px;
  font-weight: 500;
  color: #303133;
  margin-bottom: 8px;
}

.required-star {
  color: #F56C6C;
  margin-right: 4px;
}

.name-input {
  width: 100%;
}

// 当前颜色预览
.current-color-preview {
  display: flex;
  align-items: center;
  gap: 12px;
  margin-bottom: 16px;
  padding: 12px;
  background: #f8f9fa;
  border-radius: 8px;
  border: 1px solid #e4e7ed;
}

.color-display {
  width: 32px;
  height: 32px;
  border-radius: 6px;
  border: 2px solid #fff;
  box-shadow: 0 2px 4px rgba(0, 0, 0, 0.1);
  flex-shrink: 0;
}

.color-info {
  flex: 1;
  font-size: 13px;
  color: #606266;
}

.custom-picker {
  flex-shrink: 0;
}

// 颜色调色板
.color-palette {
  background: #ffffff;
  border-radius: 8px;
  border: 1px solid #e4e7ed;
  padding: 16px;
}

.palette-grid {
  display: grid;
  grid-template-columns: repeat(6, 1fr);
  gap: 8px;
  justify-items: center;
}

.color-button {
  width: 36px;
  height: 36px;
  border-radius: 50%;
  border: 2px solid transparent;
  cursor: pointer;
  transition: all 0.3s ease;
  position: relative;
  display: flex;
  align-items: center;
  justify-content: center;
  box-shadow: 0 2px 4px rgba(0, 0, 0, 0.1);
  background: none;
  outline: none;
}

.color-button:hover {
  transform: scale(1.1);
  box-shadow: 0 4px 8px rgba(0, 0, 0, 0.15);
}

.color-button.active {
  border-color: #409EFF;
  transform: scale(1.1);
  box-shadow: 0 0 0 2px rgba(64, 158, 255, 0.3);
}

.check-icon {
  color: #fff;
  font-size: 16px;
  font-weight: bold;
  text-shadow: 0 1px 2px rgba(0, 0, 0, 0.5);
}

// 响应式设计
@media (max-width: 768px) {
  .category-tags-container {
    padding: 16px;
    gap: 8px;

    .draggable-container {
      gap: 8px;
    }
  }
}

@media (max-width: 480px) {
  .category-tags-container {
    padding: 12px;
    gap: 6px;

    .draggable-container {
      gap: 6px;
    }
  }
}
</style>