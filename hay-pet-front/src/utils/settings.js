// 设置管理工具
import { ref, reactive } from 'vue';

// 默认设置
const defaultSettings = {
  theme: 'light',
  notificationsEnabled: true,
  weightUnit: 'kg', // 默认使用千克
  dateFormat: 'YYYY-MM-DD', // 默认日期格式
};

// 全局设置状态
export const globalSettings = reactive({ ...defaultSettings });

// Supabase 实例（延迟导入避免循环依赖）
let supabaseInstance = null;
const getSupabase = async () => {
  if (!supabaseInstance) {
    try {
      // 延迟导入 supabase
      const module = await import('./supabase.js');
      supabaseInstance = module.supabase;
    } catch (error) {
      console.error('导入 Supabase 失败:', error);
      return null;
    }
  }
  return supabaseInstance;
};

// 体重单位转换函数
export const convertWeight = (weight, fromUnit, toUnit) => {
  if (fromUnit === toUnit) return weight;
  if (!weight || isNaN(weight)) return weight;
  
  // 先转换为克作为基准单位
  let weightInGrams;
  switch (fromUnit) {
    case 'kg':
      weightInGrams = weight * 1000;
      break;
    case 'lb':
      weightInGrams = weight * 453.592;
      break;
    case 'g':
    default:
      weightInGrams = weight;
      break;
  }
  
  // 从克转换为目标单位
  switch (toUnit) {
    case 'kg':
      return parseFloat((weightInGrams / 1000).toFixed(2));
    case 'lb':
      return parseFloat((weightInGrams / 453.592).toFixed(2));
    case 'g':
    default:
      return Math.round(weightInGrams);
  }
};

// 格式化体重显示
export const formatWeight = (weight, unit = null) => {
  const targetUnit = unit || globalSettings.weightUnit;
  if (!weight || isNaN(weight)) return `0 ${targetUnit}`;
  
  // 数据库存储的体重单位是克，需要从克转换为目标单位
  const formattedWeight = convertWeight(weight, 'g', targetUnit);
  return `${formattedWeight} ${targetUnit}`;
};

// 获取体重单位标签
export const getWeightUnitLabel = (unit = null) => {
  const targetUnit = unit || globalSettings.weightUnit;
  switch (targetUnit) {
    case 'kg':
      return '千克';
    case 'g':
      return '克';
    case 'lb':
      return '磅';
    default:
      return '千克';
  }
};

// 保存设置到本地存储和数据库
export const saveSettings = async () => {
  try {
    // 保存到本地存储
    localStorage.setItem('hay-pet-settings', JSON.stringify(globalSettings));

    // 保存到数据库
    await saveSettingsToDatabase();

    return true;
  } catch (error) {
    console.error('保存设置失败:', error);
    return false;
  }
};

// 保存设置到数据库
export const saveSettingsToDatabase = async () => {
  try {
    const supabase = await getSupabase();
    if (!supabase) {
      console.warn('Supabase 未初始化，跳过数据库保存');
      return;
    }

    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      console.warn('用户未登录，跳过数据库保存');
      return;
    }



    const { error } = await supabase
      .from('user_configs')
      .upsert({
        user_id: user.id,
        config_type: 'general',
        config_data: globalSettings,
        updated_at: new Date().toISOString()
      }, {
        onConflict: 'user_id,config_type',
        ignoreDuplicates: false
      });

    if (error) {
      console.error('保存设置到数据库失败:', error);
      throw error;
    }


  } catch (error) {
    console.error('保存设置到数据库失败:', error);
    // 不重新抛出错误，避免影响用户体验
  }
};

// 从数据库加载设置
export const loadSettingsFromDatabase = async () => {
  try {
    const supabase = await getSupabase();
    if (!supabase) {
      console.warn('Supabase 未初始化，跳过数据库加载');
      return null;
    }

    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      console.warn('用户未登录，跳过数据库加载');
      return null;
    }



    const { data, error } = await supabase
      .from('user_configs')
      .select('config_data')
      .eq('user_id', user.id)
      .eq('config_type', 'general')
      .maybeSingle();

    if (error) {
      console.error('查询用户设置时出错:', error);
      return null;
    }

    if (!data) {
      return null;
    }
    return data.config_data;
  } catch (error) {
    console.error('从数据库加载设置失败:', error);
    return null;
  }
};

// 从本地存储和数据库加载设置
export const loadSettings = async () => {
  try {
    // 先尝试从数据库加载
    const dbSettings = await loadSettingsFromDatabase();
    if (dbSettings) {
      Object.assign(globalSettings, { ...defaultSettings, ...dbSettings });
      // 同步到本地存储
      localStorage.setItem('hay-pet-settings', JSON.stringify(globalSettings));
      return true;
    }

    // 如果数据库没有，从本地存储加载
    const savedSettings = localStorage.getItem('hay-pet-settings');
    if (savedSettings) {
      const parsed = JSON.parse(savedSettings);
      Object.assign(globalSettings, { ...defaultSettings, ...parsed });

      // 如果用户已登录，将本地设置同步到数据库
      const supabase = await getSupabase();
      if (supabase) {
        const { data: { user } } = await supabase.auth.getUser();
        if (user) {
          await saveSettingsToDatabase();
        }
      }
    }

    return true;
  } catch (error) {
    console.error('加载设置失败:', error);
    return false;
  }
};

// 重置设置为默认值
export const resetSettings = async () => {
  Object.assign(globalSettings, defaultSettings);
  await saveSettings();
};

// 更新单个设置项
export const updateSetting = async (key, value) => {
  if (key in globalSettings) {
    globalSettings[key] = value;
    await saveSettings();
    return true;
  }
  return false;
};

// 初始化设置（应用启动时调用）
export const initSettings = async () => {
  await loadSettings();
};