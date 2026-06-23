-- 体重记录图片存储字段添加脚本
-- 为weight_records表添加图片存储相关字段
-- 参考expense_records表的图片字段设计
-- 请在Supabase SQL编辑器中执行此脚本

-- 添加存储类型字段
ALTER TABLE public.weight_records
ADD COLUMN IF NOT EXISTS storage_type VARCHAR(20) DEFAULT 'supabase';

-- 添加S3存储路径字段（用于存储主图片S3路径）
ALTER TABLE public.weight_records
ADD COLUMN IF NOT EXISTS s3_image_path TEXT;

-- 添加S3额外图片路径字段（JSON格式存储多个S3路径）
ALTER TABLE public.weight_records
ADD COLUMN IF NOT EXISTS s3_additional_images TEXT;

-- 添加传统图片URL字段（向后兼容）
ALTER TABLE public.weight_records
ADD COLUMN IF NOT EXISTS image_url TEXT;

-- 添加传统额外图片URL字段（向后兼容）
ALTER TABLE public.weight_records
ADD COLUMN IF NOT EXISTS additional_images TEXT;

-- 创建索引以提高查询性能
CREATE INDEX IF NOT EXISTS idx_weight_records_storage_type ON public.weight_records(storage_type);

-- 添加字段注释
COMMENT ON COLUMN public.weight_records.storage_type IS '存储类型：supabase（Supabase存储）、binfen_s3（缤纷云S3）、hybrid（混合存储）';
COMMENT ON COLUMN public.weight_records.s3_image_path IS '缤纷云S3主图片存储路径';
COMMENT ON COLUMN public.weight_records.s3_additional_images IS '缤纷云S3额外图片路径数组（JSON格式）';
COMMENT ON COLUMN public.weight_records.image_url IS '传统图片URL（向后兼容Supabase存储）';
COMMENT ON COLUMN public.weight_records.additional_images IS '传统额外图片URL数组（JSON格式，向后兼容）';

-- 验证表结构
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns
WHERE table_name = 'weight_records'
AND table_schema = 'public'
ORDER BY ordinal_position;

-- 执行完成提示
SELECT 'weight_records表图片字段添加完成！' as status;
