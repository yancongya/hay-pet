<script setup lang="ts">
import { computed, onMounted, ref, watch } from 'vue'
import { usePetStore } from '@/stores/pet'
import { useI18n } from 'vue-i18n'
import { message } from 'ant-design-vue'
import type { Pet } from '@/api/pets'
import DatePickerInput from '@/components/common/DatePickerInput.vue'
import { usePetConfig } from '@/composables/usePetConfig'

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
const { t } = useI18n()
const loading = ref(false)
const formRef = ref()
const initializing = ref(false)
const {
  typeOptions,
  loadPetConfig,
  breedOptionsForType,
  colorOptionsForBreed,
} = usePetConfig()

// 是否使用自定义类型/品种/颜色
const useCustomType = ref(false)
const useCustomSpecies = ref(false)
const useCustomColor = ref(false)

const form = ref({
  name: '',
  type: 'parrot',
  customType: '',
  species: '',
  customSpecies: '',
  color: '',
  customColor: '',
  gender: 'unknown' as 'male' | 'female' | 'unknown',
  birth_date: '',
  contract_date: '',
  acquisition_price: null as number | null,
  band_number: '',
  birthplace: '',
  breeder: '',
  notes: '',
})

const rules = {
  name: [{ required: true, message: t('petEdit.placeholder.name'), trigger: 'blur' }],
}

// 当前类型的品种列表
const currentSpeciesOptions = computed(() => {
  return breedOptionsForType(form.value.type)
})

// 当前品种的颜色列表
const currentColorOptions = computed(() => {
  return colorOptionsForBreed(form.value.type, form.value.species)
})

onMounted(() => {
  loadPetConfig()
})

// 监听 visible 变化，初始化表单
watch(() => props.visible, (newVal) => {
  if (newVal) {
    initializing.value = true
    if (props.mode === 'edit' && props.pet) {
      const isPresetType = typeOptions.value.some(t => t.value === props.pet!.type)
      useCustomType.value = !isPresetType

      const speciesOptions = currentSpeciesOptions.value
      const isPresetSpecies = speciesOptions.some(s => s.value === props.pet!.species)
      useCustomSpecies.value = !isPresetSpecies

      const colorOptions = currentColorOptions.value
      const isPresetColor = colorOptions.some(c => c.value === (props.pet as any).color)
      useCustomColor.value = !isPresetColor

      form.value = {
        name: props.pet.name,
        type: isPresetType ? props.pet.type : typeOptions.value[0]?.value || 'parrot',
        customType: isPresetType ? '' : props.pet.type,
        species: isPresetSpecies ? props.pet.species || '' : '',
        customSpecies: isPresetSpecies ? '' : props.pet.species || '',
        color: isPresetColor ? (props.pet as any).color || '' : '',
        customColor: isPresetColor ? '' : (props.pet as any).color || '',
        gender: props.pet.gender || 'unknown',
        birth_date: props.pet.birth_date || '',
        contract_date: props.pet.contract_date || '',
        acquisition_price: props.pet.acquisition_price ?? null,
        band_number: (props.pet as any).band_number || '',
        birthplace: (props.pet as any).birthplace || '',
        breeder: (props.pet as any).breeder || '',
        notes: props.pet.notes || '',
      }
    } else {
      useCustomType.value = false
      useCustomSpecies.value = false
      useCustomColor.value = false
      form.value = {
        name: '',
        type: typeOptions.value[0]?.value || 'parrot',
        customType: '',
        species: '',
        customSpecies: '',
        color: '',
        customColor: '',
        gender: 'unknown',
        birth_date: '',
        contract_date: '',
  acquisition_price: null as number | null,
        band_number: '',
        birthplace: '',
        breeder: '',
        notes: '',
      }
    }
    Promise.resolve().then(() => {
      initializing.value = false
    })
  }
})

// 监听品种变化，重置颜色
watch(() => form.value.species, () => {
  form.value.color = ''
  form.value.customColor = ''
  useCustomColor.value = false
})

