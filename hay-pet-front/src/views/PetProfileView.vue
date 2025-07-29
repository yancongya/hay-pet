<template>
  <div class="pet-profile-view">
    <!-- 空状态 -->
    <div v-if="!currentPetId" class="empty-state">
      <el-empty description="请先在左侧选择或添加一个宠物">
        <template #image>
          <div class="empty-icon">
            <el-icon :size="80" color="#d3d3d3"><UserFilled /></el-icon>
          </div>
        </template>
      </el-empty>
    </div>

    <!-- 主要内容 -->
    <div v-else class="profile-container">
      <!-- 整页骨架屏 -->
      <div v-if="loading" class="page-skeleton">
        <el-skeleton animated>
          <template #template>
            <!-- 标题栏骨架屏 -->
            <div class="skeleton-header">
              <div class="skeleton-header-content">
                <div class="skeleton-header-text">
                  <el-skeleton-item variant="text" style="width: 120px; height: 32px; margin-bottom: 8px;" />
                  <el-skeleton-item variant="text" style="width: 200px; height: 16px;" />
                </div>
                <div class="skeleton-header-avatar">
                  <el-skeleton-item variant="circle" style="width: 80px; height: 80px;" />
                  <el-skeleton-item variant="text" style="width: 60px; height: 16px; margin-top: 8px;" />
                </div>
              </div>
            </div>

            <!-- 统计卡片骨架屏 -->
            <div class="skeleton-stats">
              <div v-for="i in 3" :key="i" class="skeleton-stat-card">
                <div class="skeleton-stat-icon">
                  <el-skeleton-item variant="circle" style="width: 48px; height: 48px;" />
                </div>
                <div class="skeleton-stat-content">
                  <el-skeleton-item variant="text" style="width: 80px; height: 16px; margin-bottom: 8px;" />
                  <el-skeleton-item variant="text" style="width: 120px; height: 24px; margin-bottom: 4px;" />
                  <el-skeleton-item variant="text" style="width: 100px; height: 16px;" />
                </div>
              </div>
            </div>

            <!-- 面板骨架屏 -->
            <div class="skeleton-panels">
              <div v-for="i in 3" :key="i" class="skeleton-panel">
                <div class="skeleton-panel-header">
                  <el-skeleton-item variant="text" style="width: 120px; height: 20px;" />
                  <el-skeleton-item variant="text" style="width: 200px; height: 14px; margin-top: 4px;" />
                </div>
                <div class="skeleton-panel-content">
                  <el-skeleton-item variant="rect" style="width: 100%; height: 120px; border-radius: 8px;" />
                </div>
              </div>
            </div>
          </template>
        </el-skeleton>
      </div>

      <!-- 实际页面内容 -->
      <div v-else class="page-content">
        <!-- 页面标题栏 - 带头像的自定义布局 -->
        <div class="profile-header">
        <div class="header-content">
          <div class="header-text">
            <h1 class="page-title">宠物档案</h1>
            <p class="page-subtitle">管理您的宠物基本信息</p>
          </div>
          <div class="header-avatar">
            <div class="avatar-container">
              <div class="avatar-wrapper">
                <el-avatar
                  :size="80"
                  :src="getAvatarUrl(pet.avatar_url)"
                  :icon="UserFilled"
                  class="pet-avatar"
                  @error="handleAvatarError"
                />
                <div class="avatar-overlay">
                  <div class="avatar-upload">
                    <el-button
                      type="primary"
                      size="small"
                      circle
                      @click="triggerImageCropper"
                    >
                      <el-icon><Camera /></el-icon>
                    </el-button>
                  </div>
                </div>
                <input type="file" ref="fileInput" @change="onFileSelected" accept="image/*" style="display: none;" />
              </div>
              <div class="avatar-actions">
                <el-button
                  v-if="pet.avatar_url"
                  type="danger"
                  size="small"
                  @click="removeAvatar"
                  text
                >
                  <el-icon><Delete /></el-icon>
                  删除头像
                </el-button>
              </div>
            </div>
          </div>
        </div>
      </div>

      <!-- 统计信息卡片 -->
      <div class="stats-section">
        <div class="stats-grid">
          <!-- 宠物年龄卡片 - 可点击切换显示单位 -->
          <el-card
            class="stat-card pet-age clickable-stat-card"
            shadow="hover"
            @click="cycleAgeUnit"
          >
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Calendar /></el-icon>
                <div class="cycle-indicator">
                  <el-icon><RefreshRight /></el-icon>
                </div>
              </div>
              <div class="stat-info">
                <div class="stat-label">宠物年龄</div>
                <div class="stat-value">{{ formatAge(calculatedAge, ageUnit) }}</div>
                <div class="stat-date">{{ getAgeUnitLabel(ageUnit) }}</div>
                <div class="cycle-hint">点击切换单位</div>
              </div>
            </div>
          </el-card>

          <!-- 已经签订契约卡片 - 可点击切换时间单位 -->
          <el-card
            class="stat-card contract-duration clickable-stat-card"
            shadow="hover"
            @click="cycleContractUnit"
          >
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Star /></el-icon>
                <div class="cycle-indicator">
                  <el-icon><RefreshRight /></el-icon>
                </div>
              </div>
              <div class="stat-info">
                <div class="stat-label">已经签订契约</div>
                <div class="stat-value">{{ formatContractDuration(contractDuration, contractUnit) }}</div>
                <div class="stat-date">{{ contractDateFormatted }}</div>
                <div class="cycle-hint">点击切换单位</div>
              </div>
            </div>
          </el-card>

          <!-- 生日信息卡片 -->
          <el-card class="stat-card birthday-info" shadow="hover">
            <div class="stat-content">
              <div class="stat-icon">
                <el-icon><Medal /></el-icon>
              </div>
              <div class="stat-info">
                <div class="stat-label">生日信息</div>
                <div class="stat-value">{{ birthdayFormatted }}</div>
                <div class="stat-date">{{ zodiacSign }}</div>
              </div>
            </div>
          </el-card>
        </div>
      </div>

      <!-- 主要内容区域 - 单栏垂直布局 -->
      <div class="profile-content">
        <!-- 基本信息编辑卡片 -->
        <el-card class="profile-card info-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <div class="card-title">
                <el-icon><User /></el-icon>
                基本信息
              </div>
              <div class="card-subtitle">管理宠物的基本档案信息</div>
            </div>
          </template>

          <div class="card-content">
              <!-- 详细信息表单 -->
              <div class="detail-form">
                <div class="form-section">
                  <h4 class="form-section-title">
                    <el-icon><Edit /></el-icon>
                    详细信息
                  </h4>
                  <el-form :model="pet" label-position="top" class="modern-form">
                    <div class="form-grid">
                      <el-form-item label="宠物昵称" required class="form-item">
                        <el-input 
                          v-model="pet.name" 
                          placeholder="请输入宠物昵称" 
                          size="large"
                          class="modern-input"
                          :prefix-icon="UserFilled"
                        />
                      </el-form-item>
                      
                      <el-form-item label="宠物类型" class="form-item">
                        <el-input 
                          v-model="pet.type" 
                          placeholder="例如：猫、狗、兔子" 
                          size="large"
                          class="modern-input"
                          :prefix-icon="Star"
                        />
                      </el-form-item>
                      
                      <el-form-item label="宠物品种" class="form-item">
                        <el-input 
                          v-model="pet.species" 
                          placeholder="例如：拉布拉多、英国短毛猫" 
                          size="large"
                          class="modern-input"
                          :prefix-icon="Medal"
                        />
                      </el-form-item>
                      
                      <el-form-item label="性别" class="form-item">
                        <el-select 
                          v-model="pet.gender" 
                          placeholder="选择性别" 
                          size="large"
                          class="modern-select"
                        >
                          <el-option label="雄性" value="male">
                            <span class="option-content">
                              <el-icon color="#409EFF"><Male /></el-icon>
                              雄性
                            </span>
                          </el-option>
                          <el-option label="雌性" value="female">
                            <span class="option-content">
                              <el-icon color="#F56C6C"><Female /></el-icon>
                              雌性
                            </span>
                          </el-option>
                          <el-option label="未知" value="unknown">
                            <span class="option-content">
                              <el-icon color="#909399"><QuestionFilled /></el-icon>
                              未知
                            </span>
                          </el-option>
                        </el-select>
                      </el-form-item>
                      
                      <el-form-item label="出生日期" class="form-item">
                        <el-date-picker
                          v-model="pet.birth_date"
                          type="date"
                          placeholder="选择日期"
                          format="YYYY-MM-DD"
                          value-format="YYYY-MM-DD"
                          size="large"
                          class="modern-date-picker"
                        />
                      </el-form-item>

                      <el-form-item label="饲养开始日期" class="form-item">
                        <el-date-picker
                          v-model="pet.contract_date"
                          type="date"
                          placeholder="选择开始饲养的日期"
                          format="YYYY-MM-DD"
                          value-format="YYYY-MM-DD"
                          size="large"
                          class="modern-date-picker"
                        />
                      </el-form-item>
                    </div>
                  </el-form>
                </div>
              </div>
            </div>
        </el-card>

        <!-- 标签管理卡片 -->
        <el-card class="profile-card tags-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <div class="card-title">
                <el-icon><Collection /></el-icon>
                标签管理
              </div>
              <div class="card-subtitle">为宠物添加和管理个性化标签</div>
            </div>
          </template>

          <div class="card-content">
            <PetTagsManager
              :pet-id="pet.id"
              @tags-updated="handleTagsUpdated"
              class="tags-manager"
            />
          </div>
        </el-card>
        <!-- 备注信息卡片 -->
        <el-card class="profile-card notes-card" shadow="hover">
          <template #header>
            <div class="card-header">
              <div class="card-title">
                <el-icon><EditPen /></el-icon>
                备注信息
              </div>
              <div class="card-subtitle">记录宠物的详细备注和特殊说明</div>
            </div>
          </template>

          <div class="card-content">
            <PetNotesEditor
              :pet-id="pet.id"
              :notes="pet.notes"
              @notes-updated="handleNotesUpdated"
              class="notes-editor"
            />
          </div>
        </el-card>
      </div>
      </div> <!-- 关闭实际页面内容 -->
    </div>
    
    <!-- 图片裁剪对话框 -->
    <NewImageCropperDialog
      v-model="showImageCropper"
      :imageSrc="selectedImageSrc"
      :aspect-ratio="1"
      @confirm="handleCropConfirm"
      @cancel="handleCropCancel"
    />
  </div>
