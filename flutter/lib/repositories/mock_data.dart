import '../models/event_record.dart';
import '../models/expense_record.dart';
import '../models/pet.dart';
import '../models/weight_record.dart';

/// Demo samples are assigned only to the two initial example pets.
const demoSamplePetIds = {'pet-mango', 'pet-luna'};

List<Pet> mockPets() {
  return [
    Pet(
      id: 'pet-mango',
      name: '小绿',
      type: 'parrot',
      species: 'budgerigar',
      color: 'green',
      gender: 'male',
      birthDate: '2024-04-12',
      contractDate: '2024-07-01',
      bandNumber: 'HP-2024-001',
      birthplace: '北京',
      breeder: '晨光鸟舍',
      avatarUrl: '/defaults/bird-avatar-green.svg',
      notes: '活泼好动，喜欢互动',
      createdAt: DateTime.parse('2026-01-01T08:00:00Z'),
      updatedAt: DateTime.parse('2026-06-01T08:00:00Z'),
    ),
    Pet(
      id: 'pet-luna',
      name: '露娜',
      type: 'cat',
      species: 'british_shorthair',
      color: 'blue',
      gender: 'female',
      birthDate: '2023-10-03',
      contractDate: '2024-01-20',
      bandNumber: 'HP-2024-002',
      birthplace: '上海',
      breeder: '蓝星宠舍',
      avatarUrl: '/defaults/cat-avatar.jpg',
      notes: '胆子小，熟悉环境后很亲人',
      createdAt: DateTime.parse('2026-01-02T08:00:00Z'),
      updatedAt: DateTime.parse('2026-06-02T08:00:00Z'),
    ),
  ];
}

List<WeightRecord> mockWeightRecords(String petId) {
  final now = DateTime.now();
  return [
    WeightRecord(
      id: '$petId-weight-1',
      petId: petId,
      weight: 43,
      unit: 'g',
      date: '2026-07-02',
      notes: '早晨体重，状态稳定',
      createdAt: now,
      updatedAt: now,
    ),
    WeightRecord(
      id: '$petId-weight-2',
      petId: petId,
      weight: 42,
      unit: 'g',
      date: '2026-06-24',
      notes: '换粮后第二次称重',
      createdAt: now,
      updatedAt: now,
    ),
    WeightRecord(
      id: '$petId-weight-3',
      petId: petId,
      weight: 41.2,
      unit: 'g',
      date: '2026-06-12',
      notes: '午后轻称',
      createdAt: now,
      updatedAt: now,
    ),
    WeightRecord(
      id: '$petId-weight-4',
      petId: petId,
      weight: 40.8,
      unit: 'g',
      date: '2026-05-28',
      notes: '五月底体重回落',
      createdAt: now,
      updatedAt: now,
    ),
    WeightRecord(
      id: '$petId-weight-5',
      petId: petId,
      weight: 39.9,
      unit: 'g',
      date: '2026-05-10',
      notes: '五月初基线记录',
      createdAt: now,
      updatedAt: now,
    ),
  ];
}

List<ExpenseRecord> mockExpenseRecords(String petId) {
  final now = DateTime.now();
  final items = <({double amount, String category, String date, String notes})>[
    (amount: 98, category: 'food', date: '2026-07-01', notes: '补充当月主粮'),
    (amount: 58, category: 'food', date: '2026-07-04', notes: '小米穗和混合谷物'),
    (amount: 42, category: 'supplies', date: '2026-07-06', notes: '站杆和磨爪配件'),
    (amount: 36, category: 'toys', date: '2026-07-08', notes: '铃铛玩具'),
    (amount: 128, category: 'medical', date: '2026-07-12', notes: '复查和营养建议'),
    (amount: 24, category: 'grooming', date: '2026-07-18', notes: '护理湿巾'),
    (amount: 16, category: 'other', date: '2026-07-21', notes: '外出便携小袋'),
    (amount: 36, category: 'supplies', date: '2026-06-26', notes: '新玩具球'),
    (amount: 120, category: 'medical', date: '2026-06-15', notes: '常规体检'),
    (amount: 72, category: 'food', date: '2026-06-08', notes: '鸟粮补充'),
    (amount: 45, category: 'toys', date: '2026-06-03', notes: '攀爬绳和吊环'),
    (amount: 24, category: 'supplies', date: '2026-05-28', notes: '垫材补充'),
    (amount: 56, category: 'food', date: '2026-05-10', notes: '五月份饲料补购'),
    (amount: 86, category: 'medical', date: '2026-04-18', notes: '驱虫药和基础检查'),
    (amount: 32, category: 'grooming', date: '2026-03-22', notes: '羽毛护理用品'),
  ];
  return [
    for (var i = 0; i < items.length; i++)
      ExpenseRecord(
        id: '$petId-expense-${i + 1}',
        petId: petId,
        amount: items[i].amount,
        category: items[i].category,
        date: items[i].date,
        notes: items[i].notes,
        createdAt: now,
        updatedAt: now,
      ),
  ];
}

