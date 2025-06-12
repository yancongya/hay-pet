-- 宠物管理应用数据库表结构
-- 请在Supabase SQL编辑器中执行此脚本

-- 创建宠物表
CREATE TABLE IF NOT EXISTS public.pets (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    species TEXT NOT NULL,
    age INTEGER,
    gender TEXT CHECK (gender IN ('male', 'female', 'unknown')),
    avatar_url TEXT,
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 创建体重记录表
CREATE TABLE IF NOT EXISTS public.weight_records (
    id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    pet_id UUID REFERENCES public.pets(id) ON DELETE CASCADE,
    weight DECIMAL(5,2) NOT NULL,
    record_date DATE NOT NULL DEFAULT CURRENT_DATE,
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 启用行级安全策略 (RLS)
ALTER TABLE public.pets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.weight_records ENABLE ROW LEVEL SECURITY;

-- 创建宠物表的RLS策略
-- 用户只能查看自己的宠物
CREATE POLICY "Users can view own pets" ON public.pets
    FOR SELECT USING (auth.uid() = user_id);

-- 用户只能插入自己的宠物
CREATE POLICY "Users can insert own pets" ON public.pets
    FOR INSERT WITH CHECK (auth.uid() = user_id);

-- 用户只能更新自己的宠物
CREATE POLICY "Users can update own pets" ON public.pets
    FOR UPDATE USING (auth.uid() = user_id);

-- 用户只能删除自己的宠物
CREATE POLICY "Users can delete own pets" ON public.pets
    FOR DELETE USING (auth.uid() = user_id);

-- 创建体重记录表的RLS策略
-- 用户只能查看自己宠物的体重记录
CREATE POLICY "Users can view own pet weight records" ON public.weight_records
    FOR SELECT USING (
        EXISTS (
            SELECT 1 FROM public.pets 
            WHERE pets.id = weight_records.pet_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能为自己的宠物添加体重记录
CREATE POLICY "Users can insert weight records for own pets" ON public.weight_records
    FOR INSERT WITH CHECK (
        EXISTS (
            SELECT 1 FROM public.pets 
            WHERE pets.id = weight_records.pet_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能更新自己宠物的体重记录
CREATE POLICY "Users can update own pet weight records" ON public.weight_records
    FOR UPDATE USING (
        EXISTS (
            SELECT 1 FROM public.pets 
            WHERE pets.id = weight_records.pet_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 用户只能删除自己宠物的体重记录
CREATE POLICY "Users can delete own pet weight records" ON public.weight_records
    FOR DELETE USING (
        EXISTS (
            SELECT 1 FROM public.pets 
            WHERE pets.id = weight_records.pet_id 
            AND pets.user_id = auth.uid()
        )
    );

-- 创建存储桶用于宠物头像 (如果不存在)
-- 注意：这需要在Supabase Storage中手动创建，或者使用Supabase客户端代码创建
-- INSERT INTO storage.buckets (id, name, public) VALUES ('pet-media', 'pet-media', true);

-- 创建存储策略 (如果使用Supabase Storage)
-- CREATE POLICY "Avatar images are publicly accessible" ON storage.objects
--     FOR SELECT USING (bucket_id = 'pet-media');

-- CREATE POLICY "Users can upload avatar images" ON storage.objects
--     FOR INSERT WITH CHECK (bucket_id = 'pet-media' AND auth.role() = 'authenticated');

-- CREATE POLICY "Users can update own avatar images" ON storage.objects
--     FOR UPDATE USING (bucket_id = 'pet-media' AND auth.uid()::text = (storage.foldername(name))[1]);

-- CREATE POLICY "Users can delete own avatar images" ON storage.objects
--     FOR DELETE USING (bucket_id = 'pet-media' AND auth.uid()::text = (storage.foldername(name))[1]);

-- 创建更新时间戳的函数
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

-- 为pets表创建更新时间戳的触发器
CREATE TRIGGER update_pets_updated_at
    BEFORE UPDATE ON public.pets
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- 创建索引以提高查询性能
CREATE INDEX IF NOT EXISTS idx_pets_user_id ON public.pets(user_id);
CREATE INDEX IF NOT EXISTS idx_weight_records_pet_id ON public.weight_records(pet_id);
CREATE INDEX IF NOT EXISTS idx_weight_records_date ON public.weight_records(record_date);

-- 完成提示
-- 执行完成后，您的数据库将包含以下表：
-- 1. pets - 宠物信息表
-- 2. weight_records - 体重记录表
-- 以及相应的RLS策略确保数据安全