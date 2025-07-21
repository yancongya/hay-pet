-- 存储迁移数据库脚本
-- 为支持多种存储策略扩展photos表结构
-- 请在Supabase SQL编辑器中执行此脚本

-- 1. 添加存储类型字段
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS storage_type VARCHAR(20) DEFAULT 'supabase';

-- 2. 添加原始URL字段（用于迁移期间的URL映射）
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS original_url TEXT;

-- 3. 添加迁移状态字段
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS migration_status VARCHAR(20) DEFAULT 'pending';

-- 4. 添加迁移时间字段
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS migrated_at TIMESTAMPTZ;

-- 5. 添加文件ID字段（用于存储云盘文件ID）
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS file_id VARCHAR(255);

-- 6. 添加索引优化查询性能
CREATE INDEX IF NOT EXISTS idx_photos_storage_type ON public.photos(storage_type);
CREATE INDEX IF NOT EXISTS idx_photos_migration_status ON public.photos(migration_status);
CREATE INDEX IF NOT EXISTS idx_photos_pet_storage ON public.photos(pet_id, storage_type);
CREATE INDEX IF NOT EXISTS idx_photos_file_id ON public.photos(file_id) WHERE file_id IS NOT NULL;

-- 7. 更新现有记录的存储类型为supabase
UPDATE public.photos 
SET storage_type = 'supabase', migration_status = 'completed'
WHERE storage_type IS NULL OR storage_type = '';

-- 8. 添加字段注释
COMMENT ON COLUMN public.photos.storage_type IS '存储类型: supabase, 123pan';
COMMENT ON COLUMN public.photos.original_url IS '原始URL，用于迁移期间的URL映射';
COMMENT ON COLUMN public.photos.migration_status IS '迁移状态: pending, in_progress, completed, failed, rollback';
COMMENT ON COLUMN public.photos.migrated_at IS '迁移完成时间';
COMMENT ON COLUMN public.photos.file_id IS '云盘文件ID，用于某些存储策略';

-- 9. 创建迁移日志表
CREATE TABLE IF NOT EXISTS public.photo_migration_logs (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    photo_id UUID REFERENCES public.photos(id) ON DELETE CASCADE,
    from_storage VARCHAR(20) NOT NULL,
    to_storage VARCHAR(20) NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'pending',
    error_message TEXT,
    started_at TIMESTAMPTZ DEFAULT NOW(),
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 10. 为迁移日志表添加索引
CREATE INDEX IF NOT EXISTS idx_migration_logs_photo_id ON public.photo_migration_logs(photo_id);
CREATE INDEX IF NOT EXISTS idx_migration_logs_status ON public.photo_migration_logs(status);
CREATE INDEX IF NOT EXISTS idx_migration_logs_created_at ON public.photo_migration_logs(created_at);

-- 11. 添加迁移日志表注释
COMMENT ON TABLE public.photo_migration_logs IS '照片迁移日志表';
COMMENT ON COLUMN public.photo_migration_logs.status IS '迁移状态: pending, in_progress, completed, failed, rollback';

-- 12. 更新photos表的RLS策略以支持新字段
-- 用户只能查看自己宠物的照片（包括新字段）
DROP POLICY IF EXISTS "Users can view own pet photos" ON public.photos;
CREATE POLICY "Users can view own pet photos" ON public.photos
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM public.pets 
            WHERE pets.id = photos.pet_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能为自己的宠物添加照片（包括新字段）
DROP POLICY IF EXISTS "Users can insert photos for own pets" ON public.photos;
CREATE POLICY "Users can insert photos for own pets" ON public.photos
    FOR INSERT WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.pets 
            WHERE pets.id = photos.pet_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能更新自己宠物的照片（包括新字段）
DROP POLICY IF EXISTS "Users can update own pet photos" ON public.photos;
CREATE POLICY "Users can update own pet photos" ON public.photos
    FOR UPDATE USING (
        EXISTS (
            SELECT 1 FROM public.pets 
            WHERE pets.id = photos.pet_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能删除自己宠物的照片
DROP POLICY IF EXISTS "Users can delete own pet photos" ON public.photos;
CREATE POLICY "Users can delete own pet photos" ON public.photos
    FOR DELETE USING (
        EXISTS (
            SELECT 1 FROM public.pets 
            WHERE pets.id = photos.pet_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 13. 为迁移日志表启用RLS
ALTER TABLE public.photo_migration_logs ENABLE ROW LEVEL SECURITY;

-- 用户只能查看自己宠物的迁移日志
CREATE POLICY "Users can view own pet migration logs" ON public.photo_migration_logs
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM public.photos 
            JOIN public.pets ON pets.id = photos.pet_id
            WHERE photos.id = photo_migration_logs.photo_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能为自己的宠物创建迁移日志
CREATE POLICY "Users can insert migration logs for own pets" ON public.photo_migration_logs
    FOR INSERT WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.photos 
            JOIN public.pets ON pets.id = photos.pet_id
            WHERE photos.id = photo_migration_logs.photo_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能更新自己宠物的迁移日志
CREATE POLICY "Users can update own pet migration logs" ON public.photo_migration_logs
    FOR UPDATE USING (
        EXISTS (
            SELECT 1 FROM public.photos 
            JOIN public.pets ON pets.id = photos.pet_id
            WHERE photos.id = photo_migration_logs.photo_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 14. 创建存储统计视图
CREATE OR REPLACE VIEW public.storage_statistics AS
SELECT 
    storage_type,
    COUNT(*) as photo_count,
    SUM(size) as total_size,
    AVG(size) as avg_size,
    MIN(created_at) as first_upload,
    MAX(created_at) as last_upload
FROM public.photos 
GROUP BY storage_type;

-- 15. 创建迁移进度视图
CREATE OR REPLACE VIEW public.migration_progress AS
SELECT 
    migration_status,
    COUNT(*) as count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) as percentage
FROM public.photos 
GROUP BY migration_status;

-- 16. 验证脚本执行结果
DO $$
BEGIN
    -- 检查新字段是否添加成功
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'photos' AND column_name = 'storage_type'
    ) THEN
        RAISE EXCEPTION 'storage_type字段添加失败';
    END IF;
    
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_name = 'photos' AND column_name = 'migration_status'
    ) THEN
        RAISE EXCEPTION 'migration_status字段添加失败';
    END IF;
    
    -- 检查迁移日志表是否创建成功
    IF NOT EXISTS (
        SELECT 1 FROM information_schema.tables 
        WHERE table_name = 'photo_migration_logs'
    ) THEN
        RAISE EXCEPTION 'photo_migration_logs表创建失败';
    END IF;
    
    RAISE NOTICE '数据库迁移脚本执行成功！';
END $$;

-- 17. 显示执行结果摘要
SELECT 
    'photos表字段扩展' as operation,
    'completed' as status,
    '添加了storage_type, original_url, migration_status, migrated_at, file_id字段' as details
UNION ALL
SELECT 
    'photo_migration_logs表创建' as operation,
    'completed' as status,
    '创建了迁移日志表用于跟踪迁移过程' as details
UNION ALL
SELECT 
    'RLS策略更新' as operation,
    'completed' as status,
    '更新了photos表和migration_logs表的行级安全策略' as details
UNION ALL
SELECT 
    '索引创建' as operation,
    'completed' as status,
    '为新字段创建了性能优化索引' as details
UNION ALL
SELECT 
    '统计视图创建' as operation,
    'completed' as status,
    '创建了storage_statistics和migration_progress视图' as details;
