-- 花费记录图片存储迁移脚本
-- 为expense_records表添加存储相关字段
-- 用于支持缤纷云S3存储
-- 请在Supabase SQL编辑器中执行此脚本

-- 添加存储类型字段
ALTER TABLE public.expense_records 
ADD COLUMN IF NOT EXISTS storage_type VARCHAR(20) DEFAULT 'supabase';

-- 添加S3存储路径字段（用于存储主图片S3路径）
ALTER TABLE public.expense_records 
ADD COLUMN IF NOT EXISTS s3_image_path TEXT;

-- 添加S3额外图片路径字段（JSON格式存储多个S3路径）
ALTER TABLE public.expense_records 
ADD COLUMN IF NOT EXISTS s3_additional_images TEXT;

-- 添加迁移时间字段
ALTER TABLE public.expense_records 
ADD COLUMN IF NOT EXISTS migrated_at TIMESTAMP WITH TIME ZONE;

-- 添加迁移状态字段
ALTER TABLE public.expense_records 
ADD COLUMN IF NOT EXISTS migration_status VARCHAR(20) DEFAULT 'pending';

-- 添加迁移批次字段（用于批量迁移管理）
ALTER TABLE public.expense_records 
ADD COLUMN IF NOT EXISTS migration_batch VARCHAR(50);

-- 添加索引以提高查询性能
CREATE INDEX IF NOT EXISTS idx_expense_records_storage_type 
ON public.expense_records(storage_type);

CREATE INDEX IF NOT EXISTS idx_expense_records_migration_status 
ON public.expense_records(migration_status);

CREATE INDEX IF NOT EXISTS idx_expense_records_migration_batch 
ON public.expense_records(migration_batch);

-- 添加复合索引优化迁移查询
CREATE INDEX IF NOT EXISTS idx_expense_records_migration_query 
ON public.expense_records(storage_type, migration_status, created_at);

-- 添加字段注释
COMMENT ON COLUMN public.expense_records.storage_type IS '存储类型：supabase（Supabase存储）、binfen_s3（缤纷云S3）、hybrid（混合存储）';
COMMENT ON COLUMN public.expense_records.s3_image_path IS '缤纷云S3主图片存储路径';
COMMENT ON COLUMN public.expense_records.s3_additional_images IS '缤纷云S3额外图片路径数组（JSON格式）';
COMMENT ON COLUMN public.expense_records.migrated_at IS '迁移完成时间';
COMMENT ON COLUMN public.expense_records.migration_status IS '迁移状态：pending（待迁移）、processing（迁移中）、completed（已完成）、failed（失败）、skipped（跳过）';
COMMENT ON COLUMN public.expense_records.migration_batch IS '迁移批次标识，用于批量迁移管理和回滚';

-- 创建花费记录图片迁移日志表
CREATE TABLE IF NOT EXISTS public.expense_image_migration_logs (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    expense_record_id UUID REFERENCES public.expense_records(id) ON DELETE CASCADE,
    migration_batch VARCHAR(50) NOT NULL,
    image_type VARCHAR(20) NOT NULL, -- 'main' 或 'additional'
    image_index INTEGER, -- 对于额外图片，记录索引位置
    original_url TEXT,
    original_path TEXT,
    s3_path TEXT,
    s3_url TEXT,
    file_size BIGINT,
    migration_status VARCHAR(20) NOT NULL,
    error_message TEXT,
    started_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    completed_at TIMESTAMP WITH TIME ZONE,
    retry_count INTEGER DEFAULT 0
);

-- 为迁移日志表添加索引
CREATE INDEX IF NOT EXISTS idx_expense_migration_logs_record_id 
ON public.expense_image_migration_logs(expense_record_id);

CREATE INDEX IF NOT EXISTS idx_expense_migration_logs_batch 
ON public.expense_image_migration_logs(migration_batch);

CREATE INDEX IF NOT EXISTS idx_expense_migration_logs_status 
ON public.expense_image_migration_logs(migration_status);

CREATE INDEX IF NOT EXISTS idx_expense_migration_logs_type 
ON public.expense_image_migration_logs(image_type);

