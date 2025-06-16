<template>
  <div class="pet-profile-view">
    <div v-if="!currentPetId && !pet.id">
      <el-empty description="请先在左侧选择或添加一个宠物" />
    </div>
    <div v-else>
      <h2>宠物档案详情</h2>
      <el-form :model="pet" label-width="120px" v-if="pet.id">
        <el-form-item label="宠物昵称" required>
          <el-input v-model="pet.name" />
        </el-form-item>
        <el-form-item label="宠物类型">
          <el-input v-model="pet.type" placeholder="例如：猫、狗、兔子" />
        </el-form-item>
        <el-form-item label="宠物品种">
          <el-input v-model="pet.species" placeholder="例如：拉布拉多、英国短毛猫" />
        </el-form-item>
        <el-form-item label="出生日期">
          <el-date-picker 
            v-model="pet.birth_date" 
            type="date" 
            placeholder="选择日期" 
            format="YYYY-MM-DD"
            value-format="YYYY-MM-DD"
            style="width: 100%;"
          />
        </el-form-item>
        <el-form-item label="性别">
          <el-select v-model="pet.gender" placeholder="选择性别" style="width: 100%;">
            <el-option label="雄性" value="雄性"></el-option>
            <el-option label="雌性" value="雌性"></el-option>
            <el-option label="未知" value="未知"></el-option>
          </el-select>
        </el-form-item>
        <el-form-item label="年龄">
          <span>{{ calculatedAge }}</span>
          <el-radio-group v-model="ageUnit" style="margin-left: 20px;">
            <el-radio-button value="year">年/月</el-radio-button>
            <el-radio-button value="month">月/天</el-radio-button>
            <el-radio-button value="week">周/天</el-radio-button>
          </el-radio-group>
        </el-form-item>
        <el-form-item :label="`体重 (${weightUnit})`">
          <el-input-number 
            v-model="displayWeight" 
            :min="0" 
            :precision="weightUnit === 'g' ? 0 : 2" 
            @change="handleDisplayWeightChange"
            style="width: 200px;"
          />
          <div style="margin-top: 8px; color: #909399; font-size: 12px;">
            体重单位可在设置页面统一配置
          </div>
        </el-form-item>
        <el-form-item label="头像">
          <div class="avatar-section">
            <div class="avatar-display">
              <el-avatar 
                :size="100" 
                :src="pet.avatar_url" 
                :icon="UserFilled"
                class="pet-avatar"
              />
            </div>
            <div class="avatar-actions">
              <el-upload
                ref="avatarUpload"
                :show-file-list="false"
                :before-upload="beforeAvatarUpload"
                :http-request="uploadAvatar"
                accept="image/*"
              >
                <el-button type="primary" size="small">
                  <el-icon><Upload /></el-icon>
                  上传头像
                </el-button>
              </el-upload>
              <el-button 
                v-if="pet.avatar_url" 
                type="danger" 
                size="small" 
                @click="removeAvatar"
                style="margin-left: 10px;"
              >
                <el-icon><Delete /></el-icon>
                删除头像
              </el-button>
            </div>
          </div>
        </el-form-item>
        <el-form-item>
          <el-button type="primary" @click="saveProfile">保存</el-button>
          <el-button type="danger" @click="deleteProfile" style="margin-left: 10px;" v-if="pet.id">删除宠物</el-button>
        </el-form-item>
      </el-form>
       <el-empty v-else description="正在加载宠物信息或当前无选中宠物..." />
    </div>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, inject, watch } from 'vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { useRouter, useRoute } from 'vue-router';
import { UserFilled, Upload, Delete } from '@element-plus/icons-vue';
import { globalSettings, convertWeight } from '@/utils/settings';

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

const supabase = inject('supabase');
const router = useRouter();
const route = useRoute();

