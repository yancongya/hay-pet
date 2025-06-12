<template>
  <div class="sidebar-menu">
    <!-- 宠物切换区域 -->
    <div class="pet-switcher">
      <el-select 
        v-model="currentPetId" 
        placeholder="选择宠物" 
        @change="handleSelectPet" 
        style="width: 100%; margin-bottom: 10px;"
        filterable
      >
        <el-option
          v-for="pet in pets"
          :key="pet.id"
          :label="pet.name"
          :value="pet.id.toString()"
        >
        </el-option>
        <template #empty>
          <div style="padding: 10px; text-align: center;">没有宠物，请先添加</div>
        </template>
      </el-select>
      <el-button type="primary" :icon="Plus" @click="openAddPetDialog" style="width: 100%;">添加新宠物</el-button>
    </div>

    <!-- 导航菜单 -->
    <el-menu :default-active="$route.path" class="el-menu-vertical-demo" router>
        <el-menu-item index="/">
          <el-icon><IconHome /></el-icon>
          <span>首页</span>
        </el-menu-item>
        <router-link v-if="currentPetId" :to="`/pet-profile/${currentPetId}`" custom v-slot="{ navigate, isActive, href }">
          <el-menu-item :index="href" @click="navigate" :class="{ 'is-active': isActive }">
            <el-icon><IconDocument /></el-icon>
            <span>宠物档案</span>
          </el-menu-item>
        </router-link>
        <el-menu-item v-else index="pet-profile-disabled" :disabled="true">
          <el-icon><IconDocument /></el-icon>
          <span>宠物档案</span>
        </el-menu-item>
        <router-link to="/health-records" custom v-slot="{ navigate, isActive }">
          <el-menu-item index="/health-records" @click="navigate" :class="{ 'is-active': isActive }">
            <el-icon><IconFirstAidKit /></el-icon>
            <span>健康记录</span>
          </el-menu-item>
        </router-link>
        <router-link to="/photo-album" custom v-slot="{ navigate, isActive }">
          <el-menu-item index="/photo-album" @click="navigate" :class="{ 'is-active': isActive }">
            <el-icon><IconPicture /></el-icon>
            <span>相册</span>
          </el-menu-item>
        </router-link>
        <router-link to="/reminders" custom v-slot="{ navigate, isActive }">
          <el-menu-item index="/reminders" @click="navigate" :class="{ 'is-active': isActive }">
            <el-icon><IconAlarmClock /></el-icon>
            <span>提醒事项</span>
          </el-menu-item>
        </router-link>
        <router-link to="/weight-tracking" custom v-slot="{ navigate, isActive }">
          <el-menu-item index="/weight-tracking" @click="navigate" :class="{ 'is-active': isActive }">
            <el-icon><IconScaleToOriginal /></el-icon>
            <span>体重追踪</span>
          </el-menu-item>
        </router-link>
        <!-- <router-link to="/expense-tracking" custom v-slot="{ navigate, isActive }">
          <el-menu-item index="/expense-tracking" @click="navigate" :class="{ 'is-active': isActive }">
            <el-icon><icon-money /></el-icon>
            <span>花费记录</span>
          </el-menu-item>
        </router-link> -->
        <!-- <router-link to="/settings" custom v-slot="{ navigate, isActive }">
          <el-menu-item index="/settings" @click="navigate" :class="{ 'is-active': isActive }">
            <el-icon><icon-setting /></el-icon>
            <span>设置</span>
          </el-menu-item>
        </router-link> -->
    </el-menu>
  </div>

  <!-- 添加宠物弹窗 -->
  <el-dialog v-model="showAddPetDialog" title="添加新宠物" width="400px">
    <el-form :model="newPetForm" label-width="80px">
      <el-form-item label="昵称" required>
        <el-input v-model="newPetForm.name" placeholder="请输入宠物昵称"></el-input>
      </el-form-item>
      <el-form-item label="类型">
        <el-input v-model="newPetForm.type" placeholder="例如：猫、狗、兔子"></el-input>
      </el-form-item>
c      <el-form-item label="品种">
        <el-input v-model="newPetForm.species" placeholder="例如：拉布拉多、英国短毛猫"></el-input>
      </el-form-item>
      <el-form-item label="生日">
        <el-date-picker
          v-model="newPetForm.birth_date"
          type="date"
          placeholder="选择出生日期"
          style="width: 100%;"
          format="YYYY-MM-DD"
          value-format="YYYY-MM-DD"
        ></el-date-picker>
      </el-form-item>
      <el-form-item label="性别">
        <el-select v-model="newPetForm.gender" placeholder="选择性别" style="width: 100%;">
          <el-option label="雄性" value="male"></el-option>
          <el-option label="雌性" value="female"></el-option>
          <el-option label="未知" value="unknown"></el-option>
        </el-select>
      </el-form-item>
      <el-form-item label="体重">
        <el-input-number v-model="newPetForm.weight" placeholder="请输入体重(kg)" :precision="2" :step="0.1" :min="0" style="width: 100%;"></el-input-number>
      </el-form-item>
    </el-form>
    <template #footer>
      <span class="dialog-footer">
        <el-button @click="showAddPetDialog = false">取消</el-button>
        <el-button type="primary" @click="handleAddPet">确定</el-button>
      </span>
    </template>
  </el-dialog>