watch(() => form.value.type, () => {
  if (initializing.value) return
  form.value.species = ''
  form.value.customSpecies = ''
  form.value.color = ''
  form.value.customColor = ''
  useCustomSpecies.value = false
  useCustomColor.value = false
})

const title = computed(() => props.mode === 'create' ? t('petEdit.title.add') : t('petEdit.title.edit'))

async function handleSubmit() {
  try {
    await formRef.value?.validate()
  } catch {
    return
  }

  // 确定最终的 type、species、color
  const finalType = useCustomType.value ? form.value.customType : form.value.type
  const finalSpecies = useCustomSpecies.value ? form.value.customSpecies : form.value.species
  const finalColor = useCustomColor.value ? form.value.customColor : form.value.color

  if (!finalType) {
    message.error(t('petEdit.error.selectType'))
    return
  }

  loading.value = true
  try {
    const petData = {
      name: form.value.name,
      type: finalType,
      species: finalSpecies,
      color: finalColor || undefined,
      gender: form.value.gender,
      birth_date: form.value.birth_date,
      contract_date: form.value.contract_date,
      acquisition_price: form.value.acquisition_price,
      band_number: form.value.band_number,
      birthplace: form.value.birthplace,
      breeder: form.value.breeder,
      notes: form.value.notes,
    }

    let result: Pet | null = null
    if (props.mode === 'create') {
      result = await petStore.addPet(petData)
      message.success(t('petEdit.success.added'))
    } else if (props.pet) {
      result = await petStore.updatePet(props.pet.id, petData)
      message.success(t('petEdit.success.updated'))
    }
    emit('saved', result as Pet)
    handleClose()
  } catch (error: any) {
    message.error(error.message || t('common.error.operationFailed'))
  } finally {
    loading.value = false
  }
}

