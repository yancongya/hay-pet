-- 为ai_analysis_reports表添加migrated_at列的迁移脚本
-- 执行日期: 2024年

-- 添加migrated_at列到ai_analysis_reports表
ALTER TABLE public.ai_analysis_reports 
ADD COLUMN IF NOT EXISTS migrated_at TIMESTAMP WITH TIME ZONE;

-- 添加storage_type列（如果不存在）
ALTER TABLE public.ai_analysis_reports 
ADD COLUMN IF NOT EXISTS storage_type VARCHAR(50) DEFAULT 'supabase';

-- 添加storage_path列（如果不存在）
ALTER TABLE public.ai_analysis_reports 
ADD COLUMN IF NOT EXISTS storage_path TEXT;

-- 添加migration_status列（如果不存在）
ALTER TABLE public.ai_analysis_reports 
ADD COLUMN IF NOT EXISTS migration_status VARCHAR(20) DEFAULT 'pending';

-- 添加migration_error列（如果不存在）
ALTER TABLE public.ai_analysis_reports 
ADD COLUMN IF NOT EXISTS migration_error TEXT;

-- 添加列注释
COMMENT ON COLUMN public.ai_analysis_reports.migrated_at IS '迁移完成时间';
COMMENT ON COLUMN public.ai_analysis_reports.storage_type IS '存储类型: supabase, binfen';
COMMENT ON COLUMN public.ai_analysis_reports.storage_path IS '存储路径';
COMMENT ON COLUMN public.ai_analysis_reports.migration_status IS '迁移状态: pending, in_progress, completed, failed';
COMMENT ON COLUMN public.ai_analysis_reports.migration_error IS '迁移错误信息';

-- 验证表结构
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'ai_analysis_reports' 
AND table_schema = 'public'
ORDER BY ordinal_position;