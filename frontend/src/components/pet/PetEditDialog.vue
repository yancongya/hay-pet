<script setup lang="ts">
import { ref, watch, computed } from 'vue'
import { usePetStore } from '@/stores/pet'
import { message } from 'ant-design-vue'
import type { Pet } from '@/api/pets'

interface Props {
  visible: boolean
  pet?: Pet | null
  mode: 'create' | 'edit'
}

const props = withDefaults(defineProps<Props>(), {
  pet: null,
  mode: 'create',
})

const emit = defineEmits<{
  'update:visible': [value: boolean]
  'saved': [pet: Pet]
}>()

const petStore = usePetStore()
const loading = ref(false)
const formRef = ref()

// 预设宠物类型
const presetTypes = [
  { value: 'cat', label: '猫', emoji: '🐱' },
  { value: 'dog', label: '狗', emoji: '🐶' },
  { value: 'bird', label: '鸟', emoji: '🐦' },
  { value: 'fish', label: '鱼', emoji: '🐟' },
  { value: 'rabbit', label: '兔', emoji: '🐰' },
  { value: 'hamster', label: '仓鼠', emoji: '🐹' },
  { value: 'other', label: '其他', emoji: '🐾' },
]

// 预设品种（按类型分组）
const presetSpecies: Record<string, string[]> = {
  cat: ['英国短毛猫', '美国短毛猫', '布偶猫', '暹罗猫', '波斯猫', '缅因猫', '苏格兰折耳猫', '中华田园猫'],
  dog: ['金毛寻回犬', '拉布拉多', '德国牧羊犬', '法国斗牛犬', '柯基', '哈士奇', '泰迪', '中华田园犬'],
  bird: ['鹦鹉', '金丝雀', '鸽子', '文鸟', '画眉'],
  fish: ['金鱼', '锦鲤', '热带鱼', '斗鱼', '龙鱼'],
  rabbit: ['荷兰垂耳兔', '荷兰侏儒兔', '安哥拉兔', '狮子兔'],
  hamster: ['仓鼠', '金丝熊', '通心粉鼠'],
  other: ['乌龟', '蛇', '蜥蜴', '刺猬', '龙猫'],
}

// 是否使用自定义类型
const useCustomType = ref(false)
const useCustomSpecies = ref(false)

const form = ref({
  name: '',
  type: 'cat',
  customType: '',
  species: '',
  customSpecies: '',
  gender: 'unknown' as 'male' | 'female' | 'unknown',
  birth_date: '',
  notes: '',
})

const rules = {
  name: [{ required: true, message: '请输入宠物名称', trigger: 'blur' }],
}

// 当前类型的品种列表
const currentSpeciesOptions = computed(() => {
  return presetSpecies[form.value.type] || []
})

// 当前显示的类型
const displayType = computed(() => {
  if (useCustomType.value) return form.value.customType
  return presetTypes.find(t => t.value === form.value.type)?.label || '其他'
})

// 当前显示的品种
const displaySpecies = computed(() => {
  if (useCustomSpecies.value) return form.value.customSpecies
  return form.value.species
})

// 监听 visible 变化，初始化表单
watch(() => props.visible, (newVal) => {
  if (newVal) {
    if (props.mode === 'edit' && props.pet) {
      const isPresetType = presetTypes.some(t => t.value === props.pet!.type)
      useCustomType.value = !isPresetType
      useCustomSpecies.value = !presetSpecies[props.pet!.type]?.includes(props.pet!.species || '')

      form.value = {
        name: props.pet.name,
        type: isPresetType ? props.pet.type : 'other',
        customType: isPresetType ? '' : props.pet.type,
        species: presetSpecies[props.pet!.type]?.includes(props.pet!.species || '') ? props.pet!.species || '' : '',
        customSpecies: presetSpecies[props.pet!.type]?.includes(props.pet!.species || '') ? '' : props.pet!.species || '',
        gender: props.pet.gender || 'unknown',
        birth_date: props.pet.birth_date || '',
        notes: props.pet.notes || '',
      }
    } else {
      useCustomType.value = false
      useCustomSpecies.value = false
      form.value = {
        name: '',
        type: 'cat',
        customType: '',
        species: '',
        customSpecies: '',
        gender: 'unknown',
        birth_date: '',
        notes: '',
      }
    }
  }
})

const title = computed(() => props.mode === 'create' ? '添加宠物' : '编辑宠物')

async function handleSubmit() {
  try {
    await formRef.value?.validate()
  } catch {
    return
  }

  // 确定最终的 type 和 species
  const finalType = useCustomType.value ? form.value.customType : form.value.type
  const finalSpecies = useCustomSpecies.value ? form.value.customSpecies : form.value.species

  if (!finalType) {
    message.error('请选择或输入宠物类型')
    return
  }

  loading.value = true
  try {
    const petData = {
      name: form.value.name,
      type: finalType,
      species: finalSpecies,
      gender: form.value.gender,
      birth_date: form.value.birth_date,
      notes: form.value.notes,
      avatar_url: '',
    }

    let result: Pet | null = null
    if (props.mode === 'create') {
      result = await petStore.addPet(petData)
      message.success('宠物添加成功')
    } else if (props.pet) {
      result = await petStore.updatePet(props.pet.id, petData)
      message.success('宠物信息已更新')
    }
    emit('saved', result as Pet)
    handleClose()
  } catch (error: any) {
    message.error(error.message || '操作失败')
  } finally {
    loading.value = false
  }
}

