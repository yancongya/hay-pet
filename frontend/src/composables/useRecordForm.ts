import { ref } from 'vue'

type RecordType = 'weight' | 'expense' | 'event'

const isOpen = ref(false)
const defaultType = ref<RecordType>('weight')
const editRecord = ref<any>(null)
const editType = ref<RecordType>('weight')

export function useRecordForm() {
  function openForm(type: RecordType = 'weight') {
    editRecord.value = null
    editType.value = type
    defaultType.value = type
    isOpen.value = true
  }

  function openEdit(record: any, type: RecordType) {
    editRecord.value = record
    editType.value = type
    isOpen.value = true
  }

  function closeForm() {
    isOpen.value = false
    editRecord.value = null
  }

  return {
    isOpen,
    defaultType,
    editRecord,
    editType,
    openForm,
    openEdit,
    closeForm,
  }
}
