<template>
  <div class="photo-album-view">
    <div v-if="!currentPetId" class="no-pet-selected">
      <el-empty description="请先在左侧选择一个宠物以查看或上传照片"></el-empty>
    </div>
    <div v-else>
      <div class="album-actions">
        <el-button type="primary" @click="openUploadDialog">
          <el-icon><Plus /></el-icon>
          上传照片
        </el-button>
        <el-button 
          v-if="selectedPhotos.length > 0" 
          type="danger" 
          @click="batchDeletePhotos"
        >
          <el-icon><Delete /></el-icon>
          删除选中 ({{ selectedPhotos.length }})
        </el-button>
        <el-button 
          v-if="photos.length > 0" 
          @click="toggleSelectAll"
        >
          {{ isAllSelected ? '取消全选' : '全选' }}
        </el-button>
      </div>

      <!-- 按日期分组垂直排列照片 -->
      <div v-if="groupedPhotos.length > 0" class="photo-timeline">
        <div v-for="(group, index) in groupedPhotos" :key="index" class="date-group">
          <div class="date-header">{{ group.date }}</div>
          <div class="photos-container">
            <el-card 
              v-for="photo in group.photos" 
              :key="photo.id" 
              :body-style="{ padding: '0px' }" 
              class="photo-card"
            >
              <div class="photo-header">
                <el-checkbox-group v-model="selectedPhotos">
                  <el-checkbox 
                    :value="photo.id"
                    class="photo-checkbox"
                  />
                </el-checkbox-group>
              </div>
              <el-image 
                :src="photo.url" 
                class="image" 
                style="width: 100%; height: 200px; display: block;" 
                fit="cover" 
                :preview-src-list="[photo.url]"
              >
                <template #error>
                  <div class="image-slot" style="display: flex; justify-content: center; align-items: center; width: 100%; height: 100%; background: #f5f7fa; color: #909399;">
                    加载失败
                  </div>
                </template>
              </el-image>
              <div style="padding: 14px;">
                <span>{{ photo.name || '无描述' }}</span>
                <div class="bottom clearfix" style="margin-top: 10px; display: flex; justify-content: space-between; align-items: center;">
                  <time class="time" style="font-size: 12px; color: #999;" :title="formatFullDateTime(photo.created_at)">{{ formatTime(photo.created_at) }}</time>
                  <el-button type="danger" link class="button" @click="deletePhoto(photo)">删除</el-button>
                </div>
              </div>
            </el-card>
          </div>
        </div>
      </div>
      <el-empty v-else description="还没有照片，快去上传吧！"></el-empty>

      <el-dialog v-model="showUploadDialog" title="上传新照片" width="500px" @closed="resetNewPhotoForm">
        <el-form :model="newPhoto" label-width="80px">
          <el-form-item label="照片">
            <el-upload
              ref="uploadRef"
              action="#" 
              list-type="picture-card"
              :limit="1"
              :auto-upload="false"
              :on-change="handleFileChange"
              :on-remove="handleRemoveFile"
              :file-list="newPhoto.fileList"
            >
              <el-icon><Plus /></el-icon>
              <template #tip>
                <div class="el-upload__tip">
                  只能上传一张照片，新照片会覆盖旧选择。
                </div>
              </template>
            </el-upload>
          </el-form-item>
          <el-form-item label="描述">
            <el-input v-model="newPhoto.caption" placeholder="输入照片描述" type="textarea" :rows="2"></el-input>
          </el-form-item>
        </el-form>
        <template #footer>
          <span class="dialog-footer">
            <el-button @click="showUploadDialog = false">取消</el-button>
            <el-button type="primary" @click="uploadPhoto">上传</el-button>
          </span>
        </template>
      </el-dialog>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, inject, watch, computed } from 'vue';
import { ElMessage, ElMessageBox, ElUpload } from 'element-plus';
import { Plus, Delete } from '@element-plus/icons-vue';

const supabase = inject('supabase');
const photos = ref([]);
const showUploadDialog = ref(false);
const selectedPhotos = ref([]);
const newPhoto = ref({
  fileList: [], // 用于 el-upload
  caption: '',
  // url 和 date 会从数据库获取或在上传后设置
});
const uploadRef = ref(null); // Ref for el-upload component