const pet = ref({
  id: null,
  name: '',
  type: '',
  species: '',
  birth_date: '',
  gender: '',
  weight: null, // 存储克为单位的体重
  avatar_url: '' // 头像URL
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
// 使用全局设置的体重单位
const weightUnit = ref(globalSettings.weightUnit);
const displayWeight = ref(0);

// 路由参数监听器将在fetchPetProfile函数定义后设置

// 监听全局设置变化
watch(() => globalSettings.weightUnit, (newUnit) => {
  weightUnit.value = newUnit;
}, { immediate: true });

watch(weightUnit, (newUnit) => {
  if (pet.value.weight === null) {
    displayWeight.value = 0;
    return;
  }
  // 使用全局转换函数
  const weightInKg = pet.value.weight / 1000;
  displayWeight.value = Number(convertWeight(weightInKg, 'kg', newUnit));
});

watch(() => pet.value.weight, (newRawWeight) => {
    if (newRawWeight === null) {
        displayWeight.value = 0;
        return;
    }
    // 使用全局转换函数
    const weightInKg = newRawWeight / 1000;
    displayWeight.value = Number(convertWeight(weightInKg, 'kg', weightUnit.value));
}, { immediate: true });

const handleDisplayWeightChange = (value) => {
    if (value === null || value === undefined) {
        pet.value.weight = null;
        return;
    }
    // 使用全局转换函数，先转换为千克，再转换为克存储
    const weightInKg = convertWeight(value, weightUnit.value, 'kg');
    pet.value.weight = Math.round(weightInKg * 1000);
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
    pet.value = { id: null, name: '', type: '', species: '', birth_date: '', gender: '', weight: null, avatar_url: '' };
    displayWeight.value = 0;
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
        species: ensureUtf8(data.species)
      };
      
      console.log('获取到的宠物数据:', {
        原始name: data.name,
        处理后name: pet.value.name,
        原始type: data.type,
        处理后type: pet.value.type
      });
      
      // 从 weight_records 表获取最新体重
      const { data: latestWeightData, error: latestWeightError } = await supabase
        .from('weight_records')
        .select('weight')
        .eq('pet_id', data.id)
        .order('date', { ascending: false })
        .limit(1)
        .single();
      
      if (latestWeightError && latestWeightError.code !== 'PGRST116') { // PGRST116: no rows found
        throw latestWeightError;
      }
      
      // 设置体重值（从weight_records表获取，单位为克）
      if (latestWeightData && latestWeightData.weight) {
        pet.value.weight = latestWeightData.weight;
      } else {
        pet.value.weight = null;
      }
      
      // 触发 displayWeight 更新
      if (pet.value.weight !== null) {
        if (weightUnit.value === 'g') displayWeight.value = Number(pet.value.weight);
        else if (weightUnit.value === 'kg') displayWeight.value = Number((pet.value.weight / 1000).toFixed(2));
        else if (weightUnit.value === 'lb') displayWeight.value = Number((pet.value.weight / 453.592).toFixed(2));
        else displayWeight.value = Number(pet.value.weight); // 默认g
      } else {
        displayWeight.value = 0;
      }

    } else {
        pet.value = { id: null, name: '', type: '', species: '', birth_date: '', gender: '', weight: null, avatar_url: '' };
        displayWeight.value = 0;
    }
  } catch (error) {
    console.error('获取宠物档案失败:', error.message);
    ElMessage.error('获取宠物档案失败: ' + error.message);
    pet.value = { id: null, name: '', type: '', species: '', birth_date: '', gender: '', weight: null, avatar_url: '' };
    displayWeight.value = 0;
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

const saveProfile = async () => {
  if (!pet.value.id) {
    ElMessage.error('没有选择要保存的宠物');
    return;
  }
  if (!pet.value.name.trim()) {
    ElMessage.error('宠物昵称不能为空');
    return;
  }
  try {
    // 更新宠物基本信息，确保中文字符正确保存
    const updateData = {
      name: prepareForSave(pet.value.name),
      type: prepareForSave(pet.value.type),
      species: prepareForSave(pet.value.species),
      birth_date: pet.value.birth_date,
      gender: pet.value.gender
    };
    
    console.log('准备保存的数据:', updateData);
    
    const { data, error } = await supabase
      .from('pets')
      .update(updateData)
      .eq('id', pet.value.id);
    if (error) throw error;
    
    // 如果体重有变化，添加新的体重记录
    if (pet.value.weight !== null && typeof pet.value.weight === 'number' && !isNaN(pet.value.weight)) {
      // 获取当前最新体重记录
      const { data: latestWeightData, error: latestWeightError } = await supabase
        .from('weight_records')
        .select('weight')
        .eq('pet_id', pet.value.id)
        .order('date', { ascending: false })
        .limit(1)
        .single();
      
      // 如果没有体重记录或体重发生了变化，则添加新记录
      const shouldAddWeightRecord = !latestWeightData || latestWeightData.weight !== pet.value.weight;
      
      if (shouldAddWeightRecord) {
        const { error: weightError } = await supabase
          .from('weight_records')
          .insert({
            pet_id: pet.value.id,
            weight: pet.value.weight,
            date: new Date().toISOString().split('T')[0], // 今天的日期
            notes: '通过档案编辑更新'
          });
        if (weightError) {
          console.error('保存体重记录失败:', weightError.message);
          ElMessage.warning('宠物档案保存成功，但体重记录保存失败: ' + weightError.message);
        }
      }
    }
    
    ElMessage.success('宠物档案保存成功！');
    // 通知 SidebarMenu 更新宠物列表（如果名称更改）
    window.dispatchEvent(new CustomEvent('petsUpdated'));
    // 通知主页更新体重显示
    window.dispatchEvent(new CustomEvent('weightUpdated'));
  } catch (error) {
    console.error('保存宠物档案失败:', error.message);
    ElMessage.error('保存宠物档案失败: ' + error.message);
  }
};

const deleteProfile = async () => {
  if (!pet.value.id) {
    ElMessage.error('没有选择要删除的宠物');
    return;
  }
  try {
    await ElMessageBox.confirm(
      `确定要删除宠物 “${pet.value.name}” 的所有信息吗？此操作不可恢复。`,
      '警告',
      {
        confirmButtonText: '确定删除',
        cancelButtonText: '取消',
        type: 'warning',
      }
    );
    // 首先删除与该宠物相关的记录，例如 health_records, reminders, expenses, photos, weight_records
    // 为简化，这里只演示删除宠物本身，实际应用中需要处理级联删除或给出提示
    const tablesToDeleteFrom = ['health_records', 'reminders', 'expenses', 'photos', 'weight_records'];
    for (const table of tablesToDeleteFrom) {
        const { error: deleteRelatedError } = await supabase
            .from(table)
            .delete()
            .eq('pet_id', pet.value.id);
        if (deleteRelatedError) {
            console.warn(`删除 ${table} 中关联记录失败:`, deleteRelatedError.message);
            // 可以选择在这里抛出错误并停止，或者继续删除宠物主记录
        }
    }

    const { error } = await supabase
      .from('pets')
      .delete()
      .eq('id', pet.value.id);
    if (error) throw error;
    ElMessage.success('宠物档案已删除！');
    localStorage.removeItem('currentPetId');
    window.dispatchEvent(new CustomEvent('petsUpdated')); // 通知更新列表
    window.dispatchEvent(new CustomEvent('currentPetChanged', { detail: { petId: null } })); // 通知当前宠物已更改
    router.push('/'); // 返回首页或选择一个默认页面
  } catch (error) {
    if (error !== 'cancel') { // 用户点击取消时不显示错误
        console.error('删除宠物档案失败:', error.message);
        ElMessage.error('删除宠物档案失败: ' + error.message);
    }
  }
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

import { onBeforeUnmount } from 'vue';
onBeforeUnmount(() => {
  window.removeEventListener('currentPetChanged', handleCurrentPetChanged);
});

</script>

<style scoped>
.pet-profile-view {
  padding: 20px;
}

.avatar-section {
  display: flex;
  align-items: center;
  gap: 20px;
}

.avatar-display {
  flex-shrink: 0;
}

.pet-avatar {
  border: 2px solid #e4e7ed;
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.1);
}

.avatar-actions {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.avatar-actions .el-button {
  width: 120px;
}
</style>