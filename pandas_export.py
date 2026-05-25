import pandas as pd
import psycopg2
from datetime import datetime

DB_CONFIG = {
    'host': 'localhost',
    'port': 5433,
    'database': 'airflow',
    'user': 'airflow',
    'password': 'airflow'
}

CSV_FILE = 'dm_f101_round_f.csv'


def log_to_db(start_time, success):
    try:
        conn = psycopg2.connect(**DB_CONFIG)
        cursor = conn.cursor()
        if success:
            status = 'true'
        else:
            status = 'false'
        cursor.execute(f"""
            INSERT INTO logs.logs_info (start_time, end_time, table_name, is_complete)
            VALUES ('{start_time}', '{datetime.now()}', 'EXPORT_F101_PANDAS', {status})
        """)
        conn.commit()
        cursor.close()
        conn.close()
    except Exception as e:
        print(f"Ошибка логирования: {e}")


start_time = datetime.now()
print(f"[{start_time}] Экспорт данных...")

try:
    conn = psycopg2.connect(**DB_CONFIG)
    df = pd.read_sql("SELECT * FROM dm.dm_f101_round_f ORDER BY from_date, chapter, ledger_account, characteristic",
                     conn)
    conn.close()

    print(f"Прочитано {len(df)} строк")
    df.to_csv(CSV_FILE, index=False, encoding='utf-8-sig', sep=';')
    print(f"Экспорт завершён в {CSV_FILE}")

    print("Первые 3 строки:")
    print(df.head(3).to_string())

    log_to_db(start_time, True)

except Exception as e:
    print(f"Ошибка: {e}")
    log_to_db(start_time, False)