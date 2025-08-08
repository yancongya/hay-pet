-- 修复照片storage_type字段的SQL脚本
-- 将已迁移到缤纷云但storage_type仍为supabase的照片记录更新为binfen

-- 查看当前状态
SELECT 
  storage_type,
  migration_status,
  COUNT(*) as count
FROM photos 
GROUP BY storage_type, migration_status
ORDER BY storage_type, migration_status;

-- 查看需要修复的照片（URL包含缤纷云域名但storage_type仍为supabase）
SELECT 
  id,
  name,
  storage_type,
  migration_status,
  url
FROM photos 
WHERE storage_type = 'supabase' 
  AND (url LIKE '%s3.bitiful.net%' OR url LIKE '%binfencloud%')
LIMIT 10;

-- 修复storage_type字段
-- 将URL包含缤纷云域名的照片的storage_type更新为binfen
UPDATE photos 
SET 
  storage_type = 'binfen',
  migration_status = CASE 
    WHEN migration_status = 'pending' THEN 'completed'
    ELSE migration_status
  END,
  migrated_at = CASE 
    WHEN migrated_at IS NULL THEN NOW()
    ELSE migrated_at
  END
WHERE storage_type = 'supabase' 
  AND (url LIKE '%s3.bitiful.net%' OR url LIKE '%binfencloud%');

-- 验证修复结果
SELECT 
  storage_type,
  migration_status,
  COUNT(*) as count
FROM photos 
GROUP BY storage_type, migration_status
ORDER BY storage_type, migration_status;

-- 查看修复后的照片记录
SELECT 
  id,
  name,
  storage_type,
  migration_status,
  url
FROM photos 
WHERE storage_type = 'binfen'
LIMIT 10;