List<EventRecord> mockEventRecords(String petId) {
  final now = DateTime.now();
  final events = <EventRecord>[
    for (final item
        in <({String type, String title, String date, String notes})>[
      (type: 'vaccination', title: '年度疫苗', date: '2026-06-28', notes: '状态正常'),
      (
        type: 'checkup',
        title: '月度体检',
        date: '2026-07-03',
        notes: '体重稳定，羽毛状态良好'
      ),
      (type: 'deworming', title: '体外驱虫', date: '2026-07-05', notes: '完成滴剂护理'),
      (type: 'other', title: '洗澡', date: '2026-07-07', notes: '晒太阳后主动洗澡'),
      (type: 'other', title: '换笼垫', date: '2026-07-11', notes: '清洁鸟舍和托盘'),
      (type: 'checkup', title: '复查观察', date: '2026-07-12', notes: '医生建议继续观察饮食'),
      (type: 'illness', title: '轻微打喷嚏', date: '2026-07-15', notes: '室温变化后恢复正常'),
      (type: 'other', title: '训练上手', date: '2026-07-18', notes: '可以停留 20 秒'),
      (type: 'surgery', title: '剪羽护理', date: '2026-07-21', notes: '仅修剪不影响飞行平衡'),
      (type: 'checkup', title: '常规体检', date: '2026-06-15', notes: '注意体重变化'),
      (type: 'other', title: '洗澡', date: '2026-06-11', notes: '精神很好'),
      (type: 'deworming', title: '驱虫复核', date: '2026-05-23', notes: '无异常'),
      (type: 'other', title: '换新玩具', date: '2026-05-16', notes: '很快开始互动'),
    ].indexed)
      EventRecord(
        id: '$petId-event-${item.$1 + 1}',
        petId: petId,
        recordType: item.$2.type,
        description: item.$2.title,
        date: item.$2.date,
        notes: item.$2.notes,
        createdAt: now,
        updatedAt: now,
      ),
    EventRecord(
      id: '$petId-checkin-1',
      petId: petId,
      recordType: 'checkin',
      description: '早晨打卡',
      date: '2026-06-30',
      notes: '精神很好',
      eventCategory: 'checkin_record',
      parentTaskId: '$petId-task-1',
      checkinDate: '2026-06-30',
      createdAt: now,
      updatedAt: now,
    ),
    EventRecord(
      id: '$petId-checkin-2',
      petId: petId,
      recordType: 'checkin',
      description: '早晨打卡',
      date: '2026-07-01',
      notes: '主动进食',
      eventCategory: 'checkin_record',
      parentTaskId: '$petId-task-1',
      checkinDate: '2026-07-01',
      createdAt: now,
      updatedAt: now,
    ),
    EventRecord(
      id: '$petId-checkin-3',
      petId: petId,
      recordType: 'checkin',
      description: '早晨打卡',
      date: '2026-07-02',
      notes: '活跃度高',
      eventCategory: 'checkin_record',
      parentTaskId: '$petId-task-1',
      checkinDate: '2026-07-02',
      createdAt: now,
      updatedAt: now,
    ),
    EventRecord(
      id: '$petId-system-1',
      petId: petId,
      recordType: 'system',
      description: '同步完成',
      date: '2026-06-29',
      notes: '本地数据已同步到服务端',
      eventCategory: 'system',
      createdAt: now,
      updatedAt: now,
    ),
    EventRecord(
      id: '$petId-system-2',
      petId: petId,
      recordType: 'system',
      description: '自动备份',
      date: '2026-05-27',
      notes: '备份任务执行成功',
      eventCategory: 'system',
      createdAt: now,
      updatedAt: now,
    ),
    EventRecord(
      id: '$petId-task-1',
      petId: petId,
      recordType: 'checkin',
      description: '晨间打卡',
      date: '2026-06-30',
      eventCategory: 'checkin_task',
      recurrenceType: 'daily',
      recurrenceInterval: 1,
      nextDueDate: '2026-07-01',
      totalCheckins: 18,
      missedCount: 2,
      streak: 6,
      createdAt: now,
      updatedAt: now,
    ),
    EventRecord(
      id: '$petId-task-2',
      petId: petId,
      recordType: 'checkup',
      description: '月度体检提醒',
      date: '2026-05-01',
      eventCategory: 'checkin_task',
      recurrenceType: 'monthly',
      recurrenceInterval: 1,
      nextDueDate: '2026-07-01',
      totalCheckins: 4,
      missedCount: 1,
      streak: 2,
      createdAt: now,
      updatedAt: now,
    ),
    EventRecord(
      id: '$petId-log-1',
      petId: petId,
      recordType: 'system',
      description: '数据导入',
      date: '2026-05-12',
      notes: '已从演示模式导入 5 条记录',
      eventCategory: 'system',
      createdAt: now,
      updatedAt: now,
    ),
  ];
  return events;
}