</template>

<script>
import { ref, computed, onMounted, inject, watch, onBeforeUnmount } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { useRouter, useRoute } from 'vue-router';
import { UserFilled, Upload, Delete, Check, User, Camera, Male, Female, QuestionFilled, Collection, EditPen, Calendar, Star, Medal, Edit, RefreshRight } from '@element-plus/icons-vue';
import PetTagsManager from '@/components/pet/PetTagsManager.vue';
import PetNotesEditor from '@/components/pet/PetNotesEditor.vue';
import NewImageCropperDialog from '@/components/NewImageCropperDialog.vue';
import PageHeaderBar from '@/components/common/PageHeaderBar.vue';
import { storageManager } from '@/services/storage/StorageManager.js';
import { globalSettings } from '@/utils/settings.js';

// 字符编码处理函数
// const imageCropperDialog = ref(null); // Moved to setup
// const fileInput = ref(null); // Moved to setup

// const triggerImageCropper = () => { // Moved to setup
//   fileInput.value.click();
// };

// const onFileSelected = (event) => { // Moved to setup
//   const file = event.target.files[0];
//   if (file) {
//     imageCropperDialog.value.open(file);
//   }
//   // Reset file input to allow selecting the same file again
//   if (fileInput.value) {
//     fileInput.value.value = '';
//   }
// }; // Moved to setup

// const handleCropConfirm = async (croppedFile) => { // Moved to setup
//   // 这里替换原来的 handleImageUploadSuccess 逻辑
//   // 通常是上传 croppedFile 到服务器，然后更新宠物头像 URL
//   console.log('Cropped file:', croppedFile);
//   // 假设上传成功后，服务器返回新的头像 URL
//   // const newAvatarUrl = await uploadPetAvatar(pet.value.id, croppedFile);
//   // pet.value.avatar_url = newAvatarUrl;
//   // ElMessage.success('头像上传成功');
//   // 模拟上传成功
//   // const reader = new FileReader();
//   reader.onload = (e) => {
//     pet.value.avatar_url = e.target.result; // 本地预览，实际应为服务器URL
//     ElMessage.success('头像已更新 (本地预览)');
//   };
//   reader.readAsDataURL(croppedFile);
//   // TODO: 实现真实的上传逻辑
//   // 触发 petStore 更新
//   const petStore = usePetStore();
//   petStore.updatePetAvatar(pet.value.id, pet.value.avatar_url); 
// }; // Moved to setup

// const handleCropCancel = () => { // Moved to setup
//   console.log('Cropping cancelled');
// }; // Moved to setup

// 移除旧的上传面板相关逻辑
// const showUploadPanel = ref(false);
// const handleImageUploadSuccess = (newAvatarUrl) => {
//   pet.value.avatar_url = newAvatarUrl;
//   showUploadPanel.value = false;
//   ElMessage.success('头像上传成功');
//   // 触发 petStore 更新
//   const petStore = usePetStore();
//   petStore.updatePetAvatar(pet.value.id, newAvatarUrl);
// };
// const handleImageUploadCancel = () => {
//   showUploadPanel.value = false;
// };

import { usePetStore } from '@/stores/pet'; // 确保引入 petStore

const ensureUtf8 = (str) => {
  if (!str) return '';
  try {
    const strValue = String(str);
    // 检查是否包含常见的编码问题字符
    if (/[\uFFFD]/.test(strValue)) {
      console.warn('检测到乱码字符:', strValue);
      // 尝试使用TextDecoder进行修复
      const encoder = new TextEncoder();
      const decoder = new TextDecoder('utf-8', { fatal: false });
      const bytes = encoder.encode(strValue);
      return decoder.decode(bytes);
    }
    return strValue;
  } catch (e) {
    console.warn('字符编码处理失败:', e, '原始值:', str);
    return String(str || '');
  }
};

// 准备保存的字符串
const prepareForSave = (str) => {
  if (!str) return '';
  try {
    // 简单清理和trim，保持原始UTF-8编码
    return str.trim();
  } catch (e) {
    console.warn('字符编码准备失败:', e);
    return String(str || '').trim();
  }
};

