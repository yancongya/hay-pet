-- 视频支持数据库迁移脚本
-- 为相册功能添加视频支持的数据库结构扩展
-- 执行日期: 2025-01-12
-- 阶段: 第一阶段第1周 - 数据库和基础架构

-- ==========================================
-- 1. 为photos表添加视频相关字段
-- ==========================================

-- 添加视频时长字段（秒）
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS duration INTEGER;

-- 添加分辨率字段（格式：1920x1080）
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS resolution VARCHAR(20);

-- 添加编码格式字段
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS codec VARCHAR(50);

-- 添加音频轨道标识
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS has_audio BOOLEAN DEFAULT false;

-- 添加缩略图URL字段
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS thumbnail_url TEXT;

-- 添加缩略图存储路径字段
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS thumbnail_path TEXT;

-- 添加媒体类型字段（用于区分图片和视频）
ALTER TABLE public.photos ADD COLUMN IF NOT EXISTS media_type VARCHAR(10) DEFAULT 'image';

-- 添加字段注释
COMMENT ON COLUMN public.photos.duration IS '视频时长（秒），图片为NULL';
COMMENT ON COLUMN public.photos.resolution IS '媒体分辨率，格式：宽x高（如1920x1080）';
COMMENT ON COLUMN public.photos.codec IS '视频编码格式（如H.264, VP9等）';
COMMENT ON COLUMN public.photos.has_audio IS '是否包含音频轨道';
COMMENT ON COLUMN public.photos.thumbnail_url IS '缩略图访问URL';
COMMENT ON COLUMN public.photos.thumbnail_path IS '缩略图存储路径';
COMMENT ON COLUMN public.photos.media_type IS '媒体类型：image（图片）或video（视频）';

-- ==========================================
-- 2. 创建视频缩略图表
-- ==========================================

