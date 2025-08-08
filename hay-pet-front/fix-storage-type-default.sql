-- 修复photos表storage_type字段默认值
-- 在Supabase SQL编辑器中执行此脚本

-- 1. 移除storage_type字段的默认值约束
ALTER TABLE public.photos ALTER COLUMN storage_type DROP DEFAULT;

-- 2. 或者将默认值改为binfen（如果你希望新记录默认使用缤纷云）
-- ALTER TABLE public.photos ALTER COLUMN storage_type SET DEFAULT 'binfen';

-- 3. 验证修改结果
SELECT column_name, column_default, is_nullable, data_type 
FROM information_schema.columns 
WHERE table_name = 'photos' AND column_name = 'storage_type';

-- 4. 显示当前photos表中storage_type的分布情况
SELECT storage_type, COUNT(*) as count
FROM public.photos 
GROUP BY storage_type
ORDER BY count DESC;

RAISE NOTICE '已移除storage_type字段的默认值约束，现在应该使用代码中明确指定的值';