function handleClose() {
  emit('update:visible', false)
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
      <!-- 宠物名称 -->
      <a-form-item :label="t('petEdit.field.name')" name="name">
        <a-input
          v-model:value="form.name"
          :placeholder="t('petEdit.placeholder.name')"
          :maxlength="50"
          show-count
        />
      </a-form-item>

      <!-- 宠物类型 -->
      <a-form-item :label="t('petEdit.field.type')">
        <div class="type-input-group">
          <a-select
            v-if="!useCustomType"
            v-model:value="form.type"
            :placeholder="t('petEdit.placeholder.selectType')"
            style="flex: 1"
          >
            <a-select-option v-for="pt in typeOptions" :key="pt.value" :value="pt.value">
              {{ pt.label }}
            </a-select-option>
          </a-select>
          <a-input
            v-else
            v-model:value="form.customType"
            :placeholder="t('petEdit.placeholder.enterType')"
            style="flex: 1"
          />
          <a-button type="link" size="small" @click="useCustomType = !useCustomType">
            {{ useCustomType ? t('petEdit.action.preset') : t('petEdit.action.custom') }}
          </a-button>
        </div>
      </a-form-item>

      <!-- 宠物品种 -->
      <a-form-item :label="t('petEdit.field.species')">
        <div class="type-input-group">
          <a-select
            v-if="!useCustomSpecies && currentSpeciesOptions.length > 0"
            v-model:value="form.species"
            :placeholder="t('petEdit.placeholder.selectSpecies')"
            style="flex: 1"
            allow-clear
            show-search
            :filter-option="(input: string, option: any) => option.label.toLowerCase().includes(input.toLowerCase())"
          >
            <a-select-option v-for="s in currentSpeciesOptions" :key="s.value" :value="s.value">
              {{ s.label }}
            </a-select-option>
          </a-select>
          <a-input
            v-else
            v-model:value="form.customSpecies"
            :placeholder="t('petEdit.placeholder.enterSpecies')"
            style="flex: 1"
          />
          <a-button
            v-if="currentSpeciesOptions.length > 0"
            type="link"
            size="small"
            @click="useCustomSpecies = !useCustomSpecies"
          >
            {{ useCustomSpecies ? t('petEdit.action.preset') : t('petEdit.action.custom') }}
          </a-button>
        </div>
      </a-form-item>

      <!-- 颜色/毛色 -->
      <a-form-item v-if="currentColorOptions.length > 0 || form.color || form.customColor" :label="t('petEdit.field.color')">
        <div class="type-input-group">
          <a-select
            v-if="!useCustomColor && currentColorOptions.length > 0"
            v-model:value="form.color"
            :placeholder="t('petEdit.placeholder.selectColor')"
            style="flex: 1"
            allow-clear
            show-search
            :filter-option="(input: string, option: any) => option.label.toLowerCase().includes(input.toLowerCase())"
          >
            <a-select-option v-for="c in currentColorOptions" :key="c.value" :value="c.value">
              {{ c.label }}
            </a-select-option>
          </a-select>
          <a-input
            v-else
            v-model:value="form.customColor"
            :placeholder="t('petEdit.placeholder.enterColor')"
            style="flex: 1"
          />
          <a-button
            v-if="currentColorOptions.length > 0"
            type="link"
            size="small"
            @click="useCustomColor = !useCustomColor"
          >
            {{ useCustomColor ? t('petEdit.action.preset') : t('petEdit.action.custom') }}
          </a-button>
        </div>
      </a-form-item>

      <!-- 性别 -->
      <a-form-item :label="t('petEdit.field.gender')">
        <a-radio-group v-model:value="form.gender">
          <a-radio-button value="male">{{ t('common.gender.male') }}</a-radio-button>
          <a-radio-button value="female">{{ t('common.gender.female') }}</a-radio-button>
          <a-radio-button value="unknown">{{ t('common.gender.unknown') }}</a-radio-button>
        </a-radio-group>
      </a-form-item>

      <!-- 出生日期 -->
      <a-form-item :label="t('petEdit.field.birthDate')">
        <DatePickerInput
          v-model="form.birth_date"
          :placeholder="t('petEdit.placeholder.selectBirthDate')"
        />
      </a-form-item>

      <!-- 开始饲养日期 -->
      <a-form-item :label="t('petEdit.field.acquisitionPrice')">
        <a-input-number v-model:value="form.acquisition_price" :min="0" :max="999999999" :precision="2" style="width: 100%" />
      </a-form-item>
      <a-form-item :label="t('petEdit.field.contractDate')">
        <DatePickerInput
          v-model="form.contract_date"
          :placeholder="t('petEdit.placeholder.selectContractDate')"
        />
      </a-form-item>

      <!-- 脚环号 -->
      <a-form-item :label="t('petEdit.field.bandNumber')">
        <a-input
          v-model:value="form.band_number"
          :placeholder="t('petEdit.placeholder.bandNumber')"
          :maxlength="50"
        />
      </a-form-item>

      <!-- 出生地 -->
      <a-form-item :label="t('petEdit.field.birthplace')">
        <a-input
          v-model:value="form.birthplace"
          :placeholder="t('petEdit.placeholder.birthplace')"
          :maxlength="100"
        />
      </a-form-item>

      <!-- 繁殖者 -->
      <a-form-item :label="t('petEdit.field.breeder')">
        <a-input
          v-model:value="form.breeder"
          :placeholder="t('petEdit.placeholder.breeder')"
          :maxlength="100"
        />
      </a-form-item>

      <!-- 备注 -->
      <a-form-item :label="t('petEdit.field.notes')">
        <a-textarea
          v-model:value="form.notes"
          :placeholder="t('petEdit.placeholder.notes')"
          :auto-size="{ minRows: 2, maxRows: 4 }"
          :maxlength="200"
          show-count
        />
      </a-form-item>

      <!-- 操作按钮 -->
      <a-form-item class="form-actions">
        <a-button @click="handleClose" style="margin-right: 8px">{{ t('common.action.cancel') }}</a-button>
        <a-button type="primary" html-type="submit" :loading="loading">
          {{ mode === 'create' ? t('common.action.add') : t('common.action.save') }}
        </a-button>
      </a-form-item>
    </a-form>
  </a-modal>
</template>

<style scoped>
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
