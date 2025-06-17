<template>
  <div class="pet-profile-view">
    <!-- 空状态 -->
    <div v-if="!currentPetId && !pet.id" class="empty-state">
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
      <!-- 顶部操作栏 -->
      <div class="profile-header">
        <div class="header-info">
          <div class="pet-name-section">
            <h1 class="pet-name">{{ pet.name || '新宠物' }}</h1>
            <div class="pet-meta" v-if="pet.type || pet.species">
              <el-tag v-if="pet.type" type="info" size="small">{{ pet.type }}</el-tag>
              <el-tag v-if="pet.species" type="info" size="small">{{ pet.species }}</el-tag>
            </div>
          </div>
        </div>
        <div class="header-actions">
          <el-button type="primary" @click="saveProfile" :loading="saving" size="large">
            <el-icon><Check /></el-icon>
            保存档案
          </el-button>
          <el-button type="danger" @click="deleteProfile" v-if="pet.id" size="large" plain>
            <el-icon><Delete /></el-icon>
            删除宠物
          </el-button>
        </div>
      </div>
      
      <!-- 主要内容区域 -->
      <div v-if="pet.id" class="profile-content">
        <!-- 左侧主要信息 -->
        <div class="main-content">
          <!-- 基本信息卡片 -->
          <div class="info-section">
            <div class="section-header">
              <h3 class="section-title">
                <el-icon><User /></el-icon>
                基本信息
              </h3>
            </div>
            
            <div class="info-content">
              <!-- 头像区域 -->
              <div class="avatar-section">
                <div class="avatar-container">
                  <div class="avatar-wrapper">
                    <el-avatar 
                      :size="120" 
                      :src="pet.avatar_url" 
                      :icon="UserFilled"
                      class="pet-avatar"
                    />
                    <div class="avatar-overlay">
                      <el-upload
                        ref="avatarUpload"
                        :show-file-list="false"
                        :before-upload="beforeAvatarUpload"
                        :http-request="uploadAvatar"
                        accept="image/*"
                        class="avatar-upload"
                      >
                        <el-button type="primary" size="small" circle>
                          <el-icon><Camera /></el-icon>
                        </el-button>
                      </el-upload>
                    </div>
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
                
                <!-- 快速信息卡片 -->
                <div class="quick-info-cards">
                  <div class="info-card age-card">
                    <div class="card-icon">
                      <el-icon><Calendar /></el-icon>
                    </div>
                    <div class="card-content">
                      <div class="card-label">年龄</div>
                      <div class="card-value">{{ calculatedAge }}</div>
                      <el-radio-group v-model="ageUnit" size="small" class="age-unit-selector">
                        <el-radio-button value="year">年/月</el-radio-button>
                        <el-radio-button value="month">月/天</el-radio-button>
                        <el-radio-button value="week">周/天</el-radio-button>
                      </el-radio-group>
                    </div>
                  </div>
                  
                  <div class="info-card gender-card" v-if="pet.gender">
                    <div class="card-icon">
                      <el-icon v-if="pet.gender === 'male'" color="#409EFF"><Male /></el-icon>
                      <el-icon v-else-if="pet.gender === 'female'" color="#F56C6C"><Female /></el-icon>
                      <el-icon v-else color="#909399"><QuestionFilled /></el-icon>
                    </div>
                    <div class="card-content">
                      <div class="card-label">性别</div>
                      <div class="card-value">
                        <el-tag :type="pet.gender === 'male' ? 'primary' : pet.gender === 'female' ? 'danger' : 'info'">
                          {{ pet.gender === 'male' ? '雄性' : pet.gender === 'female' ? '雌性' : '未知' }}
                        </el-tag>
                      </div>
                    </div>
                  </div>
                  
                  <div class="info-card type-card" v-if="pet.type">
                    <div class="card-icon">
                      <el-icon><Star /></el-icon>
                    </div>
                    <div class="card-content">
                      <div class="card-label">类型</div>
                      <div class="card-value">{{ pet.type }}</div>
                    </div>
                  </div>
                  
                  <div class="info-card breed-card" v-if="pet.species">
                    <div class="card-icon">
                      <el-icon><Medal /></el-icon>
                    </div>
                    <div class="card-content">
                      <div class="card-label">品种</div>
                      <div class="card-value">{{ pet.species }}</div>
                    </div>
                  </div>
                </div>
              </div>
              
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
                    </div>
                  </el-form>
                </div>
              </div>
            </div>
          </div>
        </div>
        
        <!-- 右侧辅助信息 -->
        <div class="sidebar-content">
          <!-- 标签管理 -->
          <div class="tags-section">
            <div class="section-header">
              <h3 class="section-title">
                <el-icon><Collection /></el-icon>
                标签管理
              </h3>
            </div>
            <div class="section-content">
              <PetTagsManager 
                :pet-id="pet.id" 
                @tags-updated="handleTagsUpdated"
                class="tags-manager"
              />
            </div>
          </div>
          
          <!-- 备注信息 -->
          <div class="notes-section">
            <div class="section-header">
              <h3 class="section-title">
                <el-icon><EditPen /></el-icon>
                备注信息
              </h3>
            </div>
            <div class="section-content">
              <PetNotesEditor 
                :pet-id="pet.id" 
                :notes="pet.notes"
                @notes-updated="handleNotesUpdated"
                class="notes-editor"
              />
            </div>
          </div>
        </div>
      </div>
      
      <el-empty v-else description="正在加载宠物信息或当前无选中宠物..." />
    </div>
  </div>
