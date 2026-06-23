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

const petTypes = [
  { value: 'cat', label: '猫', emoji: '🐱' },
  { value: 'dog', label: '狗', emoji: '🐶' },
  { value: 'bird', label: '鸟', emoji: '🐦' },
  { value: 'fish', label: '鱼', emoji: '🐟' },
  { value: 'rabbit', label: '兔', emoji: '🐰' },
  { value: 'hamster', label: '仓鼠', emoji: '🐹' },
  { value: 'other', label: '其他', emoji: '🐾' },
]

const form = ref({
  name: '',
  type: 'cat',
  species: '',
  gender: 'unknown' as 'male' | 'female' | 'unknown',
  birth_date: '',
  notes: '',
})

const rules = {
  name: [{ required: true, message: '请输入宠物名称', trigger: 'blur' }],
  type: [{ required: true, message: '请选择宠物类型', trigger: 'change' }],
}

// 监听 visible 变化，初始化表单
watch(() => props.visible, (newVal) => {
  if (newVal) {
    if (props.mode === 'edit' && props.pet) {
      form.value = {
        name: props.pet.name,
        type: props.pet.type,
        species: props.pet.species || '',
        gender: props.pet.gender || 'unknown',
        birth_date: props.pet.birth_date || '',
        notes: props.pet.notes || '',
      }
    } else {
      form.value = {
        name: '',
        type: 'cat',
        species: '',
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

  loading.value = true
  try {
    let result: Pet | null = null
    if (props.mode === 'create') {
      result = await petStore.addPet({
        ...form.value,
        avatar_url: '',
      })
      message.success('宠物添加成功')
    } else if (props.pet) {
      result = await petStore.updatePet(props.pet.id, form.value)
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
  return petTypes.find(t => t.value === type)?.emoji || '🐾'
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
        <span class="emoji">{{ getPetEmoji(form.type) }}</span>
      </div>

      <a-form-item label="宠物名称" name="name">
        <a-input
          v-model:value="form.name"
          placeholder="请输入宠物名称"
          :maxlength="50"
          show-count
        />
      </a-form-item>

      <a-form-item label="宠物类型" name="type">
        <a-select v-model:value="form.type" placeholder="请选择宠物类型">
          <a-select-option v-for="t in petTypes" :key="t.value" :value="t.value">
            {{ t.emoji }} {{ t.label }}
          </a-select-option>
        </a-select>
      </a-form-item>

      <a-form-item label="宠物品种">
        <a-input
          v-model:value="form.species"
          placeholder="如：英短蓝猫、金毛寻回犬"
          :maxlength="50"
        />
      </a-form-item>

      <a-form-item label="性别">
        <a-radio-group v-model:value="form.gender">
          <a-radio-button value="male">公</a-radio-button>
          <a-radio-button value="female">母</a-radio-button>
          <a-radio-button value="unknown">未知</a-radio-button>
        </a-radio-group>
      </a-form-item>

      <a-form-item label="出生日期">
        <a-date-picker
          v-model:value="form.birth_date"
          placeholder="选择出生日期"
          style="width: 100%"
          format="YYYY-MM-DD"
          value-format="YYYY-MM-DD"
        />
      </a-form-item>

      <a-form-item label="备注">
        <a-textarea
          v-model:value="form.notes"
          placeholder="可以记录一些特殊信息"
          :auto-size="{ minRows: 2, maxRows: 4 }"
          :maxlength="200"
          show-count
        />
      </a-form-item>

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
