<template>
  <div class="pet-notes-editor">
    <!-- 备注内容区域 -->
    <div class="notes-container">
      <!-- 显示模式 -->
      <div v-if="!isEditing" class="notes-display-area">
        <div v-if="displayNotes" class="notes-content" @click="startEdit">
          <div class="notes-text" v-html="formattedNotes"></div>
          <div class="edit-hint">
            <el-icon class="edit-icon"><Edit /></el-icon>
            <span>点击编辑备注</span>
          </div>
        </div>
        <div v-else class="empty-notes" @click="startEdit">
          <div class="empty-content">
            <el-icon class="empty-icon"><EditPen /></el-icon>
            <p class="empty-text">暂无备注</p>
            <p class="empty-hint">点击添加宠物备注信息</p>
          </div>
        </div>
      </div>

      <!-- 编辑模式 -->
      <div v-else class="notes-edit-area">
        <div class="edit-header">
          <span class="edit-title">编辑备注</span>
          <div class="edit-actions">
            <el-button
              type="primary"
              size="small"
              @click="saveNotes"
              :loading="saving"
              :icon="Check"
            >
              保存
            </el-button>
            <el-button
              size="small"
              @click="cancelEdit"
              :icon="Close"
            >
              取消
            </el-button>
          </div>
        </div>

        <el-input
          v-model="editingNotes"
          type="textarea"
          placeholder="请输入宠物备注信息...&#10;&#10;支持的格式：&#10;- 使用 **文字** 表示粗体&#10;- 使用 *文字* 表示斜体&#10;- 使用换行分段&#10;- 支持表情符号 😊"
          :rows="6"
          maxlength="1000"
          show-word-limit
          resize="vertical"
          class="notes-textarea"
          ref="textareaRef"
        />

        <div class="edit-tips">
          <div class="tip-item">
            <el-icon class="tip-icon"><InfoFilled /></el-icon>
            <span class="tip-text">支持简单的 Markdown 格式：<strong>**粗体**</strong>、<em>*斜体*</em></span>
          </div>
          <div class="tip-item">
            <el-icon class="tip-icon"><Star /></el-icon>
            <span class="tip-text">按 Ctrl+Enter 快速保存</span>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, watch, inject, nextTick, onMounted } from 'vue'
import { ElMessage } from 'element-plus'
import { Edit, Check, Close, InfoFilled, EditPen, Star } from '@element-plus/icons-vue'
import { supabase } from '@/utils/supabase'

// Props
const props = defineProps({
  petId: {
    type: String,
    required: true
  },
  notes: {
    type: String,
    default: ''
  }
})

// Emits
const emit = defineEmits(['notesUpdated'])

// 响应式数据
const isEditing = ref(false)
const saving = ref(false)
const editingNotes = ref('')
const originalNotes = ref('')
const textareaRef = ref(null)

// 计算属性
const displayNotes = computed(() => {
  return props.notes && props.notes.trim()
})

const formattedNotes = computed(() => {
  if (!displayNotes.value) return ''
  
  let formatted = props.notes
    // 转义 HTML 特殊字符
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    // 处理 Markdown 格式
    .replace(/\*\*(.*?)\*\*/g, '<strong>$1</strong>') // 粗体
    .replace(/\*(.*?)\*/g, '<em>$1</em>') // 斜体
    // 处理换行
    .replace(/\n/g, '<br>')
  
  return formatted
})

// 方法
const startEdit = async () => {
  isEditing.value = true
  editingNotes.value = props.notes || ''
  originalNotes.value = props.notes || ''

  // 等待DOM更新后聚焦到文本框
  await nextTick()
  if (textareaRef.value) {
    textareaRef.value.focus()
  }
}

const cancelEdit = () => {
  isEditing.value = false
  editingNotes.value = originalNotes.value
}

const saveNotes = async () => {
  if (!props.petId) {
    ElMessage.error('宠物ID不能为空')
    return
  }
  
  try {
    saving.value = true
    
    // 更新数据库中的备注
    const { error } = await supabase
      .from('pets')
      .update({ notes: editingNotes.value.trim() || null })
      .eq('id', props.petId)
    
    if (error) throw error
    
    // 更新成功
    isEditing.value = false
    originalNotes.value = editingNotes.value
    
    ElMessage.success('备注保存成功')
    emit('notesUpdated', editingNotes.value)
  } catch (error) {
    console.error('保存备注失败:', error)
    ElMessage.error('保存备注失败: ' + error.message)
  } finally {
    saving.value = false
  }
}

// 键盘事件处理
const handleKeydown = (event) => {
  // Ctrl+Enter 快速保存
  if (event.ctrlKey && event.key === 'Enter') {
    event.preventDefault()
    saveNotes()
  }
  // Esc 取消编辑
  if (event.key === 'Escape') {
    event.preventDefault()
    cancelEdit()
  }
}

// 组件挂载时添加键盘事件监听
onMounted(() => {
  document.addEventListener('keydown', handleKeydown)
})

// 监听 props.notes 变化
watch(() => props.notes, (newNotes) => {
  if (!isEditing.value) {
    originalNotes.value = newNotes || ''
  }
}, { immediate: true })

// 监听宠物ID变化
watch(() => props.petId, () => {
  if (isEditing.value) {
    cancelEdit()
  }
})
</script>

