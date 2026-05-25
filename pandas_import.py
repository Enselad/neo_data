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

CSV_FILE = 'dm_f101_round_f_modified.csv'



def log(msg):
    print(f"[{datetime.now()}] {msg}")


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
            VALUES ('{start_time}', '{datetime.now()}', 'IMPORT_F101_V2_PANDAS', {status})
        """)
        conn.commit()
        cursor.close()
        conn.close()
    except Exception as e:
        print(f"Ошибка логирования: {e}")


start_time = datetime.now()
log("Импорт данных...")

try:
    conn = psycopg2.connect(**DB_CONFIG)
    cursor = conn.cursor()

    cursor.execute("DROP TABLE IF EXISTS dm.dm_f101_round_f_v2 CASCADE")
    cursor.execute("CREATE TABLE dm.dm_f101_round_f_v2 (LIKE dm.dm_f101_round_f INCLUDING ALL)")
    conn.commit()
    log("Таблица dm.dm_f101_round_f_v2 создана")

    df = pd.read_csv(CSV_FILE, encoding='utf-8-sig', sep=';')

    # ПРЕОБРАЗОВАНИЕ ДАТ
    df['from_date'] = pd.to_datetime(df['from_date'], format='%d.%m.%Y').dt.date
    df['to_date'] = pd.to_datetime(df['to_date'], format='%d.%m.%Y').dt.date

    log(f"Прочитано {len(df)} строк из CSV")

    for _, row in df.iterrows():
        cursor.execute("""
            INSERT INTO dm.dm_f101_round_f_v2 (
                from_date, to_date, chapter, ledger_account, characteristic,
                balance_in_rub, balance_in_val, balance_in_total,
                turn_deb_rub, turn_deb_val, turn_deb_total,
                turn_cre_rub, turn_cre_val, turn_cre_total,
                balance_out_rub, balance_out_val, balance_out_total
            ) VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
        """, tuple(row))

    conn.commit()
    cursor.close()
    conn.close()

    log(f"Импортировано {len(df)} строк в dm.dm_f101_round_f_v2")
    log_to_db(start_time, True)

    conn = psycopg2.connect(**DB_CONFIG)
    cursor = conn.cursor()
    cursor.execute("SELECT COUNT(*) FROM dm.dm_f101_round_f_v2")
    count = cursor.fetchone()[0]
    cursor.close()
    conn.close()
    log(f"Проверка: в таблице {count} строк")

except Exception as e:
    log(f"Ошибка: {e}")
    log_to_db(start_time, False)