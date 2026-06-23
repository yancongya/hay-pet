-- 视频支持数据库迁移验证脚本
-- 用于验证add_video_support.sql迁移脚本的执行结果
-- 执行此脚本来确认所有变更都已正确应用

-- ==========================================
-- 1. 验证photos表新字段
-- ==========================================

SELECT 
    '检查photos表新字段' as check_type,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns 
WHERE table_schema = 'public'
AND table_name = 'photos' 
AND column_name IN ('duration', 'resolution', 'codec', 'has_audio', 'thumbnail_url', 'thumbnail_path', 'media_type')
ORDER BY column_name;

-- ==========================================
-- 2. 验证新表创建
-- ==========================================

SELECT 
    '检查新表创建' as check_type,
    table_name,
    (SELECT COUNT(*) FROM information_schema.columns WHERE table_name = t.table_name AND table_schema = 'public') as column_count
FROM information_schema.tables t
WHERE table_schema = 'public' 
AND table_name IN ('video_thumbnails', 'video_processing_jobs');

-- ==========================================
-- 3. 验证索引创建
-- ==========================================

SELECT 
    '检查索引创建' as check_type,
    indexname as index_name,
    tablename as table_name
FROM pg_indexes 
WHERE schemaname = 'public'
AND (
    indexname LIKE 'idx_photos_media_type%' OR
    indexname LIKE 'idx_photos_duration%' OR
    indexname LIKE 'idx_photos_has_audio%' OR
    indexname LIKE 'idx_video_thumbnails%' OR
    indexname LIKE 'idx_video_jobs%'
)
ORDER BY tablename, indexname;

-- ==========================================
-- 4. 验证RLS策略
-- ==========================================

SELECT 
    '检查RLS策略' as check_type,
    schemaname,
    tablename,
    policyname,
    cmd as policy_type
FROM pg_policies 
WHERE schemaname = 'public'
AND tablename IN ('video_thumbnails', 'video_processing_jobs')
ORDER BY tablename, policyname;

-- ==========================================
-- 5. 验证现有数据完整性
-- ==========================================

-- 检查现有photos记录的media_type字段
SELECT 
    '检查现有数据' as check_type,
    media_type,
    COUNT(*) as record_count
FROM public.photos 
GROUP BY media_type
ORDER BY media_type;

-- 检查是否有NULL的media_type（应该没有）
SELECT 
    '检查NULL media_type' as check_type,
    COUNT(*) as null_count
FROM public.photos 
WHERE media_type IS NULL;

-- ==========================================
-- 6. 表结构完整性检查
-- ==========================================

-- video_thumbnails表结构检查
SELECT 
    '检查video_thumbnails表结构' as check_type,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public'
AND table_name = 'video_thumbnails'
ORDER BY ordinal_position;

-- video_processing_jobs表结构检查
SELECT 
    '检查video_processing_jobs表结构' as check_type,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns 
WHERE table_schema = 'public'
AND table_name = 'video_processing_jobs'
ORDER BY ordinal_position;

-- ==========================================
-- 7. 权限检查
-- ==========================================

-- 检查表的RLS是否启用
SELECT 
    '检查RLS启用状态' as check_type,
    schemaname,
    tablename,
    rowsecurity as rls_enabled
FROM pg_tables 
WHERE schemaname = 'public'
AND tablename IN ('photos', 'video_thumbnails', 'video_processing_jobs')
ORDER BY tablename;

-- ==========================================
-- 8. 迁移完成状态报告
-- ==========================================

-- 生成迁移状态报告
WITH migration_status AS (
    SELECT 
        'photos表字段扩展' as component,
        CASE 
            WHEN EXISTS (
                SELECT 1 FROM information_schema.columns 
                WHERE table_name = 'photos' 
                AND column_name IN ('duration', 'resolution', 'codec', 'has_audio', 'thumbnail_url', 'thumbnail_path', 'media_type')
                HAVING COUNT(*) = 7
            ) THEN '✅ 完成'
            ELSE '❌ 未完成'
        END as status
    
    UNION ALL
    
    SELECT 
        'video_thumbnails表创建' as component,
        CASE 
            WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'video_thumbnails')
            THEN '✅ 完成'
            ELSE '❌ 未完成'
        END as status
    
    UNION ALL
    
    SELECT 
        'video_processing_jobs表创建' as component,
        CASE 
            WHEN EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'video_processing_jobs')
            THEN '✅ 完成'
            ELSE '❌ 未完成'
        END as status
    
    UNION ALL
    
    SELECT 
        '索引创建' as component,
        CASE 
            WHEN EXISTS (
                SELECT 1 FROM pg_indexes 
                WHERE indexname LIKE 'idx_photos_media_type%'
                OR indexname LIKE 'idx_video_thumbnails%'
                OR indexname LIKE 'idx_video_jobs%'
                HAVING COUNT(*) >= 8
            ) THEN '✅ 完成'
            ELSE '❌ 未完成'
        END as status
    
    UNION ALL
    
    SELECT 
        'RLS策略配置' as component,
        CASE 
            WHEN EXISTS (
                SELECT 1 FROM pg_policies 
                WHERE tablename IN ('video_thumbnails', 'video_processing_jobs')
                HAVING COUNT(*) >= 8
            ) THEN '✅ 完成'
            ELSE '❌ 未完成'
        END as status
)
SELECT 
    '🔍 迁移状态报告' as report_title,
    component,
    status
FROM migration_status
ORDER BY component;

-- 最终验证消息
SELECT 
    CASE 
        WHEN NOT EXISTS (
            SELECT 1 FROM migration_status 
            WHERE status LIKE '❌%'
        ) THEN '🎉 数据库迁移验证通过！所有组件都已正确创建和配置。'
        ELSE '⚠️ 数据库迁移存在问题，请检查上述报告中标记为❌的项目。'
    END as final_message
FROM (
    SELECT 
        CASE 
            WHEN EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'photos' AND column_name = 'media_type')
            AND EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'video_thumbnails')
            AND EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'video_processing_jobs')
            THEN 'success'
            ELSE 'failed'
        END as migration_status
) ms;