export default {
  name: 'PetProfileView',
  components: {
    UserFilled,
    Upload,
    Delete,
    Check,
    Edit,
    PetTagsManager,
    PetNotesEditor,
    NewImageCropperDialog,
    PageHeaderBar // Register the PageHeaderBar component
  },
  setup() {
    const imageCropperDialog = ref(null); // Define ref here
    const fileInput = ref(null); // Define ref here
    const supabase = inject('supabase');
    const router = useRouter();
    const route = useRoute();
    const refreshPetList = inject('refreshPetList', null);

    const pet = ref({
      id: null,
      name: '',
      type: '',
      species: '',
      birth_date: '',
      contract_date: '',
      gender: '',
      avatar_url: '',
      avatar_path: '',
      notes: ''
    });

    const avatarLoadStatus = ref('未加载');

    // 处理头像URL
    const getAvatarUrl = (url) => {
      if (!url) {
        avatarLoadStatus.value = '无URL';
        return null;
      }
      
      // 如果已经是完整的URL，直接返回
      if (url.startsWith('http')) {
        avatarLoadStatus.value = '使用完整URL';
        return url;
      }
      
      // 如果是相对路径，构建完整的Supabase存储URL
      const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
      if (supabaseUrl && supabaseUrl !== 'https://placeholder.supabase.co') {
        const fullUrl = `${supabaseUrl}/storage/v1/object/public/pet-media/${url}`;
        avatarLoadStatus.value = '构建完整URL';
        return fullUrl;
      }
      
      avatarLoadStatus.value = 'Supabase未配置';
      return null;
    };

    // 处理头像加载错误
    const handleAvatarError = (event) => {
      avatarLoadStatus.value = '加载失败';
    };

    // 处理路由参数中的编码问题
    const getPetByNameOrId = (nameOrId) => {
      if (!nameOrId) return null;
      try {
        const decoded = decodeURIComponent(nameOrId);
        return decoded;
      } catch (error) {
        return nameOrId;
      }
    };

    // 优先使用localStorage中的值
    const currentPetId = ref(localStorage.getItem('currentPetId'));
    const ageUnit = ref('year'); // year, month, week
    const contractUnit = ref('year'); // year, month, day
    const saving = ref(false);
    
    // 图片上传面板相关
    const showUploadPanel = ref(false);

    // 图片裁剪对话框相关
    const showImageCropper = ref(false);
    const selectedImageSrc = ref('');
    
    // 处理图片上传成功
    const handleImageUploadSuccess = async (file) => {
      if (!pet.value.id) {
        ElMessage.error('请先保存宠物信息');
        return;
      }

      try {
        // 如果已有头像，先删除旧的
        if (pet.value.avatar_path) {
          try {
            // 根据存储类型删除旧头像
            const storageType = pet.value.storage_type || 'supabase';
            await storageManager.delete(pet.value.avatar_path, storageType);
          } catch (removeError) {
            console.warn('删除旧头像失败:', removeError);
          }
        }

        // 使用StorageManager上传新头像
        const uploadOptions = {
          petId: pet.value.id,
          prefix: 'avatars',
          customPath: `${pet.value.id}/avatar_${Date.now()}.${file.name.split('.').pop()}`,
          // 根据全局设置选择存储策略
          strategy: globalSettings?.storage?.provider || 'supabase'
        };

        const uploadResult = await storageManager.upload(file, uploadOptions);

        // 更新数据库中的头像URL和存储信息
        const { error: updateError } = await supabase
          .from('pets')
          .update({
            avatar_url: uploadResult.url,
            avatar_path: uploadResult.path,
            storage_type: uploadResult.storage_type || uploadResult.strategy,
            file_id: uploadResult.fileId
          })
          .eq('id', pet.value.id);

        if (updateError) throw updateError;

        // 更新本地数据
        pet.value.avatar_url = uploadResult.url;
        pet.value.avatar_path = uploadResult.path;
        pet.value.storage_type = uploadResult.storage_type || uploadResult.strategy;
        pet.value.file_id = uploadResult.fileId;
        
        // 关闭上传面板
        showUploadPanel.value = false;
        
        ElMessage.success('头像上传成功！');
        
        // 通知其他组件更新
        window.dispatchEvent(new CustomEvent('petsUpdated'));
      } catch (error) {
        console.error('头像上传失败:', error);
        ElMessage.error('头像上传失败: ' + error.message);
      }
    };
    
    // 处理图片上传取消
    const handleImageUploadCancel = () => {
      showUploadPanel.value = false;
    };

    const calculatedAge = computed(() => {
      if (!pet.value.birth_date) return 'N/A';
      const birth = new Date(pet.value.birth_date);
      const today = new Date();
      
      let ageYears = today.getFullYear() - birth.getFullYear();
      let ageMonths = today.getMonth() - birth.getMonth();
      let ageDays = today.getDate() - birth.getDate();

      if (ageDays < 0) {
        ageMonths--;
        const lastMonth = new Date(today.getFullYear(), today.getMonth(), 0);
        ageDays += lastMonth.getDate();
      }
      if (ageMonths < 0) {
        ageYears--;
        ageMonths += 12;
      }

      if (ageUnit.value === 'year') return `${ageYears} 年 ${ageMonths} 月`;
      
      // 总月数
      const totalMonths = ageYears * 12 + ageMonths;
      if (ageUnit.value === 'month') return `${totalMonths} 月 ${ageDays} 天`;

      // 总周数
      const diffTime = Math.abs(today - birth);
      const diffDaysTotal = Math.floor(diffTime / (1000 * 60 * 60 * 24));
      const diffWeeks = Math.floor(diffDaysTotal / 7);
      const remainingDays = diffDaysTotal % 7;
      if (ageUnit.value === 'week') return `${diffWeeks} 周 ${remainingDays} 天`;
      
      return `${ageYears} 年 ${ageMonths} 月`;
    });

    // 统计卡片相关计算属性
    const loading = ref(true); // 初始状态为加载中

    // 年龄单位切换
    const cycleAgeUnit = () => {
      const units = ['year', 'month', 'week'];
      const currentIndex = units.indexOf(ageUnit.value);
      ageUnit.value = units[(currentIndex + 1) % units.length];
    };

    // 契约时长单位切换
    const cycleContractUnit = () => {
      const units = ['year', 'month', 'day'];
      const currentIndex = units.indexOf(contractUnit.value);
      contractUnit.value = units[(currentIndex + 1) % units.length];
    };

    // 格式化年龄显示
    const formatAge = (age, unit) => {
      if (age === 'N/A') return 'N/A';
      return age;
    };

    // 获取年龄单位标签
    const getAgeUnitLabel = (unit) => {
      switch (unit) {
        case 'year': return '年月显示';
        case 'month': return '月日显示';
        case 'week': return '周日显示';
        default: return '年月显示';
      }
    };

    // 契约时长计算（返回原始数据）
    const contractDuration = computed(() => {
      if (!pet.value.contract_date) return null;
      const contractDate = new Date(pet.value.contract_date);
      const today = new Date();

      let years = today.getFullYear() - contractDate.getFullYear();
      let months = today.getMonth() - contractDate.getMonth();
      let days = today.getDate() - contractDate.getDate();

      if (days < 0) {
        months--;
        const lastMonth = new Date(today.getFullYear(), today.getMonth(), 0);
        days += lastMonth.getDate();
      }
      if (months < 0) {
        years--;
        months += 12;
      }

      // 计算总天数
      const diffTime = Math.abs(today - contractDate);
      const totalDays = Math.floor(diffTime / (1000 * 60 * 60 * 24));

      // 计算总月数
      const totalMonths = years * 12 + months;

      return {
        years,
        months,
        days,
        totalDays,
        totalMonths
      };
    });

    // 格式化契约时长显示
    const formatContractDuration = (duration, unit) => {
      if (!duration) return 'N/A';

      switch (unit) {
        case 'year':
          if (duration.years > 0) {
            return `${duration.years} 年 ${duration.months} 月`;
          } else if (duration.months > 0) {
            return `${duration.months} 月 ${duration.days} 天`;
          } else {
            return `${duration.days} 天`;
          }
        case 'month':
          return `${duration.totalMonths} 月 ${duration.days} 天`;
        case 'day':
          return `${duration.totalDays} 天`;
        default:
          return 'N/A';
      }
    };

    // 饲养开始日期格式化
    const contractDateFormatted = computed(() => {
      if (!pet.value.contract_date) return '未设置';
      const date = new Date(pet.value.contract_date);
      return date.toLocaleDateString('zh-CN', {
        year: 'numeric',
        month: 'long',
        day: 'numeric'
      });
    });

    // 生日格式化
    const birthdayFormatted = computed(() => {
      if (!pet.value.birth_date) return 'N/A';
      const date = new Date(pet.value.birth_date);
      return date.toLocaleDateString('zh-CN', {
        month: 'long',
        day: 'numeric'
      });
    });

    // 星座计算
    const zodiacSign = computed(() => {
      if (!pet.value.birth_date) return '未知星座';
      const date = new Date(pet.value.birth_date);
      const month = date.getMonth() + 1;
      const day = date.getDate();

      const zodiacSigns = [
        { name: '水瓶座', start: [1, 20], end: [2, 18] },
        { name: '双鱼座', start: [2, 19], end: [3, 20] },
        { name: '白羊座', start: [3, 21], end: [4, 19] },
        { name: '金牛座', start: [4, 20], end: [5, 20] },
        { name: '双子座', start: [5, 21], end: [6, 21] },
        { name: '巨蟹座', start: [6, 22], end: [7, 22] },
        { name: '狮子座', start: [7, 23], end: [8, 22] },
        { name: '处女座', start: [8, 23], end: [9, 22] },
        { name: '天秤座', start: [9, 23], end: [10, 23] },
        { name: '天蝎座', start: [10, 24], end: [11, 22] },
        { name: '射手座', start: [11, 23], end: [12, 21] },
        { name: '摩羯座', start: [12, 22], end: [1, 19] }
      ];

      for (const sign of zodiacSigns) {
        const [startMonth, startDay] = sign.start;
        const [endMonth, endDay] = sign.end;

        if (startMonth === endMonth) {
          if (month === startMonth && day >= startDay && day <= endDay) {
            return sign.name;
          }
        } else {
          if ((month === startMonth && day >= startDay) ||
              (month === endMonth && day <= endDay)) {
            return sign.name;
          }
        }
      }

      return '未知星座';
    });



    // 头像相关常量
    const AVATAR_BUCKET_NAME = 'pet-media';
    const avatarUpload = ref();

    // 头像上传前验证
    const beforeAvatarUpload = (file) => {
      const isImage = file.type.startsWith('image/');
      const isLt2M = file.size / 1024 / 1024 < 2;

      if (!isImage) {
        ElMessage.error('只能上传图片文件!');
        return false;
      }
      if (!isLt2M) {
        ElMessage.error('图片大小不能超过 2MB!');
        return false;
      }
      return true;
    };

    // 自定义头像上传
    const uploadAvatar = async (options) => {
      if (!pet.value.id) {
        ElMessage.error('请先保存宠物信息');
        return;
      }

      const file = options.file;
      const fileName = `${pet.value.id}_avatar_${Date.now()}.${file.name.split('.').pop()}`;
      const filePath = `${pet.value.id}/${fileName}`;

      try {
        // 如果已有头像，先删除旧的
        if (pet.value.avatar_url) {
          await removeOldAvatar();
        }

        // 上传新头像到 Supabase Storage，明确指定Content-Type
        const { data: uploadData, error: uploadError } = await supabase.storage
          .from(AVATAR_BUCKET_NAME)
          .upload(filePath, file, {
            contentType: file.type,
            cacheControl: '3600',
            upsert: false
          });

        if (uploadError) throw uploadError;

        // 获取公共URL
        const { data: urlData } = supabase.storage
          .from(AVATAR_BUCKET_NAME)
          .getPublicUrl(uploadData.path);

        // 更新数据库中的头像URL
        const { error: updateError } = await supabase
          .from('pets')
          .update({ avatar_url: urlData.publicUrl, avatar_path: uploadData.path })
          .eq('id', pet.value.id);

        if (updateError) throw updateError;

        pet.value.avatar_url = urlData.publicUrl;
        pet.value.avatar_path = uploadData.path;
        ElMessage.success('头像上传成功!');
        
        // 通知其他组件更新
        window.dispatchEvent(new CustomEvent('petsUpdated'));
      } catch (error) {
        console.error('头像上传失败:', error.message);
        ElMessage.error('头像上传失败: ' + error.message);
      }
    };

    // 带进度回调的上传方法
    const handleImageUploadSuccessWithProgress = async (file, callbacks = {}) => {
      if (!pet.value.id) {
        ElMessage.error('请先保存宠物信息');
        if (callbacks.onError) {
          callbacks.onError(new Error('请先保存宠物信息'));
        }
        return;
      }

      const fileName = `${pet.value.id}_avatar_${Date.now()}.${file.name.split('.').pop()}`;
      const filePath = `${pet.value.id}/${fileName}`;

      try {
        // 步骤1: 删除旧头像
        if (pet.value.avatar_url) {
          if (callbacks.onProgress) {
            callbacks.onProgress(20, '正在删除旧头像...', '清理存储空间');
          }
          await removeOldAvatar();
        }

        // 步骤2: 上传新头像
        if (callbacks.onProgress) {
          callbacks.onProgress(40, '正在上传头像...', '传输文件数据');
        }

        const { data: uploadData, error: uploadError } = await supabase.storage
          .from(AVATAR_BUCKET_NAME)
          .upload(filePath, file, {
            contentType: file.type,
            cacheControl: '3600',
            upsert: false
          });

        if (uploadError) throw uploadError;

        // 步骤3: 获取公共URL
        if (callbacks.onProgress) {
          callbacks.onProgress(70, '正在生成访问链接...', '配置文件权限');
        }

        const { data: urlData } = supabase.storage
          .from(AVATAR_BUCKET_NAME)
          .getPublicUrl(uploadData.path);

        // 步骤4: 更新数据库
        if (callbacks.onProgress) {
          callbacks.onProgress(90, '正在更新数据库...', '保存头像信息');
        }

        const { error: updateError } = await supabase
          .from('pets')
          .update({ avatar_url: urlData.publicUrl, avatar_path: uploadData.path })
          .eq('id', pet.value.id);

        if (updateError) throw updateError;

        // 步骤5: 更新本地数据
        pet.value.avatar_url = urlData.publicUrl;
        pet.value.avatar_path = uploadData.path;

        // 通知其他组件更新
        window.dispatchEvent(new CustomEvent('petsUpdated'));

        // 调用成功回调
        if (callbacks.onSuccess) {
          callbacks.onSuccess();
        } else {
          ElMessage.success('头像上传成功!');
        }

        // 关闭裁剪对话框
        showImageCropper.value = false;
        selectedImageSrc.value = '';

      } catch (error) {
        console.error('头像上传失败:', error.message);
        if (callbacks.onError) {
          callbacks.onError(error);
        } else {
          ElMessage.error('头像上传失败: ' + error.message);
        }
        throw error;
      }
    };

    // 删除头像
    const removeAvatar = async () => {
      if (!pet.value.avatar_url) return;

      try {
        await ElMessageBox.confirm('确定要删除头像吗？', '提示', {
          confirmButtonText: '确定',
          cancelButtonText: '取消',
          type: 'warning',
        });

        await removeOldAvatar();
        
        // 更新数据库
        const { error } = await supabase
          .from('pets')
          .update({ avatar_url: null, avatar_path: null })
          .eq('id', pet.value.id);

        if (error) throw error;

        pet.value.avatar_url = '';
        pet.value.avatar_path = '';
        ElMessage.success('头像删除成功!');
        
        // 通知其他组件更新
        window.dispatchEvent(new CustomEvent('petsUpdated'));
      } catch (error) {
        if (error !== 'cancel') {
          console.error('删除头像失败:', error.message);
          ElMessage.error('删除头像失败: ' + error.message);
        }
      }
    };

    // 删除旧头像文件
    const removeOldAvatar = async () => {
      if (!pet.value.avatar_url) return;
      
      try {
        // 从数据库获取avatar_path
        const { data: petData, error: fetchError } = await supabase
          .from('pets')
          .select('avatar_path')
          .eq('id', pet.value.id)
          .single();
        
        if (fetchError) throw fetchError;
        
        if (petData?.avatar_path) {
          const { error: deleteError } = await supabase.storage
            .from(AVATAR_BUCKET_NAME)
            .remove([petData.avatar_path]);
          
          if (deleteError) {
            console.warn('删除旧头像文件失败:', deleteError.message);
          }
        }
      } catch (error) {
        console.warn('删除旧头像时出错:', error.message);
      }
    };

    const triggerImageCropper = () => {
      fileInput.value.click();
    };

    const onFileSelected = (event) => {
      const file = event.target.files[0];
      if (file) {
        // Create a data URL for the image
        const reader = new FileReader();
        reader.onload = (e) => {
          selectedImageSrc.value = e.target.result;
          showImageCropper.value = true;
        };
        reader.readAsDataURL(file);
      }
      // Reset file input to allow selecting the same file again
      if (fileInput.value) {
        fileInput.value.value = '';
      }
    };

    const handleCropConfirm = async (croppedFile, callbacks = {}) => {
      try {
        console.log('Cropped file:', croppedFile);

        if (!pet.value.id) {
          ElMessage.error('请先保存宠物信息');
          if (callbacks.onError) {
            callbacks.onError(new Error('请先保存宠物信息'));
          }
          return;
        }

        // 调用进度回调
        if (callbacks.onProgress) {
          callbacks.onProgress(10, '正在上传到服务器...', '连接存储服务');
        }

        // 使用现有的上传逻辑，但添加进度回调
        await handleImageUploadSuccessWithProgress(croppedFile, callbacks);

      } catch (error) {
        console.error('头像上传失败:', error);
        if (callbacks.onError) {
          callbacks.onError(error);
        } else {
          ElMessage.error('头像上传失败: ' + error.message);
        }
      }
    };

    const handleCropCancel = () => {
      console.log('Cropping cancelled');
      showImageCropper.value = false;
      selectedImageSrc.value = '';
    };

    const fetchPetProfile = async (petNameOrId) => {
      if (!petNameOrId) {
        pet.value = {
          id: null,
          name: '',
          type: '',
          species: '',
          birth_date: '',
          contract_date: '',
          gender: '',
          avatar_url: '',
          avatar_path: '',
          notes: ''
        };
        loading.value = false; // 没有宠物ID时，停止加载状态
        return;
      }

      // 开始加载
      loading.value = true;

      // 记录开始时间，确保最小加载时间
      const startTime = Date.now();
      const minLoadingTime = 500; // 最小加载时间500ms，避免闪烁

      try {
        // 获取当前用户
        const { data: { user } } = await supabase.auth.getUser();
        if (!user) {
          throw new Error('用户未登录');
        }

        // 检查是否为有效的UUID格式
        const uuidRegex = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
        const isValidUUID = uuidRegex.test(petNameOrId);
        
        let data, error;
        
        if (isValidUUID) {
          // 如果是有效UUID，尝试通过ID查找
          const result = await supabase
            .from('pets')
            .select('*')
            .eq('id', petNameOrId)
            .eq('user_id', user.id)
            .single();
          data = result.data;
          error = result.error;
        } else {
          // 如果不是UUID，直接通过名称查找
          const result = await supabase
            .from('pets')
            .select('*')
            .eq('name', petNameOrId)
            .eq('user_id', user.id)
            .single();
          data = result.data;
          error = result.error;
        }
        
        if (error) throw error;
        
        if (data) {
          // 确保中文字符正确显示
          pet.value = {
            ...data,
            name: ensureUtf8(data.name),
            type: ensureUtf8(data.type),
            species: ensureUtf8(data.species),
            notes: ensureUtf8(data.notes || ''),
            avatar_url: data.avatar_url || ''
          };
          

        } else {
          pet.value = {
            id: null,
            name: '',
            type: '',
            species: '',
            birth_date: '',
            contract_date: '',
            gender: '',
            avatar_url: '',
            avatar_path: '',
            notes: ''
          };
        }
      } catch (error) {
        console.error('获取宠物档案失败:', error.message);
        ElMessage.error('获取宠物档案失败: ' + error.message);
        pet.value = {
          id: null,
          name: '',
          type: '',
          species: '',
          birth_date: '',
          contract_date: '',
          gender: '',
          avatar_url: '',
          avatar_path: '',
          notes: ''
        };
        // 确保最小加载时间，避免闪烁
        const elapsedTime = Date.now() - startTime;

        if (elapsedTime < minLoadingTime) {
          await new Promise(resolve => setTimeout(resolve, minLoadingTime - elapsedTime));
        }
      } finally {
        loading.value = false;
      }
    };

    // 监听路由参数变化
    watch(() => route.params.petId, async (newPetId) => {
      const petNameOrId = getPetByNameOrId(newPetId);
      if (petNameOrId) {
        // 通过名称或ID获取宠物信息
        await fetchPetProfile(petNameOrId);
        // 如果成功获取到宠物信息，更新currentPetId为实际的ID
        if (pet.value.id && pet.value.id !== currentPetId.value) {
          currentPetId.value = pet.value.id;
          localStorage.setItem('currentPetId', pet.value.id);
        }
      }
    }, { immediate: true });

    // 自动保存功能 - 监听表单字段变化
    const autoSaveTimer = ref(null);

    const autoSave = async () => {
      if (!pet.value.id || !pet.value.name.trim()) return;

      try {
        const updateData = {
          name: prepareForSave(pet.value.name),
          type: prepareForSave(pet.value.type),
          species: prepareForSave(pet.value.species),
          birth_date: pet.value.birth_date,
          contract_date: pet.value.contract_date,
          gender: pet.value.gender,
          notes: prepareForSave(pet.value.notes)
        };

        const { error } = await supabase
          .from('pets')
          .update(updateData)
          .eq('id', pet.value.id);

        if (error) throw error;

        // 静默保存，不显示成功消息
        window.dispatchEvent(new CustomEvent('petsUpdated'));
      } catch (error) {
        console.error('自动保存失败:', error.message);
        // 只在出错时显示消息
        ElMessage.error('保存失败: ' + error.message);
      }
    };

    const debouncedAutoSave = () => {
      if (autoSaveTimer.value) {
        clearTimeout(autoSaveTimer.value);
      }
      autoSaveTimer.value = setTimeout(autoSave, 1000); // 1秒后自动保存
    };

    // 监听表单字段变化进行自动保存
    watch([
      () => pet.value.name,
      () => pet.value.type,
      () => pet.value.species,
      () => pet.value.birth_date,
      () => pet.value.contract_date,
      () => pet.value.gender
    ], debouncedAutoSave, { deep: true });

    // 保存宠物档案（保留原方法，供其他地方调用）
    const saveProfile = async () => {
      if (!pet.value.id) {
        ElMessage.error('没有选择要保存的宠物');
        return;
      }
      if (!pet.value.name.trim()) {
        ElMessage.error('宠物昵称不能为空');
        return;
      }
      
      saving.value = true;
      try {
        // 更新宠物基本信息，确保中文字符正确保存
        const updateData = {
          name: prepareForSave(pet.value.name),
          type: prepareForSave(pet.value.type),
          species: prepareForSave(pet.value.species),
          birth_date: pet.value.birth_date,
          contract_date: pet.value.contract_date,
          gender: pet.value.gender,
          notes: prepareForSave(pet.value.notes)
        };
        

        
        const { data, error } = await supabase
          .from('pets')
          .update(updateData)
          .eq('id', pet.value.id);
          
        if (error) throw error;
        
        ElMessage.success('宠物档案保存成功！');
        // 通知 SidebarMenu 更新宠物列表（如果名称更改）
        window.dispatchEvent(new CustomEvent('petsUpdated'));
      } catch (error) {
        console.error('保存宠物档案失败:', error.message);
        ElMessage.error('保存宠物档案失败: ' + error.message);
      } finally {
        saving.value = false;
      }
    };

    const deleteProfile = async () => {
      if (!pet.value.id) {
        ElMessage.error('没有选择要删除的宠物');
        return;
      }
      try {
        await ElMessageBox.confirm(
          `确定要删除宠物 "${pet.value.name}" 的所有信息吗？此操作不可恢复。`,
          '警告',
          {
            confirmButtonText: '确定删除',
            cancelButtonText: '取消',
            type: 'warning',
          }
        );
        
        // 删除与该宠物相关的记录
        const tablesToDeleteFrom = ['health_records', 'reminders', 'expenses', 'photos', 'weight_records', 'pet_tag_relations'];
        for (const table of tablesToDeleteFrom) {
          const { error: deleteRelatedError } = await supabase
            .from(table)
            .delete()
            .eq('pet_id', pet.value.id);
          if (deleteRelatedError) {
            console.warn(`删除 ${table} 中关联记录失败:`, deleteRelatedError.message);
          }
        }

        const { error } = await supabase
          .from('pets')
          .delete()
          .eq('id', pet.value.id);
        if (error) throw error;
        
        ElMessage.success('宠物档案已删除！');
        localStorage.removeItem('currentPetId');
        window.dispatchEvent(new CustomEvent('petsUpdated'));
        window.dispatchEvent(new CustomEvent('currentPetChanged', { detail: { petId: null } }));
        router.push('/');
      } catch (error) {
        if (error !== 'cancel') {
          console.error('删除宠物档案失败:', error.message);
          ElMessage.error('删除宠物档案失败: ' + error.message);
        }
      }
    };

    // 处理标签更新
    const handleTagsUpdated = (tags) => {

    };

    // 处理备注更新
    const handleNotesUpdated = (notes) => {
      pet.value.notes = notes;
    };

    const handleCurrentPetChanged = (event) => {
      currentPetId.value = event.detail.petId;
      fetchPetProfile(currentPetId.value);
    };

    onMounted(() => {
      // 优先使用路由参数，如果没有则使用localStorage中的值
      const routePetId = route.params.petId;
      const petNameOrId = routePetId ? getPetByNameOrId(routePetId) : currentPetId.value;
      fetchPetProfile(petNameOrId);
      window.addEventListener('currentPetChanged', handleCurrentPetChanged, { passive: true });
    });





    onBeforeUnmount(() => {
      window.removeEventListener('currentPetChanged', handleCurrentPetChanged);
    });

    return {
      pet,
      currentPetId,
      ageUnit,
      contractUnit,
      calculatedAge,
      saving,
      loading,
      avatarLoadStatus,
      showUploadPanel,
      // 统计卡片相关
      cycleAgeUnit,
      cycleContractUnit,
      formatAge,
      formatContractDuration,
      getAgeUnitLabel,
      contractDuration,
      contractDateFormatted,
      birthdayFormatted,
      zodiacSign,
      // 原有方法
      handleImageUploadSuccess,
      handleImageUploadCancel,
      beforeAvatarUpload,
      uploadAvatar,
      removeAvatar,
      // 保留原有方法供其他地方调用
      saveProfile,
      deleteProfile,
      handleTagsUpdated,
      handleNotesUpdated,
      getAvatarUrl,
      handleAvatarError,
      UserFilled,
      Upload,
      Delete,
      Check,
      User,
      Camera,
      Male,
      Female,
      QuestionFilled,
      Collection,
      EditPen,
      Star,
      Medal,
      Edit,
      RefreshRight,
      // Expose refs and methods to the template
      imageCropperDialog,
      fileInput,
      triggerImageCropper,
      onFileSelected,
      handleCropConfirm,
      handleCropCancel,
      showImageCropper,
      selectedImageSrc
    };
  }
};
</script>