CREATE TABLE IF NOT EXISTS public.video_thumbnails (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    photo_id UUID REFERENCES public.photos(id) ON DELETE CASCADE,
    thumbnail_url TEXT NOT NULL,
    thumbnail_path TEXT NOT NULL,
    storage_type VARCHAR(20) DEFAULT 'binfen',
    size_type VARCHAR(10) NOT NULL CHECK (size_type IN ('small', 'medium', 'large')),
    width INTEGER,
    height INTEGER,
    file_size INTEGER,
    time_offset DECIMAL(5,2) DEFAULT 0, -- 截图时间点（秒）
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 添加表注释
COMMENT ON TABLE public.video_thumbnails IS '视频缩略图表，存储视频的多个尺寸缩略图';
COMMENT ON COLUMN public.video_thumbnails.photo_id IS '关联的视频记录ID';
COMMENT ON COLUMN public.video_thumbnails.size_type IS '缩略图尺寸类型：small（150px）、medium（300px）、large（600px）';
COMMENT ON COLUMN public.video_thumbnails.time_offset IS '缩略图截取的时间点（秒）';

-- ==========================================
-- 3. 创建视频处理队列表
-- ==========================================

CREATE TABLE IF NOT EXISTS public.video_processing_jobs (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    photo_id UUID REFERENCES public.photos(id) ON DELETE CASCADE,
    job_type VARCHAR(20) NOT NULL CHECK (job_type IN ('thumbnail', 'metadata', 'conversion', 'compression')),
    status VARCHAR(20) DEFAULT 'pending' CHECK (status IN ('pending', 'processing', 'completed', 'failed', 'cancelled')),
    progress INTEGER DEFAULT 0 CHECK (progress >= 0 AND progress <= 100),
    error_message TEXT,
    job_data JSONB, -- 存储任务相关的配置和参数
    result_data JSONB, -- 存储处理结果数据
    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 添加表注释
COMMENT ON TABLE public.video_processing_jobs IS '视频处理任务队列表';
COMMENT ON COLUMN public.video_processing_jobs.job_type IS '任务类型：thumbnail（缩略图生成）、metadata（元数据提取）、conversion（格式转换）、compression（压缩）';
COMMENT ON COLUMN public.video_processing_jobs.status IS '任务状态：pending（待处理）、processing（处理中）、completed（已完成）、failed（失败）、cancelled（已取消）';
COMMENT ON COLUMN public.video_processing_jobs.progress IS '任务进度百分比（0-100）';
COMMENT ON COLUMN public.video_processing_jobs.job_data IS '任务配置参数（JSON格式）';
COMMENT ON COLUMN public.video_processing_jobs.result_data IS '处理结果数据（JSON格式）';

-- ==========================================
-- 4. 创建索引优化查询性能
-- ==========================================

-- photos表视频相关字段索引
CREATE INDEX IF NOT EXISTS idx_photos_media_type ON public.photos(media_type);
CREATE INDEX IF NOT EXISTS idx_photos_duration ON public.photos(duration) WHERE duration IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_photos_has_audio ON public.photos(has_audio) WHERE has_audio = true;
CREATE INDEX IF NOT EXISTS idx_photos_pet_media_type ON public.photos(pet_id, media_type);

-- video_thumbnails表索引
CREATE INDEX IF NOT EXISTS idx_video_thumbnails_photo_id ON public.video_thumbnails(photo_id);
CREATE INDEX IF NOT EXISTS idx_video_thumbnails_size_type ON public.video_thumbnails(size_type);
CREATE INDEX IF NOT EXISTS idx_video_thumbnails_photo_size ON public.video_thumbnails(photo_id, size_type);

-- video_processing_jobs表索引
CREATE INDEX IF NOT EXISTS idx_video_jobs_photo_id ON public.video_processing_jobs(photo_id);
CREATE INDEX IF NOT EXISTS idx_video_jobs_status ON public.video_processing_jobs(status);
CREATE INDEX IF NOT EXISTS idx_video_jobs_type_status ON public.video_processing_jobs(job_type, status);
CREATE INDEX IF NOT EXISTS idx_video_jobs_created_at ON public.video_processing_jobs(created_at);

-- ==========================================
-- 5. 启用行级安全策略 (RLS)
-- ==========================================

-- 启用video_thumbnails表的RLS
ALTER TABLE public.video_thumbnails ENABLE ROW LEVEL SECURITY;

-- 用户只能查看自己宠物的视频缩略图
DROP POLICY IF EXISTS "Users can view own pet video thumbnails" ON public.video_thumbnails;
CREATE POLICY "Users can view own pet video thumbnails" ON public.video_thumbnails
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM public.photos 
            JOIN public.pets ON pets.id = photos.pet_id
            WHERE photos.id = video_thumbnails.photo_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能为自己的宠物视频添加缩略图
DROP POLICY IF EXISTS "Users can insert video thumbnails for own pets" ON public.video_thumbnails;
CREATE POLICY "Users can insert video thumbnails for own pets" ON public.video_thumbnails
    FOR INSERT WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.photos 
            JOIN public.pets ON pets.id = photos.pet_id
            WHERE photos.id = video_thumbnails.photo_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能更新自己宠物的视频缩略图
DROP POLICY IF EXISTS "Users can update own pet video thumbnails" ON public.video_thumbnails;
CREATE POLICY "Users can update own pet video thumbnails" ON public.video_thumbnails
    FOR UPDATE USING (
        EXISTS (
            SELECT 1 FROM public.photos 
            JOIN public.pets ON pets.id = photos.pet_id
            WHERE photos.id = video_thumbnails.photo_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能删除自己宠物的视频缩略图
DROP POLICY IF EXISTS "Users can delete own pet video thumbnails" ON public.video_thumbnails;
CREATE POLICY "Users can delete own pet video thumbnails" ON public.video_thumbnails
    FOR DELETE USING (
        EXISTS (
            SELECT 1 FROM public.photos 
            JOIN public.pets ON pets.id = photos.pet_id
            WHERE photos.id = video_thumbnails.photo_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 启用video_processing_jobs表的RLS
ALTER TABLE public.video_processing_jobs ENABLE ROW LEVEL SECURITY;

-- 用户只能查看自己宠物的视频处理任务
DROP POLICY IF EXISTS "Users can view own pet video jobs" ON public.video_processing_jobs;
CREATE POLICY "Users can view own pet video jobs" ON public.video_processing_jobs
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM public.photos 
            JOIN public.pets ON pets.id = photos.pet_id
            WHERE photos.id = video_processing_jobs.photo_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能为自己的宠物视频创建处理任务
DROP POLICY IF EXISTS "Users can insert video jobs for own pets" ON public.video_processing_jobs;
CREATE POLICY "Users can insert video jobs for own pets" ON public.video_processing_jobs
    FOR INSERT WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.photos 
            JOIN public.pets ON pets.id = photos.pet_id
            WHERE photos.id = video_processing_jobs.photo_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能更新自己宠物的视频处理任务
DROP POLICY IF EXISTS "Users can update own pet video jobs" ON public.video_processing_jobs;
CREATE POLICY "Users can update own pet video jobs" ON public.video_processing_jobs
    FOR UPDATE USING (
        EXISTS (
            SELECT 1 FROM public.photos 
            JOIN public.pets ON pets.id = photos.pet_id
            WHERE photos.id = video_processing_jobs.photo_id 
            AND pets.user_id = auth.uid()
        )
    );

-- ==========================================
-- 6. 更新现有数据
-- ==========================================

-- 将现有记录的media_type设置为image
UPDATE public.photos 
SET media_type = 'image' 
WHERE media_type IS NULL OR media_type = '';

-- ==========================================
-- 7. 验证迁移结果
-- ==========================================

-- 验证photos表新字段
SELECT column_name, data_type, is_nullable, column_default
FROM information_schema.columns 
WHERE table_name = 'photos' 
AND column_name IN ('duration', 'resolution', 'codec', 'has_audio', 'thumbnail_url', 'thumbnail_path', 'media_type')
ORDER BY column_name;

-- 验证新表创建
SELECT table_name, table_comment
FROM information_schema.tables 
WHERE table_schema = 'public' 
AND table_name IN ('video_thumbnails', 'video_processing_jobs');

-- 显示执行结果摘要
SELECT 
    'photos表字段扩展' as operation,
    'completed' as status,
    '添加了duration, resolution, codec, has_audio, thumbnail_url, thumbnail_path, media_type字段' as details
UNION ALL
SELECT 
    'video_thumbnails表创建' as operation,
    'completed' as status,
    '创建了视频缩略图存储表' as details
UNION ALL
SELECT 
    'video_processing_jobs表创建' as operation,
    'completed' as status,
    '创建了视频处理任务队列表' as details
UNION ALL
SELECT 
    'RLS策略配置' as operation,
    'completed' as status,
    '为新表配置了行级安全策略' as details
UNION ALL
SELECT 
    '索引创建' as operation,
    'completed' as status,
    '为新字段和表创建了性能优化索引' as details;

-- 执行完成提示
SELECT '🎉 视频支持数据库迁移完成！现在可以开始实现文件类型检测和元数据提取功能。' as message;