const currentPetId = ref(localStorage.getItem('currentPetId'));
const BUCKET_NAME = 'pet-media'; // Supabase Storage Bucket Name

const formatDate = (dateStr) => {
  if (!dateStr) return '';
  return new Date(dateStr).toLocaleDateString();
};

// 格式化完整日期时间（用于悬浮显示）
const formatFullDateTime = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  return date.toLocaleString(); // 显示完整的日期和时间
};

// 格式化时间（仅显示时间部分）
const formatTime = (dateStr) => {
  if (!dateStr) return '';
  const date = new Date(dateStr);
  return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
};

// 计算属性：是否全选
const isAllSelected = computed(() => {
  return photos.value.length > 0 && selectedPhotos.value.length === photos.value.length;
});

// 计算属性：按日期分组的照片
const groupedPhotos = computed(() => {
  const groups = {};
  
  // 按日期分组照片
  photos.value.forEach(photo => {
    const dateKey = formatDate(photo.created_at);
    if (!groups[dateKey]) {
      groups[dateKey] = [];
    }
    groups[dateKey].push(photo);
  });
  
  // 转换为数组并按日期降序排序
  return Object.keys(groups)
    .sort((a, b) => new Date(b) - new Date(a))
    .map(date => ({
      date,
      photos: groups[date]
    }));
});

// 切换全选状态
const toggleSelectAll = () => {
  if (isAllSelected.value) {
    selectedPhotos.value = [];
  } else {
    selectedPhotos.value = photos.value.map(photo => photo.id);
  }
};

// 批量删除照片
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

    // 获取要删除的照片信息
    const photosToDelete = photos.value.filter(photo => selectedPhotos.value.includes(photo.id));
    
    // 批量删除存储文件
    const pathsToDelete = photosToDelete.map(photo => photo.storage_path).filter(Boolean);
    if (pathsToDelete.length > 0) {
      const { error: storageError } = await supabase.storage
        .from(BUCKET_NAME)
        .remove(pathsToDelete);
      
      if (storageError) {
        console.warn('删除存储文件时出现错误:', storageError.message);
      }
    }

    // 批量删除数据库记录
    const { error: dbError } = await supabase
      .from('photos')
      .delete()
      .in('id', selectedPhotos.value);

    if (dbError) throw dbError;

    ElMessage.success(`成功删除 ${selectedPhotos.value.length} 张照片`);
    selectedPhotos.value = [];
    fetchPhotos();
  } catch (error) {
    if (error !== 'cancel') {
      console.error('批量删除照片失败:', error.message);
      ElMessage.error('批量删除照片失败: ' + error.message);
    }
  }
};

const fetchPhotos = async () => {
  if (!currentPetId.value) {
    photos.value = [];
    return;
  }
  try {
    const { data: photoRecords, error: fetchError } = await supabase
      .from('photos')
      .select('*')
      .eq('pet_id', currentPetId.value)
      .order('created_at', { ascending: false });

    if (fetchError) throw fetchError;

    const photosWithUrls = photoRecords.map((photo) => {
      return { 
        ...photo, 
        date: formatDate(photo.created_at) 
      };
    });
    photos.value = photosWithUrls;

  } catch (error) {
    console.error('获取照片列表失败:', error.message);
    ElMessage.error('获取照片列表失败: ' + error.message);
    photos.value = [];
  }
};

const openUploadDialog = () => {
  resetNewPhotoForm();
  showUploadDialog.value = true;
};

const handleFileChange = (uploadFile, uploadFiles) => {
  newPhoto.value.fileList = uploadFiles;
};

const handleRemoveFile = (uploadFile, uploadFiles) => {
  newPhoto.value.fileList = uploadFiles;
};