</template>

<script>
import { ref, computed, onMounted, inject, watch, onBeforeUnmount } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { useRouter, useRoute } from 'vue-router';
import { UserFilled, Upload, Delete, Check, User, Camera, Male, Female, QuestionFilled, Collection, EditPen, Calendar, Star, Medal, Edit } from '@element-plus/icons-vue';
import PetTagsManager from '@/components/pet/PetTagsManager.vue';
import PetNotesEditor from '@/components/pet/PetNotesEditor.vue';

// 字符编码处理函数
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
    PetTagsManager,
    PetNotesEditor
  },
  setup() {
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
      gender: '',
      avatar_url: '',
      avatar_path: '',
      notes: ''
    });

    // 处理路由参数中的编码问题
    const getPetByNameOrId = (nameOrId) => {
      if (!nameOrId) return null;
      try {
        const decoded = decodeURIComponent(nameOrId);
        console.log('路由参数解码前:', nameOrId);
        console.log('路由参数解码后:', decoded);
        return decoded;
      } catch (error) {
        console.error('解码参数失败:', error);
        return nameOrId;
      }
    };

    // 优先使用localStorage中的值
    const currentPetId = ref(localStorage.getItem('currentPetId'));
    const ageUnit = ref('year'); // year, month, week
    const saving = ref(false);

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

        // 上传新头像到 Supabase Storage
        const { data: uploadData, error: uploadError } = await supabase.storage
          .from(AVATAR_BUCKET_NAME)
          .upload(filePath, file);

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

    const fetchPetProfile = async (petNameOrId) => {
      if (!petNameOrId) {
        pet.value = { 
          id: null, 
          name: '', 
          type: '', 
          species: '', 
          birth_date: '', 
          gender: '', 
          avatar_url: '',
          avatar_path: '',
          notes: ''
        };
        return;
      }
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
            notes: ensureUtf8(data.notes || '')
          };
          
          console.log('获取到的宠物数据:', {
            原始name: data.name,
            处理后name: pet.value.name,
            原始type: data.type,
            处理后type: pet.value.type
          });
        } else {
          pet.value = { 
            id: null, 
            name: '', 
            type: '', 
            species: '', 
            birth_date: '', 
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
          gender: '', 
          avatar_url: '',
          avatar_path: '',
          notes: ''
        };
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

    // 保存宠物档案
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
          gender: pet.value.gender,
          notes: prepareForSave(pet.value.notes)
        };
        
        console.log('准备保存的数据:', updateData);
        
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
      console.log('Tags updated:', tags);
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
      calculatedAge,
      saving,
      beforeAvatarUpload,
      uploadAvatar,
      removeAvatar,
      saveProfile,
      deleteProfile,
      handleTagsUpdated,
      handleNotesUpdated,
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
      EditPen
    };
  }
};
</script>

<style scoped lang="scss">
.pet-profile-view {
  min-height: 100vh;
  background: linear-gradient(135deg, #f5f7fa 0%, #c3cfe2 100%);
  padding: 0;
  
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
    max-width: 1400px;
    margin: 0 auto;
    padding: 24px;
  }
}

// 顶部操作栏
.profile-header {
  display: flex;
  justify-content: space-between;
  align-items: center;
  margin-bottom: 32px;
  padding: 24px 32px;
  background: rgba(255, 255, 255, 0.95);
  backdrop-filter: blur(10px);
  border-radius: 20px;
  box-shadow: 0 8px 32px rgba(0, 0, 0, 0.1);
  border: 1px solid rgba(255, 255, 255, 0.2);
  
  .header-info {
    .pet-name-section {
      .pet-name {
        margin: 0 0 8px 0;
        font-size: 28px;
        font-weight: 700;
        color: #2c3e50;
        background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
        -webkit-background-clip: text;
        -webkit-text-fill-color: transparent;
        background-clip: text;
      }
      
      .pet-meta {
        display: flex;
        gap: 8px;
        
        .el-tag {
          border-radius: 12px;
          font-weight: 500;
        }
      }
    }
  }
  
  .header-actions {
    display: flex;
    gap: 16px;
    
    .el-button {
      border-radius: 12px;
      font-weight: 600;
      transition: all 0.3s ease;
      
      &:hover {
        transform: translateY(-2px);
        box-shadow: 0 8px 25px rgba(0, 0, 0, 0.15);
      }
    }
  }
}

