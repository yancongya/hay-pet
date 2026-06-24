import { ref, computed, onMounted, onUnmounted } from 'vue'

interface UseInfiniteScrollOptions {
  /** 每页大小 */
  pageSize?: number
  /** 根边距（像素），提前触发加载 */
  rootMargin?: string
}

/**
 * 无限滚动 Composable
 * 
 * 使用 IntersectionObserver 监测底部 sentinel 元素，
 * 当进入视口时触发加载更多。
 */
export function useInfiniteScroll<T>(
  items: () => T[],
  options: UseInfiniteScrollOptions = {}
) {
  const { pageSize = 20, rootMargin = '100px' } = options

  const currentPage = ref(1)
  const loading = ref(false)
  const sentinelRef = ref<HTMLDivElement | null>(null)
  let observer: IntersectionObserver | null = null

  // 计算当前显示的项目
  const displayedItems = computed(() => {
    const allItems = items()
    const end = currentPage.value * pageSize
    return allItems.slice(0, end)
  })

  // 是否还有更多数据
  const hasMore = computed(() => {
    const allItems = items()
    return displayedItems.value.length < allItems.length
  })

  // 加载更多
  function loadMore() {
    if (loading.value || !hasMore.value) return
    loading.value = true
    // 模拟异步加载（实际项目中可能是 API 调用）
    setTimeout(() => {
      currentPage.value++
      loading.value = false
    }, 100)
  }

  // 重置
  function reset() {
    currentPage.value = 1
    loading.value = false
  }

  // 设置 IntersectionObserver
  onMounted(() => {
    if (!sentinelRef.value) return

    observer = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (entry.isIntersecting) {
            loadMore()
          }
        }
      },
      { rootMargin }
    )

    observer.observe(sentinelRef.value)
  })

  // 清理
  onUnmounted(() => {
    if (observer) {
      observer.disconnect()
      observer = null
    }
  })

  return {
    displayedItems,
    hasMore,
    loading,
    sentinelRef,
    loadMore,
    reset,
    currentPage,
  }
}
