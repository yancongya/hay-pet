<script setup lang="ts">
import dayjs, { type Dayjs } from 'dayjs'

interface Props {
  modelValue: string | null
  placeholder?: string
}

const props = withDefaults(defineProps<Props>(), {
  placeholder: '请选择日期',
})

const emit = defineEmits<{
  'update:modelValue': [value: string | null]
}>()

function handleChange(_date: Dayjs | null, dateString: string) {
  emit('update:modelValue', dateString || null)
}
</script>

<template>
  <a-date-picker
    :value="modelValue ? dayjs(modelValue) : null"
    :placeholder="placeholder"
    format="YYYY-MM-DD"
    value-format="YYYY-MM-DD"
    :allow-clear="true"
    class="sketch-date-picker"
    @change="handleChange"
  />
</template>