// 主要内容区域
.profile-content {
  display: grid;
  grid-template-columns: 2fr 1fr; /* 左侧主要内容占2份，右侧辅助内容占1份 */
  gap: 24px; /* 左右两列之间的间距 */
  align-items: stretch; /* 使列等高 */
}

// 左侧主要内容
.main-content {
  display: flex;
  flex-direction: column;
  height: 100%; /* 确保在 stretch 模式下能拉伸 */
  
  .info-section {
    flex-grow: 1; /* 确保基本信息卡片填充可用高度 */
    background: rgba(255, 255, 255, 0.95);
    backdrop-filter: blur(10px);
    border-radius: 24px;
    padding: 32px;
    box-shadow: 0 12px 40px rgba(0, 0, 0, 0.1);
    border: 1px solid rgba(255, 255, 255, 0.2);
    transition: all 0.3s ease;
    
    &:hover {
      transform: translateY(-4px);
      box-shadow: 0 20px 60px rgba(0, 0, 0, 0.15);
    }

    .info-content {
      display: grid;
      grid-template-columns: 280px 1fr; /* 左侧头像/摘要区，右侧表单区 */
      gap: 20px; /* 头像/摘要区与表单区之间的间距 */

      @media (max-width: 992px) {
        grid-template-columns: 1fr;
      }

      .pet-overview {
        display: flex;
        flex-direction: column;
        align-items: center;
        gap: 16px; /* 缩小头像与摘要信息块之间的间距 */
        margin-bottom: 16px; /* 缩小摘要信息块与下方表单的间距 */
        padding: 0;
        background: none;
        border: none;
        border-radius: 0;
        
        .avatar-container {
          display: flex;
          flex-direction: column;
          align-items: center;
          gap: 16px;
          
          .avatar-wrapper {
            position: relative;
            
            .pet-avatar {
              border: 4px solid #ffffff;
              box-shadow: 0 8px 32px rgba(0, 0, 0, 0.15);
              transition: all 0.3s ease;
              
              &:hover {
                transform: scale(1.05);
                box-shadow: 0 12px 40px rgba(0, 0, 0, 0.2);
              }
            }
            
            .avatar-overlay {
              position: absolute;
              bottom: -8px;
              right: -8px;
              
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
          }
          
          .avatar-actions {
            .el-button {
              border-radius: 8px;
              font-size: 12px;
            }
          }
        }
        
        .pet-summary {
          flex: none;
          width: 100%;
          max-width: 200px;
          margin: 0 auto;
          display: flex;
          flex-direction: column;
          gap: 8px; /* 缩小年龄和性别项之间的垂直间距 */
          justify-content: flex-start;
          align-items: flex-start;
          padding: 0;
          
          .summary-item {
            flex: none; 
            min-width: auto; 
            width: 100%; /* 确保占据父容器 .pet-summary 的全部宽度 */
            text-align: left; /* 文本左对齐 */
            padding-left: 0; 

            .label {
              display: block;
              font-size: 14px;
              font-weight: 600;
              color: #6b7280;
              margin-bottom: 4px; 
              text-align: left; /* 标签文本左对齐 */
            }
            
            .age-info {
              display: flex;
              flex-direction: row;
              align-items: center;
              gap: 8px;
              justify-content: flex-start; /* 年龄信息块左对齐 */
              
              .age-value {
                font-size: 24px;
                font-weight: 700;
                color: #667eea;
                margin: 0;
              }
              
              .age-unit-selector {
                display: flex;
                .el-radio-button {
                  .el-radio-button__inner {
                    border-radius: 8px;
                    font-size: 12px;
                    padding: 6px 12px;
                  }
                }
              }
            }
            
            .el-tag {
              font-size: 14px;
              font-weight: 600;
              border-radius: 12px;
              padding: 8px 16px;
            }
          }
        }
      }

      .detail-form {
        .modern-form {
          .form-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
            gap: 12px; /* 表单项之间的间距 */
            
            .form-item {
              margin-bottom: 0 !important; /* 移除表单项默认的底部外边距 */
              .el-form-item__label {
                font-weight: 600;
                color: #374151;
                margin-bottom: 4px; /* 标签与输入框之间的间距 */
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
  }
}

// 右侧辅助信息
.sidebar-content {
  display: flex;
  flex-direction: column;
  gap: 32px; /* 标签管理和备注信息卡片之间的间距 */
  
  .tags-section,
  .notes-section {
    background: rgba(255, 255, 255, 0.95);
    backdrop-filter: blur(10px);
    border-radius: 24px;
    padding: 32px;
    box-shadow: 0 12px 40px rgba(0, 0, 0, 0.1);
    border: 1px solid rgba(255, 255, 255, 0.2);
    transition: all 0.3s ease;
    flex-grow: 1; /* 让它们各自填充可用高度 */
    
    &:hover {
      transform: translateY(-4px);
      box-shadow: 0 20px 60px rgba(0, 0, 0, 0.15);
    }
  }
}

// 通用区块标题
.section-header {
  margin-bottom: 24px;
  
  .section-title {
    display: flex;
    align-items: center;
    gap: 12px;
    margin: 0;
    font-size: 20px;
    font-weight: 600;
    color: #2c3e50;
    
    .el-icon {
      font-size: 22px;
      color: #667eea;
    }
  }
}

// 宠物概览区域
.pet-overview {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 16px; /* 缩小头像与摘要信息块之间的间距 */
  margin-bottom: 16px; /* 缩小摘要信息块与下方表单的间距 */
  padding: 0;
  background: none;
  border: none;
  border-radius: 0;
  
  .avatar-container {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 16px;
    
    .avatar-wrapper {
      position: relative;
      
      .pet-avatar {
        border: 4px solid #ffffff;
        box-shadow: 0 8px 32px rgba(0, 0, 0, 0.15);
        transition: all 0.3s ease;
        
        &:hover {
          transform: scale(1.05);
          box-shadow: 0 12px 40px rgba(0, 0, 0, 0.2);
        }
      }
      
      .avatar-overlay {
        position: absolute;
        bottom: -8px;
        right: -8px;
        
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
    }
    
    .avatar-actions {
      .el-button {
        border-radius: 8px;
        font-size: 12px;
      }
    }
  }
  
  .pet-summary {
    flex: none;
    width: 100%;
    max-width: 200px;
    margin: 0 auto;
    display: flex;
    flex-direction: column;
    gap: 8px; /* 缩小年龄和性别项之间的垂直间距 */
    justify-content: flex-start;
    align-items: flex-start;
    padding: 0;
    
    .summary-item {
      flex: none; 
      min-width: auto; 
      width: 100%; /* 确保占据父容器 .pet-summary 的全部宽度 */
      text-align: left; /* 文本左对齐 */
      padding-left: 0; 

      .label {
        display: block;
        font-size: 14px;
        font-weight: 600;
        color: #6b7280;
        margin-bottom: 4px; 
        text-align: left; /* 标签文本左对齐 */
      }
      
      .age-info {
        display: flex;
        flex-direction: row;
        align-items: center;
        gap: 8px;
        justify-content: flex-start; /* 年龄信息块左对齐 */
        
        .age-value {
          font-size: 24px;
          font-weight: 700;
          color: #667eea;
          margin: 0;
        }
        
        .age-unit-selector {
          display: flex;
          .el-radio-button {
            .el-radio-button__inner {
              border-radius: 8px;
              font-size: 12px;
              padding: 6px 12px;
            }
          }
        }
      }
      
      .el-tag {
        font-size: 14px;
        font-weight: 600;
        border-radius: 12px;
        padding: 8px 16px;
      }
    }
  }
}

// 详细表单区域
.detail-form {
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

// 标签管理器样式
.tags-manager {
  // 这里可以添加特定的标签管理器样式
}

// 备注编辑器样式
.notes-editor {
  // 这里可以添加特定的备注编辑器样式
}

// 响应式设计
@media (max-width: 1200px) {
  .profile-content {
    grid-template-columns: 1fr;
    gap: 24px;
  }
  
  .sidebar-content {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 24px;
  }
}

@media (max-width: 768px) {
  .pet-profile-view {
    .profile-container {
      padding: 16px;
    }
  }
  
  .profile-header {
    flex-direction: column;
    gap: 20px;
    padding: 20px;
    text-align: center;
    
    .header-actions {
      justify-content: center;
      flex-wrap: wrap;
    }
  }
  
  .pet-overview {
    flex-direction: column;
    text-align: center;
    gap: 20px;
  }
  
  .detail-form .modern-form .form-grid {
    grid-template-columns: 1fr;
    gap: 16px;
  }
  
  .sidebar-content {
    display: flex;
    flex-direction: column;
    gap: 16px;
  }
}

@media (max-width: 480px) {
  .profile-header {
    .pet-name {
      font-size: 22px !important;
    }
    
    .header-actions {
      .el-button {
        flex: 1;
        min-width: 120px;
      }
    }
  }
  
  .main-content .info-section {
    padding: 20px;
  }
  
  .sidebar-content .tags-section,
  .sidebar-content .notes-section {
    padding: 16px;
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
</style>