const uploadPhoto = async () => {
  if (!currentPetId.value) {
    ElMessage.error('请先选择一个宠物');
    return;
  }
  if (newPhoto.value.fileList.length === 0) {
    ElMessage.error('请选择要上传的照片');
    return;
  }

  const file = newPhoto.value.fileList[0].raw; // 获取原始文件
  if (!file) {
    ElMessage.error('无法获取文件');
    return;
  }

  // 生成安全的文件名，避免中文字符问题
  const fileExt = file.name.split('.').pop() || 'jpg';
  const safeFileName = `${currentPetId.value}_${Date.now()}.${fileExt}`;
  const filePath = `${currentPetId.value}/${safeFileName}`;

  try {
    // 1. 上传到 Supabase Storage，明确指定Content-Type
    const { data: uploadData, error: uploadError } = await supabase.storage
      .from(BUCKET_NAME)
      .upload(filePath, file, {
        contentType: file.type,
        cacheControl: '3600',
        upsert: false
      });

    if (uploadError) throw uploadError;
    if (!uploadData || !uploadData.path) throw new Error('上传成功但未返回路径');

    // 2. 获取公开URL
    const { data: { publicUrl } } = supabase.storage
      .from(BUCKET_NAME)
      .getPublicUrl(uploadData.path);

    // 3. 将元数据保存到数据库
    const { error: dbError } = await supabase
      .from('photos')
      .insert({
        pet_id: currentPetId.value,
        url: publicUrl,
        name: newPhoto.value.caption || file.name,
        size: file.size,
        type: file.type,
        storage_path: uploadData.path,
        // created_at 会自动生成
      });

    if (dbError) throw dbError;

    ElMessage.success('照片上传成功！');
    showUploadDialog.value = false;
    fetchPhotos(); // 重新获取列表
  } catch (error) {
    console.error('上传照片失败:', error.message);
    ElMessage.error('上传照片失败: ' + error.message);
    // 如果数据库插入失败，但文件已上传，可能需要考虑删除已上传的文件
  }
};

const deletePhoto = async (photo) => {
  if (!photo || !photo.id || !photo.storage_path) {
    ElMessage.error('照片信息不完整，无法删除');
    return;
  }

  try {
    await ElMessageBox.confirm(`确定要删除这张照片吗？`, '提示', {
      confirmButtonText: '确定',
      cancelButtonText: '取消',
      type: 'warning',
    });

    // 1. 从 Supabase Storage 删除文件
    const { error: storageError } = await supabase.storage
      .from(BUCKET_NAME)
      .remove([photo.storage_path]);
    
    if (storageError) {
        // 即便存储删除失败，也尝试删除数据库记录，或者根据策略处理
        console.warn('从Storage删除照片文件失败:', storageError.message);
    }

    // 2. 从数据库删除记录
    const { error: dbError } = await supabase
      .from('photos')
      .delete()
      .eq('id', photo.id);

    if (dbError) throw dbError;

    ElMessage.success('照片删除成功！');
    fetchPhotos(); // 重新获取列表
  } catch (error) {
    if (error !== 'cancel') {
      console.error('删除照片失败:', error.message);
      ElMessage.error('删除照片失败: ' + error.message);
    }
  }
};

const resetNewPhotoForm = () => {
  newPhoto.value.caption = '';
  newPhoto.value.fileList = [];
  if (uploadRef.value) {
    uploadRef.value.clearFiles(); // 清除 el-upload 的文件列表
  }
};

const handleCurrentPetChanged = (event) => {
  currentPetId.value = event.detail.petId;
  fetchPhotos();
};

onMounted(() => {
  fetchPhotos();
  window.addEventListener('currentPetChanged', handleCurrentPetChanged, { passive: true });
});

import { onBeforeUnmount } from 'vue';
onBeforeUnmount(() => {
  window.removeEventListener('currentPetChanged', handleCurrentPetChanged);
});

</script>

<style scoped>
.photo-album-view {
  padding: 20px;
}

.album-actions {
  display: flex;
  gap: 10px;
  margin-bottom: 20px;
  align-items: center;
}

.photo-header {
  position: absolute;
  top: 8px;
  left: 8px;
  z-index: 10;
  background: rgba(255, 255, 255, 0.9);
  border-radius: 4px;
  padding: 4px;
}

.photo-checkbox {
  margin: 0;
}

/* 时间线样式 */
.photo-timeline {
  display: flex;
  flex-direction: column;
  gap: 30px;
}

.date-group {
  display: flex;
  flex-direction: column;
  gap: 15px;
}

.date-header {
  font-size: 18px;
  font-weight: bold;
  padding: 10px 0;
  border-bottom: 1px solid #ebeef5;
  margin-bottom: 10px;
}

.photos-container {
  display: flex;
  flex-wrap: wrap;
  gap: 20px;
}

.photo-card {
  width: 300px;
  position: relative;
  transition: all 0.3s ease;
}

.photo-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
}
</style>