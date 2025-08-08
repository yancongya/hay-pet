-- 创建用户凭证表用于安全存储API密钥
CREATE TABLE IF NOT EXISTS user_credentials (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  provider VARCHAR(50) NOT NULL,
  encrypted_data TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(user_id, provider)
);

-- 启用RLS
ALTER TABLE user_credentials ENABLE ROW LEVEL SECURITY;

-- 用户只能查看自己的凭证
CREATE POLICY "Users can view own credentials" ON user_credentials
  FOR SELECT USING (user_id = auth.uid());

-- 用户只能插入自己的凭证
CREATE POLICY "Users can insert own credentials" ON user_credentials
  FOR INSERT WITH CHECK (user_id = auth.uid());

-- 用户只能更新自己的凭证
CREATE POLICY "Users can update own credentials" ON user_credentials
  FOR UPDATE USING (user_id = auth.uid());

-- 用户只能删除自己的凭证
CREATE POLICY "Users can delete own credentials" ON user_credentials
  FOR DELETE USING (user_id = auth.uid());

-- 创建索引提高查询性能
CREATE INDEX IF NOT EXISTS idx_user_credentials_user_provider 
  ON user_credentials(user_id, provider);

-- 添加注释
COMMENT ON TABLE user_credentials IS '用户API凭证安全存储表';
COMMENT ON COLUMN user_credentials.user_id IS '用户ID，关联auth.users表';
COMMENT ON COLUMN user_credentials.provider IS '服务提供商标识，如123pan、supabase等';
COMMENT ON COLUMN user_credentials.encrypted_data IS 'AES加密后的凭证数据';
COMMENT ON COLUMN user_credentials.created_at IS '创建时间';
COMMENT ON COLUMN user_credentials.updated_at IS '最后更新时间';