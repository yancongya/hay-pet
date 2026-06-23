-- 为宠物表添加饲养开始日期字段的迁移脚本
-- 执行日期: 2024-06-27
-- 目的: 添加contract_date字段用于记录开始饲养宠物的日期

-- 添加饲养开始日期字段
ALTER TABLE public.pets 
ADD COLUMN IF NOT EXISTS contract_date DATE;

-- 添加注释
COMMENT ON COLUMN public.pets.contract_date IS '开始饲养日期，记录何时开始照顾这只宠物';

-- 为现有记录设置默认值（使用created_at的日期部分）
UPDATE public.pets 
SET contract_date = created_at::DATE 
WHERE contract_date IS NULL;

-- 添加索引以提高查询性能
CREATE INDEX IF NOT EXISTS idx_pets_contract_date ON public.pets(contract_date);

-- 验证迁移结果
SELECT column_name, data_type, is_nullable 
FROM information_schema.columns 
WHERE table_name = 'pets' AND column_name = 'contract_date';

-- 显示更新后的pets表结构
SELECT id, name, type, species, birth_date, contract_date, gender, created_at 
FROM public.pets 
LIMIT 5;

-- 完成提示
-- 执行完成后，pets表将包含以下新字段：
-- - contract_date: DATE - 开始饲养宠物的日期
-- 
-- 索引说明：
-- - idx_pets_contract_date: 优化按饲养开始日期查询的性能
