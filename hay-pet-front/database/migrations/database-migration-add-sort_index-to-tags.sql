-- 添加 sort_index 列到 pet_tags 表
ALTER TABLE pet_tags
ADD COLUMN sort_index INT;

-- 为现有的行设置初始排序值
UPDATE pet_tags
SET sort_index = (SELECT row_number() OVER (ORDER BY id) FROM pet_tags AS sub_pet_tags WHERE sub_pet_tags.id = pet_tags.id);

-- 为 sort_index 列添加索引以提高查询性能（可选）
CREATE INDEX IF NOT EXISTS idx_pet_tags_sort_index ON pet_tags (sort_index); 