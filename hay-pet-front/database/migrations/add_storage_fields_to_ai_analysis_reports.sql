-- 为ai_analysis_reports表添加存储相关字段
-- 用于支持缤纷云S3存储

-- 首先修改analysis_content字段为可空（支持S3存储时不在数据库中存储内容）
ALTER TABLE ai_analysis_reports
ALTER COLUMN analysis_content DROP NOT NULL;

-- 添加存储路径字段
ALTER TABLE ai_analysis_reports
ADD COLUMN IF NOT EXISTS storage_path TEXT;

-- 添加存储类型字段
ALTER TABLE ai_analysis_reports
ADD COLUMN IF NOT EXISTS storage_type VARCHAR(20) DEFAULT 'database';

-- 添加迁移时间字段
ALTER TABLE ai_analysis_reports
ADD COLUMN IF NOT EXISTS migrated_at TIMESTAMP WITH TIME ZONE;

-- 添加迁移状态字段
ALTER TABLE ai_analysis_reports
ADD COLUMN IF NOT EXISTS migration_status VARCHAR(20);

-- 添加索引以提高查询性能
CREATE INDEX IF NOT EXISTS idx_ai_analysis_reports_storage_type 
ON ai_analysis_reports(storage_type);

CREATE INDEX IF NOT EXISTS idx_ai_analysis_reports_migration_status 
ON ai_analysis_reports(migration_status);

-- 添加注释
COMMENT ON COLUMN ai_analysis_reports.storage_path IS '文档存储路径（缤纷云S3路径或其他存储路径）';
COMMENT ON COLUMN ai_analysis_reports.storage_type IS '存储类型：database（数据库）、binfen_s3（缤纷云S3）、supabase（Supabase存储桶）';
COMMENT ON COLUMN ai_analysis_reports.migrated_at IS '迁移时间';
COMMENT ON COLUMN ai_analysis_reports.migration_status IS '迁移状态：pending（待迁移）、completed（已完成）、failed（失败）';