function handleClose() {
  emit('update:visible', false)
}

function getPetEmoji(type: string) {
  return presetTypes.find(t => t.value === type)?.emoji || '🐾'
}
</script>

<template>
  <a-modal
    :open="visible"
    :title="title"
    @cancel="handleClose"
    :footer="null"
    width="500px"
  >
    <a-form
      ref="formRef"
      :model="form"
      :rules="rules"
      layout="vertical"
      @finish="handleSubmit"
    >
      <!-- 头像预览 -->
      <div class="avatar-preview">
        <span class="emoji">{{ useCustomType ? '🐾' : getPetEmoji(form.type) }}</span>
      </div>

      <!-- 宠物名称 -->
      <a-form-item label="宠物名称" name="name">
        <a-input
          v-model:value="form.name"
          placeholder="请输入宠物名称"
          :maxlength="50"
          show-count
        />
      </a-form-item>

      <!-- 宠物类型 -->
      <a-form-item label="宠物类型">
        <div class="type-input-group">
          <a-select
            v-if="!useCustomType"
            v-model:value="form.type"
            placeholder="请选择宠物类型"
            style="flex: 1"
          >
            <a-select-option v-for="t in presetTypes" :key="t.value" :value="t.value">
              {{ t.emoji }} {{ t.label }}
            </a-select-option>
          </a-select>
          <a-input
            v-else
            v-model:value="form.customType"
            placeholder="请输入宠物类型"
            style="flex: 1"
          />
          <a-button type="link" size="small" @click="useCustomType = !useCustomType">
            {{ useCustomType ? '选择预设' : '自定义' }}
          </a-button>
        </div>
      </a-form-item>

      <!-- 宠物品种 -->
      <a-form-item label="宠物品种">
        <div class="type-input-group">
          <a-select
            v-if="!useCustomSpecies && currentSpeciesOptions.length > 0"
            v-model:value="form.species"
            placeholder="请选择品种"
            style="flex: 1"
            allow-clear
          >
            <a-select-option v-for="s in currentSpeciesOptions" :key="s" :value="s">
              {{ s }}
            </a-select-option>
          </a-select>
          <a-input
            v-else
            v-model:value="form.customSpecies"
            placeholder="请输入品种，如：英短蓝猫"
            style="flex: 1"
          />
          <a-button
            v-if="currentSpeciesOptions.length > 0"
            type="link"
            size="small"
            @click="useCustomSpecies = !useCustomSpecies"
          >
            {{ useCustomSpecies ? '选择预设' : '自定义' }}
          </a-button>
        </div>
      </a-form-item>

      <!-- 性别 -->
      <a-form-item label="性别">
        <a-radio-group v-model:value="form.gender">
          <a-radio-button value="male">公</a-radio-button>
          <a-radio-button value="female">母</a-radio-button>
          <a-radio-button value="unknown">未知</a-radio-button>
        </a-radio-group>
      </a-form-item>

      <!-- 出生日期 -->
      <a-form-item label="出生日期">
        <a-date-picker
          v-model:value="form.birth_date"
          placeholder="选择出生日期"
          style="width: 100%"
          format="YYYY-MM-DD"
          value-format="YYYY-MM-DD"
        />
      </a-form-item>

      <!-- 备注 -->
      <a-form-item label="备注">
        <a-textarea
          v-model:value="form.notes"
          placeholder="可以记录一些特殊信息"
          :auto-size="{ minRows: 2, maxRows: 4 }"
          :maxlength="200"
          show-count
        />
      </a-form-item>

      <!-- 操作按钮 -->
      <a-form-item class="form-actions">
        <a-button @click="handleClose" style="margin-right: 8px">取消</a-button>
        <a-button type="primary" html-type="submit" :loading="loading">
          {{ mode === 'create' ? '添加' : '保存' }}
        </a-button>
      </a-form-item>
    </a-form>
  </a-modal>
</template>

<style scoped>
.avatar-preview {
  display: flex;
  justify-content: center;
  margin-bottom: var(--space-lg);
}

.avatar-preview .emoji {
  font-size: 64px;
  width: 100px;
  height: 100px;
  display: flex;
  align-items: center;
  justify-content: center;
  background: var(--color-primary-bg);
  border-radius: var(--radius-full);
}

.type-input-group {
  display: flex;
  gap: var(--space-sm);
  align-items: center;
}

.form-actions {
  display: flex;
  justify-content: flex-end;
  margin-bottom: 0;
}

:deep(.ant-form-item-label > label) {
  color: var(--color-text);
  font-weight: 500;
}
</style>