-- 添加迁移日志表的字段注释
COMMENT ON TABLE public.expense_image_migration_logs IS '花费记录图片迁移日志表，记录每个图片的迁移过程和状态';
COMMENT ON COLUMN public.expense_image_migration_logs.expense_record_id IS '关联的花费记录ID';
COMMENT ON COLUMN public.expense_image_migration_logs.migration_batch IS '迁移批次标识';
COMMENT ON COLUMN public.expense_image_migration_logs.image_type IS '图片类型：main（主图片）、additional（额外图片）';
COMMENT ON COLUMN public.expense_image_migration_logs.image_index IS '额外图片的索引位置（从0开始）';
COMMENT ON COLUMN public.expense_image_migration_logs.original_url IS '原始图片URL';
COMMENT ON COLUMN public.expense_image_migration_logs.original_path IS '原始图片存储路径';
COMMENT ON COLUMN public.expense_image_migration_logs.s3_path IS '缤纷云S3存储路径';
COMMENT ON COLUMN public.expense_image_migration_logs.s3_url IS '缤纷云S3访问URL';
COMMENT ON COLUMN public.expense_image_migration_logs.file_size IS '文件大小（字节）';
COMMENT ON COLUMN public.expense_image_migration_logs.migration_status IS '迁移状态：processing（处理中）、completed（完成）、failed（失败）';
COMMENT ON COLUMN public.expense_image_migration_logs.error_message IS '错误信息（迁移失败时记录）';
COMMENT ON COLUMN public.expense_image_migration_logs.retry_count IS '重试次数';

-- 启用迁移日志表的行级安全策略
ALTER TABLE public.expense_image_migration_logs ENABLE ROW LEVEL SECURITY;

-- 创建迁移日志表的RLS策略
-- 用户只能查看自己宠物的花费记录迁移日志
DROP POLICY IF EXISTS "Users can view own expense migration logs" ON public.expense_image_migration_logs;
CREATE POLICY "Users can view own expense migration logs" ON public.expense_image_migration_logs
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM public.expense_records er
            JOIN public.pets p ON er.pet_id = p.id
            WHERE er.id = expense_image_migration_logs.expense_record_id
            AND p.user_id = auth.uid()
        )
    );

-- 用户只能为自己的宠物花费记录创建迁移日志
DROP POLICY IF EXISTS "Users can insert expense migration logs for own pets" ON public.expense_image_migration_logs;
CREATE POLICY "Users can insert expense migration logs for own pets" ON public.expense_image_migration_logs
    FOR INSERT WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.expense_records er
            JOIN public.pets p ON er.pet_id = p.id
            WHERE er.id = expense_image_migration_logs.expense_record_id
            AND p.user_id = auth.uid()
        )
    );

-- 用户只能更新自己宠物的花费记录迁移日志
DROP POLICY IF EXISTS "Users can update own expense migration logs" ON public.expense_image_migration_logs;
CREATE POLICY "Users can update own expense migration logs" ON public.expense_image_migration_logs
    FOR UPDATE USING (
        EXISTS (
            SELECT 1 FROM public.expense_records er
            JOIN public.pets p ON er.pet_id = p.id
            WHERE er.id = expense_image_migration_logs.expense_record_id
            AND p.user_id = auth.uid()
        )
    );

-- 创建迁移统计视图（可选）
CREATE OR REPLACE VIEW public.expense_migration_stats AS
SELECT 
    COUNT(*) as total_records,
    COUNT(CASE WHEN storage_type = 'binfen_s3' THEN 1 END) as migrated_records,
    COUNT(CASE WHEN migration_status = 'completed' THEN 1 END) as completed_records,
    COUNT(CASE WHEN migration_status = 'failed' THEN 1 END) as failed_records,
    COUNT(CASE WHEN migration_status = 'pending' THEN 1 END) as pending_records,
    ROUND(
        COUNT(CASE WHEN migration_status = 'completed' THEN 1 END) * 100.0 / 
        NULLIF(COUNT(*), 0), 2
    ) as completion_percentage
FROM public.expense_records
WHERE image_url IS NOT NULL OR additional_images IS NOT NULL;

-- 添加视图注释
COMMENT ON VIEW public.expense_migration_stats IS '花费记录图片迁移统计视图，提供迁移进度概览';

-- 验证脚本执行结果
DO $$
BEGIN
    -- 检查新增字段是否存在
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'expense_records' 
        AND column_name = 'storage_type'
    ) THEN
        RAISE NOTICE '✅ expense_records表字段添加成功';
    ELSE
        RAISE EXCEPTION '❌ expense_records表字段添加失败';
    END IF;
    
    -- 检查迁移日志表是否创建成功
    IF EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_name = 'expense_image_migration_logs'
    ) THEN
        RAISE NOTICE '✅ 迁移日志表创建成功';
    ELSE
        RAISE EXCEPTION '❌ 迁移日志表创建失败';
    END IF;
    
    -- 检查索引是否创建成功
    IF EXISTS (
        SELECT 1 FROM pg_indexes 
        WHERE tablename = 'expense_records' 
        AND indexname = 'idx_expense_records_storage_type'
    ) THEN
        RAISE NOTICE '✅ 索引创建成功';
    ELSE
        RAISE EXCEPTION '❌ 索引创建失败';
    END IF;
    
    RAISE NOTICE '🎉 花费记录图片存储迁移数据库结构更新完成！';
    RAISE NOTICE '📊 可以使用以下查询查看迁移统计：SELECT * FROM expense_migration_stats;';
END $$;