</template>

<script setup>
import { ref, onMounted, inject, computed } from 'vue';
import { 
  User, 
  FirstAidKit as IconFirstAidKit, 
  Picture as IconPicture, 
  Bell as IconAlarmClock, 
  Money as IconMoney, 
  Setting as IconSetting, 
  Plus, 
  Document as IconDocument,
  ScaleToOriginal as IconScaleToOriginal, // Placeholder, ensure this icon exists or use another
  HomeFilled as IconHome // For Home menu item
} from '@element-plus/icons-vue';
import { ElMessage, ElMessageBox } from 'element-plus';
import { useRouter } from 'vue-router';

const router = useRouter();

const supabase = inject('supabase');
const pets = ref([]);
const currentPetId = ref(localStorage.getItem('currentPetId') || null);
const showAddPetDialog = ref(false);
const newPetForm = ref({
  name: '',
  type: '', // 例如: 猫, 狗
  species: '',
  birth_date: '',
  gender: '', // 例如:雄性, 雌性
  weight: null // 体重(kg)
});

const fetchPets = async () => {
  try {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      pets.value = [];
      return;
    }
    const { data, error } = await supabase
      .from('pets')
      .select('id, name')
      .eq('user_id', user.id);
    if (error) throw error;
    pets.value = data;
    if (data.length > 0 && !currentPetId.value) {
      // 如果没有当前选中的宠物，默认选中第一个
      handleSelectPet(data[0].id);
    } else if (currentPetId.value && !data.find(p => p.id.toString() === currentPetId.value)) {
      // 如果当前选中的宠物不存在于列表（可能已被删除），则清空
      handleSelectPet(data.length > 0 ? data[0].id : null);
    }
  } catch (error) {
    console.error('获取宠物列表失败:', error.message);
    pets.value = [];
  }
};

const handleSelectPet = (petId) => {
  currentPetId.value = petId ? petId.toString() : null;
  if (petId) {
    localStorage.setItem('currentPetId', petId.toString());
  } else {
    localStorage.removeItem('currentPetId');
  }
  // 发送事件通知其他组件当前宠物已更改
  const event = new CustomEvent('currentPetChanged', { detail: { petId: currentPetId.value } });
  window.dispatchEvent(event);
  console.log('选择了宠物:', currentPetId.value);
};

const openAddPetDialog = () => {
  newPetForm.value = { name: '', type: '', species: '', birth_date: '', gender: '', weight: null };
  showAddPetDialog.value = true;
};

const handleAddPet = async () => {
  if (newPetForm.value.name.trim() === '') {
    ElMessage.error('宠物昵称不能为空');
    return;
  }
  try {
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      ElMessage.error('请先登录');
      return;
    }
    
    // 分离体重信息
    const { weight, ...petData } = newPetForm.value;
    
    // 添加宠物
    const { data, error } = await supabase
      .from('pets')
      .insert([{ ...petData, user_id: user.id }])
      .select()
      .single();
    if (error) throw error;
    
    // 如果有体重信息，添加体重记录
    if (weight && weight > 0 && data) {
      const { error: weightError } = await supabase
        .from('weight_records')
        .insert([{
          pet_id: data.id,
          weight: weight,
          date: new Date().toISOString().split('T')[0] // 今天的日期
        }]);
      if (weightError) {
        console.error('添加体重记录失败:', weightError.message);
        // 不阻止宠物添加成功，只是警告
        ElMessage.warning('宠物添加成功，但体重记录添加失败');
      }
    }
    
    ElMessage.success('宠物添加成功！');
    showAddPetDialog.value = false;
    await fetchPets(); // 重新获取宠物列表
    if (data) {
      handleSelectPet(data.id); // 选中新添加的宠物
    }
  } catch (error) {
    console.error('添加宠物失败:', error.message);
    ElMessage.error(`添加宠物失败: ${error.message}`);
  }
};

onMounted(() => {
  fetchPets();
  // 监听其他地方可能改变宠物列表的事件，例如在宠物档案页删除宠物
  window.addEventListener('petsUpdated', fetchPets);
});

import { onBeforeUnmount } from 'vue';
onBeforeUnmount(() => {
  window.removeEventListener('petsUpdated', fetchPets);
});

</script>

<style scoped>
.sidebar-menu {
  height: 100%;
  display: flex;
  flex-direction: column;
}

.pet-switcher {
  padding: 20px;
  border-bottom: 1px solid #e6e6e6;
  text-align: center;
}

.pet-switcher h4 {
  margin-top: 0;
  margin-bottom: 10px;
}

.el-menu {
  border-right: none; /* 移除 Element Plus 菜单默认的右边框，因为侧边栏已有边框 */
  flex-grow: 1; /* 让菜单填充剩余空间 */
}

.el-menu-item {
  justify-content: flex-start;
}

.el-menu-item .el-icon {
  margin-right: 8px;
}
</style>