<style scoped lang="scss">
/* 页面标题栏样式 */
.profile-header {
  background: white;
  border-radius: 16px;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.08);
  margin-bottom: 24px;
  overflow: hidden;

  .header-content {
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 24px;
    gap: 24px;

    .header-text {
      flex: 1;

      .page-title {
        font-size: 28px;
        font-weight: 700;
        color: #67C23A;
        margin: 0 0 8px 0;
        line-height: 1.2;
      }

      .page-subtitle {
        font-size: 14px;
        color: #909399;
        margin: 0;
        font-weight: 500;
      }
    }

    .header-avatar {
      .avatar-container {
        display: flex;
        flex-direction: column;
        align-items: center;
        gap: 8px;

        .avatar-wrapper {
          position: relative;
          display: inline-block;

          .pet-avatar {
            border: 3px solid #ffffff;
            box-shadow: 0 6px 20px rgba(0, 0, 0, 0.12);
            transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);

            &:hover {
              transform: scale(1.05);
              box-shadow: 0 8px 25px rgba(0, 0, 0, 0.18);
            }
          }

          .avatar-overlay {
            position: absolute;
            bottom: -6px;
            right: -6px;
            opacity: 0;
            transition: opacity 0.3s ease;

            .avatar-upload {
              .el-button {
                box-shadow: 0 4px 16px rgba(64, 158, 255, 0.3);
                border: 2px solid #ffffff;

                &:hover {
                  box-shadow: 0 6px 20px rgba(64, 158, 255, 0.4);
                  transform: scale(1.1);
                }
              }
            }
          }

          &:hover .avatar-overlay {
            opacity: 1;
          }
        }

        .avatar-actions {
          display: flex;
          gap: 8px;

          .el-button {
            border-radius: 12px;
            font-size: 12px;
            padding: 4px 8px;
            transition: all 0.3s ease;

            &:hover {
              transform: translateY(-2px);
              box-shadow: 0 4px 12px rgba(245, 108, 108, 0.3);
            }
          }
        }
      }
    }
  }
}