<style scoped lang="scss">
.pet-notes-editor {
  .notes-container {
    position: relative;
  }

  // 显示模式样式
  .notes-display-area {
    .notes-content {
      position: relative;
      padding: 20px;
      background: linear-gradient(135deg, #f8f9fa 0%, #ffffff 100%);
      border-radius: 16px;
      border: 2px solid #e5e7eb;
      cursor: pointer;
      transition: all 0.3s ease;
      min-height: 120px;

      &:hover {
        border-color: #409EFF;
        box-shadow: 0 8px 25px rgba(64, 158, 255, 0.15);
        transform: translateY(-2px);

        .edit-hint {
          opacity: 1;
          transform: translateY(0);
        }
      }

      .notes-text {
        line-height: 1.8;
        color: #303133;
        font-size: 15px;
        margin-bottom: 12px;

        // Markdown 样式
        :deep(strong) {
          font-weight: 600;
          color: #409eff;
          background: linear-gradient(135deg, rgba(64, 158, 255, 0.1) 0%, rgba(64, 158, 255, 0.05) 100%);
          padding: 2px 6px;
          border-radius: 4px;
        }

        :deep(em) {
          font-style: italic;
          color: #67c23a;
          background: linear-gradient(135deg, rgba(103, 194, 58, 0.1) 0%, rgba(103, 194, 58, 0.05) 100%);
          padding: 2px 4px;
          border-radius: 4px;
        }
      }

      .edit-hint {
        position: absolute;
        bottom: 12px;
        right: 16px;
        display: flex;
        align-items: center;
        gap: 6px;
        color: #909399;
        font-size: 13px;
        opacity: 0;
        transform: translateY(10px);
        transition: all 0.3s ease;

        .edit-icon {
          font-size: 14px;
        }
      }
    }

    .empty-notes {
      display: flex;
      align-items: center;
      justify-content: center;
      min-height: 120px;
      background: linear-gradient(135deg, #f8f9fa 0%, #ffffff 100%);
      border: 2px dashed #d1d5db;
      border-radius: 16px;
      cursor: pointer;
      transition: all 0.3s ease;

      &:hover {
        border-color: #409EFF;
        background: linear-gradient(135deg, #f0f9ff 0%, #e0f2fe 100%);
        transform: translateY(-2px);
        box-shadow: 0 8px 25px rgba(64, 158, 255, 0.1);

        .empty-content {
          transform: scale(1.05);
        }
      }

      .empty-content {
        text-align: center;
        transition: transform 0.3s ease;

        .empty-icon {
          font-size: 32px;
          color: #d1d5db;
          margin-bottom: 12px;
        }

        .empty-text {
          font-size: 16px;
          font-weight: 500;
          color: #6b7280;
          margin: 0 0 8px 0;
        }

        .empty-hint {
          font-size: 13px;
          color: #9ca3af;
          margin: 0;
        }
      }
    }
  }

  // 编辑模式样式
  .notes-edit-area {
    .edit-header {
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 16px;

      .edit-title {
        font-size: 16px;
        font-weight: 600;
        color: #303133;
      }

      .edit-actions {
        display: flex;
        gap: 8px;
      }
    }

    .notes-textarea {
      margin-bottom: 12px;

      :deep(.el-textarea__inner) {
        font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif;
        line-height: 1.6;
        font-size: 14px;
        border-radius: 8px;
        transition: all 0.3s ease;

        &:focus {
          border-color: #409EFF;
          box-shadow: 0 0 0 2px rgba(64, 158, 255, 0.1);
        }

        &::placeholder {
          color: #a8abb2;
          line-height: 1.5;
        }
      }
    }

    .edit-tips {
      display: flex;
      flex-direction: column;
      gap: 6px;

      .tip-item {
        display: flex;
        align-items: center;
        gap: 6px;
        padding: 6px 10px;
        background: #f8f9fa;
        border-radius: 6px;
        border: 1px solid #e5e7eb;

        .tip-icon {
          color: #409EFF;
          font-size: 12px;
          flex-shrink: 0;
        }

        .tip-text {
          font-size: 12px;
          color: #606266;
          line-height: 1.4;

          strong, em {
            font-weight: 600;
            color: #409EFF;
          }
        }
      }
    }
  }
}

// 响应式设计
@media (max-width: 768px) {
  .pet-notes-editor {
    .notes-header {
      flex-direction: column;
      align-items: flex-start;
      gap: 8px;
      
      .edit-actions {
        width: 100%;
        justify-content: flex-end;
      }
    }
    
    .notes-content {
      .notes-edit {
        .notes-textarea {
          :deep(.el-textarea__inner) {
            font-size: 14px;
          }
        }
      }
    }
  }

  // 响应式设计
  @media (max-width: 768px) {
    .notes-display-area {
      .notes-content {
        padding: 16px;
        min-height: 100px;

        .notes-text {
          font-size: 14px;
          margin-bottom: 8px;
        }

        .edit-hint {
          bottom: 8px;
          right: 12px;
          font-size: 12px;
        }
      }

      .empty-notes {
        min-height: 100px;

        .empty-content {
          .empty-icon {
            font-size: 28px;
            margin-bottom: 8px;
          }

          .empty-text {
            font-size: 15px;
          }

          .empty-hint {
            font-size: 12px;
          }
        }
      }
    }

    .notes-edit-area {
      .edit-header {
        margin-bottom: 12px;

        .edit-title {
          font-size: 15px;
        }

        .edit-actions {
          gap: 6px;

          .el-button {
            padding: 6px 12px;
            font-size: 13px;
          }
        }
      }

      .notes-textarea {
        :deep(.el-textarea__inner) {
          font-size: 13px;
        }
      }

      .edit-tips {
        .tip-item {
          padding: 5px 8px;

          .tip-text {
            font-size: 11px;
          }
        }
      }
    }
  }

  @media (max-width: 480px) {
    .notes-edit-area {
      .edit-header {
        flex-direction: column;
        gap: 8px;
        align-items: stretch;

        .edit-actions {
          justify-content: center;
        }
      }
    }
  }
}
</style>