"""
数据库迁移脚本 - 添加鹦鹉管理新字段
运行方式: python -m src.migrations.add_parrot_fields
"""

import sqlite3
import os
from pathlib import Path

# 数据库路径
DB_PATH = Path(__file__).parent.parent.parent / "haypet.db"


def migrate():
    """添加新字段到 pets 表"""
    if not DB_PATH.exists():
        print(f"数据库文件不存在: {DB_PATH}")
        print("首次启动时会自动创建表，无需迁移。")
        return

    conn = sqlite3.connect(str(DB_PATH))
    cursor = conn.cursor()

    # 检查表是否存在
    cursor.execute("SELECT name FROM sqlite_master WHERE type='table' AND name='pets'")
    if not cursor.fetchone():
        print("pets 表不存在，首次启动时会自动创建。")
        conn.close()
        return

    # 获取现有列
    cursor.execute("PRAGMA table_info(pets)")
    columns = [row[1] for row in cursor.fetchall()]
    print(f"现有列: {columns}")

    # 需要添加的新列
    new_columns = [
        ("contract_date", "TEXT"),
        ("band_number", "TEXT"),
        ("birthplace", "TEXT"),
        ("breeder", "TEXT"),
    ]

    # 添加新列
    for col_name, col_type in new_columns:
        if col_name not in columns:
            try:
                cursor.execute(f"ALTER TABLE pets ADD COLUMN {col_name} {col_type}")
                print(f"✅ 添加列: {col_name} ({col_type})")
            except sqlite3.OperationalError as e:
                print(f"⚠️ 添加列 {col_name} 失败: {e}")
        else:
            print(f"⏭️ 列已存在: {col_name}")

    # 更新默认类型从 'cat' 改为 'parrot'
    try:
        cursor.execute("UPDATE pets SET type = 'parrot' WHERE type = 'cat' OR type IS NULL")
        updated = cursor.rowcount
        if updated > 0:
            print(f"✅ 更新 {updated} 条记录的类型为 'parrot'")
    except sqlite3.OperationalError as e:
        print(f"⚠️ 更新类型失败: {e}")

    conn.commit()
    conn.close()
    print("\n迁移完成！")


def delete_old_data():
    """删除旧的非鹦鹉数据"""
    if not DB_PATH.exists():
        print("数据库文件不存在。")
        return

    conn = sqlite3.connect(str(DB_PATH))
    cursor = conn.cursor()

    # 删除非鹦鹉类型的宠物及相关数据
    cursor.execute("SELECT id, name, type FROM pets WHERE type != 'parrot'")
    old_pets = cursor.fetchall()

    if not old_pets:
        print("没有旧数据需要删除。")
        conn.close()
        return

    print(f"找到 {len(old_pets)} 个非鹦鹉宠物:")
    for pet_id, name, pet_type in old_pets:
        print(f"  - {name} ({pet_type})")

    confirm = input("\n确定要删除这些宠物及其所有数据吗? (y/N): ")
    if confirm.lower() != 'y':
        print("取消删除。")
        conn.close()
        return

    for pet_id, name, pet_type in old_pets:
        # 删除相关数据
        tables = ['weights', 'expenses', 'events', 'photos']
        for table in tables:
            try:
                cursor.execute(f"DELETE FROM {table} WHERE pet_id = ?", (pet_id,))
                deleted = cursor.rowcount
                if deleted > 0:
                    print(f"  删除 {table}: {deleted} 条")
            except sqlite3.OperationalError:
                pass

        # 删除宠物
        cursor.execute("DELETE FROM pets WHERE id = ?", (pet_id,))
        print(f"✅ 删除宠物: {name}")

    conn.commit()
    conn.close()
    print("\n删除完成！")


if __name__ == "__main__":
    import sys
    if len(sys.argv) > 1 and sys.argv[1] == "--delete-old":
        delete_old_data()
    else:
        migrate()
