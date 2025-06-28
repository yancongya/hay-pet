-- 为提醒事项表添加任务模式字段的迁移脚本
-- 执行日期: 2024年
-- 目的: 区分日期模式和循环模式，优化循环任务逻辑

-- 添加任务模式字段
ALTER TABLE public.reminders 
ADD COLUMN IF NOT EXISTS task_mode TEXT DEFAULT 'date' CHECK (task_mode IN ('date', 'cycle'));

-- 添加循环任务的下次执行时间字段
ALTER TABLE public.reminders 
ADD COLUMN IF NOT EXISTS next_cycle_date TIMESTAMPTZ;

-- 添加循环任务的最后重置时间字段
ALTER TABLE public.reminders 
ADD COLUMN IF NOT EXISTS last_reset_at TIMESTAMPTZ;

-- 添加循环任务的基准时间字段（用于计算下次循环时间）
ALTER TABLE public.reminders 
ADD COLUMN IF NOT EXISTS cycle_base_date TIMESTAMPTZ;

-- 为现有数据设置默认值
-- 如果有循环设置，则设为循环模式，否则为日期模式
UPDATE public.reminders 
SET task_mode = CASE 
    WHEN repeat_type IS NOT NULL AND repeat_type != 'none' THEN 'cycle'
    ELSE 'date'
END
WHERE task_mode IS NULL;

-- 为循环模式的任务设置基准时间
UPDATE public.reminders 
SET cycle_base_date = due_date,
    next_cycle_date = due_date
WHERE task_mode = 'cycle' AND cycle_base_date IS NULL;

-- 添加索引以提高查询性能
CREATE INDEX IF NOT EXISTS idx_reminders_task_mode ON public.reminders(task_mode);
CREATE INDEX IF NOT EXISTS idx_reminders_next_cycle_date ON public.reminders(next_cycle_date);
CREATE INDEX IF NOT EXISTS idx_reminders_last_reset_at ON public.reminders(last_reset_at);

-- 添加注释
COMMENT ON COLUMN public.reminders.task_mode IS '任务模式：date(日期模式), cycle(循环模式)';
COMMENT ON COLUMN public.reminders.next_cycle_date IS '循环任务的下次执行时间';
COMMENT ON COLUMN public.reminders.last_reset_at IS '循环任务的最后重置时间';
COMMENT ON COLUMN public.reminders.cycle_base_date IS '循环任务的基准时间，用于计算下次循环时间';

-- 创建循环任务自动重置的函数
CREATE OR REPLACE FUNCTION reset_cycle_tasks()
RETURNS void AS $$
DECLARE
    task_record RECORD;
    next_date TIMESTAMPTZ;
BEGIN
    -- 查找需要重置的循环任务
    FOR task_record IN 
        SELECT * FROM public.reminders 
        WHERE task_mode = 'cycle' 
        AND is_completed = true 
        AND next_cycle_date <= NOW()
        AND repeat_type != 'none'
    LOOP
        -- 计算下次循环时间
        CASE task_record.repeat_type
            WHEN 'daily' THEN
                next_date := task_record.next_cycle_date + INTERVAL '1 day' * task_record.repeat_interval;
            WHEN 'weekly' THEN
                next_date := task_record.next_cycle_date + INTERVAL '1 week' * task_record.repeat_interval;
            WHEN 'monthly' THEN
                next_date := task_record.next_cycle_date + INTERVAL '1 month' * task_record.repeat_interval;
            WHEN 'yearly' THEN
                next_date := task_record.next_cycle_date + INTERVAL '1 year' * task_record.repeat_interval;
            WHEN 'custom' THEN
                next_date := task_record.next_cycle_date + INTERVAL '1 day' * task_record.repeat_interval;
            ELSE
                next_date := task_record.next_cycle_date + INTERVAL '1 day';
        END CASE;
        
        -- 重置任务状态
        UPDATE public.reminders 
        SET is_completed = false,
            next_cycle_date = next_date,
            last_reset_at = NOW(),
            updated_at = NOW()
        WHERE id = task_record.id;
        
        RAISE NOTICE '重置循环任务: % (ID: %)', task_record.title, task_record.id;
    END LOOP;
END;
$$ LANGUAGE plpgsql;

-- 创建定时任务触发器（可选，需要pg_cron扩展）
-- 注释掉，因为不是所有环境都有pg_cron
-- SELECT cron.schedule('reset-cycle-tasks', '0 0 * * *', 'SELECT reset_cycle_tasks();');

-- 验证迁移结果
SELECT 
    column_name, 
    data_type, 
    column_default, 
    is_nullable
FROM information_schema.columns 
WHERE table_name = 'reminders' 
AND table_schema = 'public'
AND column_name IN ('task_mode', 'next_cycle_date', 'last_reset_at', 'cycle_base_date')
ORDER BY ordinal_position;

-- 验证数据迁移结果
SELECT 
    task_mode,
    repeat_type,
    COUNT(*) as count
FROM public.reminders 
GROUP BY task_mode, repeat_type
ORDER BY task_mode, repeat_type;
