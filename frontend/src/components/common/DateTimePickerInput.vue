<script setup lang="ts">
import dayjs, { type Dayjs } from 'dayjs'

interface Props {
  modelValue: string | null
  placeholder?: string
}

const props = withDefaults(defineProps<Props>(), {
  placeholder: '请选择日期时间',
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
    show-time
    :value="modelValue ? dayjs(modelValue) : null"
    :placeholder="placeholder"
    format="YYYY-MM-DD HH:mm"
    value-format="YYYY-MM-DDTHH:mm"
    :allow-clear="true"
    class="sketch-date-picker"
    @change="handleChange"
  />
</template>
