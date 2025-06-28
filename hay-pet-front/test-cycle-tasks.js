// 测试循环任务功能的脚本
// 这个脚本用于验证循环任务的核心逻辑

// 模拟数据
const mockReminders = [
  {
    id: 1,
    title: '日期模式任务',
    due_date: '2024-06-30T10:00:00.000Z',
    task_mode: 'date',
    repeat_type: 'none',
    is_completed: false
  },
  {
    id: 2,
    title: '每日循环任务',
    due_date: '2024-06-28T09:00:00.000Z',
    task_mode: 'cycle',
    repeat_type: 'daily',
    repeat_interval: 1,
    next_cycle_date: '2024-06-28T09:00:00.000Z',
    is_completed: true
  },
  {
    id: 3,
    title: '每周循环任务',
    due_date: '2024-06-24T14:00:00.000Z',
    task_mode: 'cycle',
    repeat_type: 'weekly',
    repeat_interval: 1,
    next_cycle_date: '2024-06-24T14:00:00.000Z',
    is_completed: true
  }
];

// 测试任务模式描述函数
function getTaskModeDescription(reminder) {
  if (reminder.task_mode === 'cycle') {
    if (!reminder.repeat_type || reminder.repeat_type === 'none') {
      return '循环模式';
    }
    
    const typeMap = {
      'daily': '每日循环',
      'weekly': '每周循环', 
      'monthly': '每月循环',
      'yearly': '每年循环',
      'custom': `每${reminder.repeat_interval || 1}天循环`
    };
    
    return typeMap[reminder.repeat_type] || '循环提醒';
  } else {
    return reminder.due_date ? formatDate(reminder.due_date) : '日期模式';
  }
}

// 测试循环任务重置逻辑
function calculateNextCycleDate(task) {
  const currentDate = new Date(task.next_cycle_date || task.due_date);
  
  switch (task.repeat_type) {
    case 'daily':
      currentDate.setDate(currentDate.getDate() + (task.repeat_interval || 1));
      break;
    case 'weekly':
      currentDate.setDate(currentDate.getDate() + (task.repeat_interval || 1) * 7);
      break;
    case 'monthly':
      currentDate.setMonth(currentDate.getMonth() + (task.repeat_interval || 1));
      break;
    case 'yearly':
      currentDate.setFullYear(currentDate.getFullYear() + (task.repeat_interval || 1));
      break;
    case 'custom':
      currentDate.setDate(currentDate.getDate() + (task.repeat_interval || 1));
      break;
    default:
      currentDate.setDate(currentDate.getDate() + 1);
  }
  
  return currentDate;
}

function formatDate(dateStr) {
  if (!dateStr) return '';
  const d = new Date(dateStr);
  return d.toLocaleDateString('zh-CN', {
    year: 'numeric',
    month: '2-digit',
    day: '2-digit'
  });
}

// 运行测试
console.log('=== 循环任务功能测试 ===\n');

mockReminders.forEach((reminder, index) => {
  console.log(`任务 ${index + 1}: ${reminder.title}`);
  console.log(`  模式描述: ${getTaskModeDescription(reminder)}`);
  
  if (reminder.task_mode === 'cycle' && reminder.is_completed) {
    const nextDate = calculateNextCycleDate(reminder);
    console.log(`  下次循环时间: ${nextDate.toLocaleString('zh-CN')}`);
    console.log(`  需要重置: ${new Date(reminder.next_cycle_date) <= new Date() ? '是' : '否'}`);
  }
  
  console.log('');
});

console.log('=== 测试完成 ===');