/* 统计卡片样式 - 复制自花费记录页面 */
.stats-section {
  margin-bottom: 24px;
}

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

.stat-label {
  font-size: 14px;
  color: #909399;
  margin-bottom: 8px;
  font-weight: 500;
}

.stat-value {
  font-size: 24px;
  font-weight: 600;
  color: #303133;
  margin-bottom: 4px;
  line-height: 1.2;
}

.stat-date {
  font-size: 12px;
  color: #C0C4CC;
  font-weight: 400;
}

/* 整页骨架屏样式 */
.page-skeleton {
  padding: 20px;

  .skeleton-header {
    margin-bottom: 24px;
    padding: 20px;
    background: white;
    border-radius: 12px;
    box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);

    .skeleton-header-content {
      display: flex;
      justify-content: space-between;
      align-items: center;

      .skeleton-header-text {
        flex: 1;
      }

      .skeleton-header-avatar {
        display: flex;
        flex-direction: column;
        align-items: center;
        gap: 8px;
      }
    }
  }

  .skeleton-stats {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));
    gap: 20px;
    margin-bottom: 24px;

    .skeleton-stat-card {
      display: flex;
      align-items: center;
      gap: 16px;
      padding: 20px;
      background: white;
      border-radius: 12px;
      box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);

      .skeleton-stat-icon {
        flex-shrink: 0;
      }

      .skeleton-stat-content {
        flex: 1;
      }
    }
  }

  .skeleton-panels {
    display: flex;
    flex-direction: column;
    gap: 20px;

    .skeleton-panel {
      background: white;
      border-radius: 12px;
      box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
      overflow: hidden;

      .skeleton-panel-header {
        padding: 16px 20px;
        border-bottom: 1px solid #f0f0f0;
      }

      .skeleton-panel-content {
        padding: 20px;
      }
    }
  }
}

.stat-skeleton {
  width: 100%;
}

/* 头像骨架屏样式 */
.avatar-skeleton {
  .skeleton-avatar-container {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 8px;
  }
}

/* 基本信息骨架屏样式 */
.info-skeleton {
  .skeleton-form {
    .skeleton-form-header {
      margin-bottom: 20px;
      padding-bottom: 12px;
      border-bottom: 1px solid #f0f0f0;
    }

    .skeleton-form-grid {
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
      gap: 20px;
      margin-bottom: 24px;
    }

    .skeleton-form-item {
      display: flex;
      flex-direction: column;
      gap: 8px;
    }

    .skeleton-form-actions {
      display: flex;
      gap: 12px;
      justify-content: center;
      padding-top: 16px;
      border-top: 1px solid #f0f0f0;
    }
  }
}

/* 标签管理骨架屏样式 */
.tags-skeleton {
  .skeleton-tags {
    .skeleton-tags-row {
      display: flex;
      align-items: center;
      flex-wrap: wrap;
      gap: 8px;
    }
  }
}

/* 备注信息骨架屏样式 */
.notes-skeleton {
  .skeleton-notes {
    .skeleton-notes-actions {
      display: flex;
      gap: 8px;
    }
  }
}

/* 骨架屏动画优化 - 参考事项提醒页面 */
.page-skeleton .el-skeleton__item,
.avatar-skeleton .el-skeleton__item,
.info-skeleton .el-skeleton__item,
.tags-skeleton .el-skeleton__item,
.notes-skeleton .el-skeleton__item {
  background: linear-gradient(90deg, #f2f2f2 25%, #e6e6e6 50%, #f2f2f2 75%);
  background-size: 200% 100%;
  animation: skeleton-loading 1.5s infinite;
}

@keyframes skeleton-loading {
  0% {
    background-position: 200% 0;
  }
  100% {
    background-position: -200% 0;
  }
}

/* 各个统计卡片的图标颜色 */
.pet-age .stat-icon {
  background: linear-gradient(135deg, #67C23A, #409EFF);
  position: relative;
}

.contract-duration .stat-icon {
  background: linear-gradient(135deg, #E6A23C, #F56C6C);
  position: relative;
}

.birthday-info .stat-icon {
  background: linear-gradient(135deg, #909399, #606266);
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
  top: -8px;
  right: -8px;
  width: 20px;
  height: 20px;
  background: rgba(255, 255, 255, 0.9);
  border-radius: 50%;
  display: flex;
  align-items: center;
  justify-content: center;
  font-size: 12px;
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
  margin-top: 2px;
  opacity: 0;
  transition: all 0.3s ease;
  font-weight: 500;
}

.clickable-stat-card:hover .cycle-hint {
  opacity: 1;
}

/* 新的卡片式布局样式 */
.profile-content {
  margin-bottom: 24px;
}

.profile-card {
  border-radius: 12px;
  border: none;
  box-shadow: 0 2px 12px rgba(0, 0, 0, 0.1);
  margin-bottom: 24px;
  transition: all 0.3s ease;
  overflow: hidden;
}

.profile-card:hover {
  transform: translateY(-2px);
  box-shadow: 0 8px 25px rgba(0, 0, 0, 0.15);
}

.card-header {
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.card-title {
  font-size: 18px;
  font-weight: 600;
  color: #303133;
  display: flex;
  align-items: center;
  gap: 8px;
}

.card-subtitle {
  font-size: 14px;
  color: #909399;
  font-weight: 400;
}

.card-content {
  padding: 0;
}

/* 基本信息卡片特殊样式 */
.info-card .card-content {
  padding: 24px 0;
}

/* 标签管理卡片样式 */
.tags-card .tags-manager {
  margin: 0;
}

/* 备注信息卡片样式 */
.notes-card .notes-editor {
  margin: 0;
}



/* 响应式设计 */
@media (max-width: 768px) {

  .profile-card {
    margin-bottom: 16px;
  }

  .card-title {
    font-size: 16px;
  }

  .card-subtitle {
    font-size: 13px;
  }
}


.pet-profile-view {
  min-height: 100vh;
  background: linear-gradient(135deg, #f5f7fa 0%, #c3cfe2 100%);
  padding: 20px;
  overflow-y: auto;
  
  .empty-state {
    display: flex;
    align-items: center;
    justify-content: center;
    min-height: 60vh;
    
    .empty-icon {
      margin-bottom: 20px;
      opacity: 0.6;
    }
  }
  
  .profile-container {
    width: 100%;
    padding: 0;
  }
}

// 顶部操作栏样式已移除

// 旧的双栏布局样式已移除，使用新的单栏卡片布局

// 左侧主要内容
.main-content {
  display: flex;
  flex-direction: column;

  .info-section {
    background: white;
    border-radius: 12px;
    padding: 20px;
    box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
    border: none;
    display: flex;
    flex-direction: column;
    transition: all 0.3s ease;
    height: fit-content;
    position: relative;
    overflow: hidden;

    &::before {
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

    &:hover {
      transform: translateY(-4px);
      box-shadow: 0 8px 25px rgba(64, 158, 255, 0.15);

      &::before {
        opacity: 1;
      }
    }

    .info-content {
        display: flex;
        flex-direction: column;
        gap: 6px;
        max-width: 600px;
        margin: 0 auto;
        flex: 1;
        width: 100%;
      }
      
      .avatar-section {
        display: flex;
        flex-direction: column;
        align-items: center;
        gap: 4px;
        padding: 12px 8px;
        
        .avatar-wrapper {
          position: relative;
          display: inline-block;
          
          .pet-avatar {
            border: 4px solid #ffffff;
            box-shadow: 0 8px 32px rgba(0, 0, 0, 0.12);
          }
          
          .avatar-overlay {
            position: absolute;
            bottom: -8px;
            right: -8px;
            opacity: 0;
            transition: opacity 0.3s ease;
            
            .avatar-upload {
              .el-button {
                box-shadow: 0 4px 16px rgba(64, 158, 255, 0.3);
                border: 2px solid #ffffff;
                
                &:hover {
                  transform: scale(1.1);
                  box-shadow: 0 6px 20px rgba(64, 158, 255, 0.4);
                }
              }
            }
          }
          
          &:hover .avatar-overlay {
            opacity: 1;
          }
        }
        
        .avatar-actions {
          display: flex;
          gap: 8px;

          .el-button {
            border-radius: 12px;
            font-size: 12px;
            font-weight: 600;
            transition: all 0.3s ease;

            &:hover {
              transform: translateY(-2px);
              box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
            }
          }
        }
      }
      
      .age-section {
        padding: 12px 16px;
        background: linear-gradient(135deg, #ffffff 0%, #f8fafc 100%);
        border: 1px solid #e2e8f0;
        border-radius: 10px;
        text-align: center;
        margin-top: 4px;
        
        .age-display {
          display: inline-flex;
          align-items: center;
          justify-content: center;
          gap: 12px;
          margin-bottom: 12px;
          
          .age-icon {
            width: 48px;
            height: 48px;
            border-radius: 12px;
            background: linear-gradient(135deg, #409EFF, #67C23A);
            display: flex;
            align-items: center;
            justify-content: center;
            color: white;
            font-size: 24px;
            box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
            transition: all 0.3s ease;

            &:hover {
              transform: scale(1.05);
              box-shadow: 0 6px 16px rgba(64, 158, 255, 0.4);
            }
          }
          
          .age-content {
            text-align: left;
            
            .age-label {
              font-size: 12px;
              font-weight: 600;
              color: #6c757d;
              text-transform: uppercase;
              letter-spacing: 0.5px;
              margin-bottom: 4px;
            }
            
            .age-value {
              font-size: 18px;
              font-weight: 700;
              color: #212529;
              line-height: 1.2;
            }
          }
        }
        
        .age-unit-selector {
          display: flex;
          justify-content: center;

          .el-radio-button {
            .el-radio-button__inner {
              border-radius: 12px;
              font-size: 12px;
              padding: 8px 16px;
              font-weight: 600;
              transition: all 0.3s ease;
              border: 1px solid #e5e7eb;

              &:hover {
                border-color: #409EFF;
                box-shadow: 0 2px 8px rgba(64, 158, 255, 0.15);
              }
            }

            &.is-active .el-radio-button__inner {
              background: linear-gradient(135deg, #409EFF, #67C23A);
              border-color: #409EFF;
              box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
            }
          }
        }
      }

      .detail-form {
        padding: 12px;
        background: linear-gradient(135deg, #ffffff 0%, #f8fafc 100%);
        border: 1px solid #e2e8f0;
        border-radius: 10px;
        
        .form-section {
          .form-section-title {
            display: flex;
            align-items: center;
            gap: 8px;
            margin: 0 0 16px 0;
            font-size: 16px;
            font-weight: 600;
            color: #303133;
            background: linear-gradient(135deg, #409EFF, #67C23A);
            -webkit-background-clip: text;
            -webkit-text-fill-color: transparent;
            background-clip: text;

            .el-icon {
              font-size: 20px;
              color: #409EFF;
            }
          }
        }
        
        .modern-form {
          .form-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
            gap: 12px;
            
            @media (max-width: 768px) {
              grid-template-columns: 1fr;
              gap: 10px;
            }
            
            .form-item {
              margin-bottom: 0 !important;
              
              .el-form-item__label {
                font-weight: 600;
                color: #374151;
                margin-bottom: 4px;
                font-size: 12px;
                line-height: 1.2;
              }
              
              .modern-input,
              .modern-select,
              .modern-date-picker {
                .el-input__wrapper,
                .el-select__wrapper {
                  border-radius: 12px;
                  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
                  border: 1px solid #e5e7eb;
                  transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
                  background: white;

                  &:hover {
                    border-color: #409EFF;
                    box-shadow: 0 4px 12px rgba(64, 158, 255, 0.15);
                    transform: translateY(-1px);
                  }

                  &.is-focus {
                    border-color: #409EFF;
                    box-shadow: 0 0 0 3px rgba(64, 158, 255, 0.1);
                    transform: translateY(-1px);
                  }
                }
              }
              
              .option-content {
                display: flex;
                align-items: center;
                gap: 8px;
              }
            }
          }
        }
      }
      
      // 操作按钮区域
      .action-buttons {
        display: flex;
        gap: 12px;
        justify-content: center;
        padding: 16px 0 0 0;
        border-top: 1px solid #e5e7eb;
        margin-top: 16px;

        .el-button {
          border-radius: 12px;
          font-weight: 600;
          transition: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
          position: relative;
          overflow: hidden;

          &.el-button--primary {
            background: linear-gradient(135deg, #409EFF 0%, #36D1DC 50%, #5B86E5 100%);
            border: none;
            box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);

            &::before {
              content: '';
              position: absolute;
              top: 0;
              left: -100%;
              width: 100%;
              height: 100%;
              background: linear-gradient(90deg, transparent, rgba(255, 255, 255, 0.2), transparent);
              transition: left 0.5s;
            }

            &:hover {
              transform: translateY(-2px);
              box-shadow: 0 8px 20px rgba(64, 158, 255, 0.4);

              &::before {
                left: 100%;
              }
            }

            &:active {
              transform: translateY(0);
              box-shadow: 0 2px 8px rgba(64, 158, 255, 0.3);
            }
          }

          &.el-button--default {
            &:hover {
              transform: translateY(-2px);
              box-shadow: 0 8px 25px rgba(0, 0, 0, 0.15);
            }
          }
        }
      }
    }
  }

// 右侧辅助信息
.sidebar-content {
  display: flex;
  flex-direction: column;
  gap: 20px;

  // 平板横屏时改为网格布局
  @media (max-width: 1024px) and (min-width: 769px) {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 18px;
  }

  // 手机和小平板时恢复垂直布局
  @media (max-width: 768px) {
    display: flex;
    flex-direction: column;
    gap: 16px;
  }
  
  .tags-section {
    background: white;
    border-radius: 12px;
    padding: 20px;
    box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
    border: none;
    transition: all 0.3s ease;
    height: fit-content;
    position: relative;
    overflow: hidden;

    &::before {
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

    &:hover {
      transform: translateY(-4px);
      box-shadow: 0 8px 25px rgba(64, 158, 255, 0.15);

      &::before {
        opacity: 1;
      }
    }
  }

  .notes-section {
    background: white;
    border-radius: 12px;
    padding: 20px;
    box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
    border: none;
    transition: all 0.3s ease;
    height: fit-content;
    display: flex;
    flex-direction: column;
    position: relative;
    overflow: hidden;

    &::before {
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

    &:hover {
      transform: translateY(-4px);
      box-shadow: 0 8px 25px rgba(64, 158, 255, 0.15);

      &::before {
        opacity: 1;
      }
    }
    
    .section-content {
      flex: 1;
      display: flex;
      flex-direction: column;
      
      .notes-editor {
        flex: 1;
        display: flex;
        flex-direction: column;
      }
    }
  }
}

// 通用区块标题
.section-header {
  margin-bottom: 16px;
  
  .section-title {
    display: flex;
    align-items: center;
    gap: 8px;
    margin: 0;
    font-size: 18px;
    font-weight: 600;
    color: #303133;
    background: linear-gradient(135deg, #409EFF, #67C23A);
    -webkit-background-clip: text;
    -webkit-text-fill-color: transparent;
    background-clip: text;

    .el-icon {
      font-size: 20px;
      color: #409EFF;
    }
  }
}

// 头像区域
.avatar-section {
  margin-bottom: 32px;
  
  .avatar-container {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 12px;
    margin-bottom: 24px;
    
    .avatar-wrapper {
      position: relative;
      display: inline-block;
      
      .pet-avatar {
        border: 4px solid #ffffff;
        box-shadow: 0 8px 24px rgba(0, 0, 0, 0.12);
        transition: all 0.3s ease;
        
        &:hover {
          transform: scale(1.05);
          box-shadow: 0 12px 32px rgba(0, 0, 0, 0.18);
        }
      }
      
      .avatar-overlay {
        position: absolute;
        bottom: -8px;
        right: -8px;
        opacity: 0;
        transition: opacity 0.3s ease;
        
        .avatar-upload {
          .el-button {
            box-shadow: 0 4px 16px rgba(64, 158, 255, 0.3);
            border: 2px solid #ffffff;
            
            &:hover {
              transform: scale(1.1);
              box-shadow: 0 6px 20px rgba(64, 158, 255, 0.4);
            }
          }
        }
      }
      
      &:hover .avatar-overlay {
        opacity: 1;
      }
    }
    
    .avatar-actions {
      display: flex;
      gap: 8px;

      .el-button {
        border-radius: 12px;
        font-size: 12px;
        font-weight: 600;
        transition: all 0.3s ease;

        &:hover {
          transform: translateY(-2px);
          box-shadow: 0 4px 12px rgba(0, 0, 0, 0.15);
        }
      }
    }
  }
  
  // 快速信息卡片
  .quick-info-cards {
    display: grid;
    grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
    gap: 16px;
    margin-bottom: 24px;

    // 平板和手机优化
    @media (max-width: 768px) {
      grid-template-columns: repeat(auto-fit, minmax(150px, 1fr));
      gap: 12px;
      margin-bottom: 20px;
    }

    @media (max-width: 480px) {
      grid-template-columns: 1fr 1fr;
      gap: 8px;
      margin-bottom: 16px;
    }
    
    .info-card {
      background: white;
      border: none;
      border-radius: 12px;
      padding: 20px;
      display: flex;
      align-items: center;
      gap: 16px;
      transition: all 0.3s ease;
      position: relative;
      overflow: hidden;
      box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);

      &::before {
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

      &:hover {
        transform: translateY(-4px);
        box-shadow: 0 8px 25px rgba(64, 158, 255, 0.15);

        &::before {
          opacity: 1;
        }
      }
      
      .card-icon {
        width: 48px;
        height: 48px;
        border-radius: 12px;
        background: linear-gradient(135deg, #409EFF, #67C23A);
        display: flex;
        align-items: center;
        justify-content: center;
        color: white;
        font-size: 24px;
        flex-shrink: 0;
        transition: all 0.3s ease;

        &:hover {
          transform: scale(1.05);
          box-shadow: 0 6px 16px rgba(64, 158, 255, 0.4);
        }
      }

      &.age-card .card-icon {
        background: linear-gradient(135deg, #409EFF, #67C23A);
      }

      &.gender-card .card-icon {
        background: linear-gradient(135deg, #E6A23C, #F56C6C);
      }

      &.type-card .card-icon {
        background: linear-gradient(135deg, #909399, #606266);
      }

      &.breed-card .card-icon {
        background: linear-gradient(135deg, #67C23A, #E6A23C);
      }
      
      .card-content {
        flex: 1;
        min-width: 0;
        
        .card-label {
          font-size: 12px;
          font-weight: 600;
          color: #6c757d;
          text-transform: uppercase;
          letter-spacing: 0.5px;
          margin-bottom: 4px;
        }
        
        .card-value {
          font-size: 16px;
          font-weight: 700;
          color: #212529;
          margin-bottom: 8px;
        }
        
        .age-unit-selector {
          margin-top: 8px;

          .el-radio-button {
            --el-radio-button-font-size: 11px;

            .el-radio-button__inner {
              border-radius: 12px;
              font-size: 12px;
              padding: 6px 12px;
              font-weight: 600;
              transition: all 0.3s ease;
              border: 1px solid #e5e7eb;

              &:hover {
                border-color: #409EFF;
                box-shadow: 0 2px 8px rgba(64, 158, 255, 0.15);
              }
            }

            &.is-active .el-radio-button__inner {
              background: linear-gradient(135deg, #409EFF, #67C23A);
              border-color: #409EFF;
              box-shadow: 0 4px 12px rgba(64, 158, 255, 0.3);
            }
          }
        }
      }
    }
  }
}

// 详细表单区域
.detail-form {
  .form-section {
    .form-section-title {
      display: flex;
      align-items: center;
      gap: 8px;
      margin: 0 0 20px 0;
      font-size: 16px;
      font-weight: 600;
      color: #374151;
      
      .el-icon {
        font-size: 18px;
        color: #667eea;
      }
    }
    
    .modern-form {
      .form-grid {
        display: grid;
        grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
        gap: 12px;
        
        .form-item {
          margin-bottom: 0 !important;
          
          .el-form-item__label {
            font-weight: 600;
            color: #374151;
            margin-bottom: 4px;
          }
          
          .modern-input,
          .modern-select,
          .modern-date-picker {
            .el-input__wrapper,
            .el-select__wrapper {
              border-radius: 12px;
              box-shadow: 0 2px 8px rgba(0, 0, 0, 0.06);
              border: 1px solid #e5e7eb;
              transition: all 0.3s ease;
              
              &:hover {
                border-color: #667eea;
                box-shadow: 0 4px 12px rgba(102, 126, 234, 0.15);
              }
              
              &.is-focus {
                border-color: #667eea;
                box-shadow: 0 0 0 3px rgba(102, 126, 234, 0.1);
              }
            }
          }
          
          .option-content {
            display: flex;
            align-items: center;
            gap: 8px;
          }
        }
      }
    }
  }
}

// 标签管理器样式
.tags-manager {
  // 这里可以添加特定的标签管理器样式
}

// 备注编辑器样式
.notes-editor {
  // 这里可以添加特定的备注编辑器样式
}

// 响应式设计优化
@media (min-width: 1600px) {
  .main-content .info-section {
    padding: 24px;
  }

  .sidebar-content {
    .tags-section,
    .notes-section {
      padding: 20px;
    }
  }
}

// 手机和小平板 (480px - 768px)
@media (max-width: 768px) {
  .pet-profile-view {
    padding: 16px;
  }



  .profile-header {
    flex-direction: column;
    gap: 16px;
    padding: 20px 16px;
    text-align: center;

    .header-actions {
      justify-content: center;
      flex-wrap: wrap;
      gap: 12px;

      .el-button {
        flex: 1;
        min-width: 120px;
        max-width: 160px;
        padding: 10px 20px;
        font-size: 13px;
      }
    }
  }

  .pet-overview {
    flex-direction: column;
    text-align: center;
    gap: 16px;
  }

  .detail-form .modern-form .form-grid {
    grid-template-columns: 1fr;
    gap: 12px;
  }

  .sidebar-content {
    display: flex;
    flex-direction: column;
    gap: 16px;
  }

  .main-content .info-section {
    padding: 16px;
  }

  .sidebar-content .tags-section,
  .sidebar-content .notes-section {
    padding: 16px;
  }
}

// 小手机 (320px - 480px)
@media (max-width: 480px) {
  .pet-profile-view {
    padding: 12px;
  }



  .profile-header {
    padding: 16px 12px;
    gap: 12px;

    .pet-name {
      font-size: 20px !important;
    }

    .header-actions {
      flex-direction: column;
      width: 100%;
      gap: 8px;

      .el-button {
        width: 100%;
        min-width: auto;
        max-width: none;
        padding: 12px 16px;
        font-size: 14px;
      }
    }
  }

  .pet-overview {
    gap: 12px;
  }

  .main-content .info-section {
    padding: 16px 12px;
    min-height: auto;
    border-radius: 12px;
  }

  .sidebar-content {
    gap: 12px;

    .tags-section,
    .notes-section {
      padding: 16px 12px;
      border-radius: 12px;
    }
  }

  .detail-form .modern-form .form-grid {
    gap: 8px;

    .form-item {
      .el-form-item__label {
        font-size: 11px;
      }

      .el-input__wrapper {
        border-radius: 8px;
      }
    }
  }

  // 统计卡片优化
  .quick-stats {
    gap: 8px;

    .stat-card {
      padding: 12px;
      border-radius: 10px;

      .card-icon {
        width: 32px;
        height: 32px;
        font-size: 16px;
      }

      .card-content {
        .card-value {
          font-size: 14px;
        }

        .card-label {
          font-size: 11px;
        }
      }
    }
  }
}

// 动画效果
@keyframes fadeInUp {
  from {
    opacity: 0;
    transform: translateY(30px);
  }
  to {
    opacity: 1;
    transform: translateY(0);
  }
}

.profile-container {
  animation: fadeInUp 0.6s ease-out;
}

.info-section,
.tags-section,
.notes-section {
  animation: fadeInUp 0.6s ease-out;
  animation-fill-mode: both;
}

.tags-section {
  animation-delay: 0.1s;
}

.notes-section {
  animation-delay: 0.2s;
}

// 通用响应式工具类
.responsive-text {
  font-size: clamp(14px, 2vw, 18px);
  line-height: 1.5;
}

.responsive-title {
  font-size: clamp(18px, 3vw, 24px);
  line-height: 1.3;
}

.responsive-padding {
  padding: clamp(12px, 2vw, 24px);
}

.responsive-margin {
  margin: clamp(8px, 1.5vw, 20px);
}

// 响应式网格工具类
.responsive-grid {
  display: grid;
  gap: 20px;

  @media (min-width: 1200px) {
    grid-template-columns: 2fr 1.5fr;
  }

  @media (max-width: 1199px) {
    grid-template-columns: 1fr;
    gap: 16px;
  }

  @media (max-width: 768px) {
    gap: 12px;
  }
}

// 确保在所有设备上的可访问性
@media (prefers-reduced-motion: reduce) {
  .info-section,
  .tags-section,
  .notes-section {
    animation: none;
  }

  .el-card {
    transition: none;
  }
}

// 高对比度模式支持
@media (prefers-contrast: high) {
  .info-section,
  .tags-section,
  .notes-section {
    border: 2px solid var(--el-border-color);
    background: var(--el-bg-color);
  }
}
</style>