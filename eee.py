from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.providers.postgres.hooks.postgres import PostgresHook
from datetime import datetime
import pandas as pd
import time


def convert_date(date_str):
    if pd.isna(date_str):
        return None
    date_str = str(date_str).strip()
    formats = ['%d.%m.%Y', '%Y-%m-%d', '%d-%m-%Y', '%d/%m/%Y']
    for fmt in formats:
        try:
            return datetime.strptime(date_str, fmt).date()
        except:
            continue
    return date_str


def load_table(table_name, csv_file, pk_columns=None, truncate_first=False, has_pk=False):
    start = datetime.now()

    hook = PostgresHook('hook_conn')
    conn = hook.get_conn()
    cur = conn.cursor()

    cur.execute('insert into logs.logs_info (start_time, table_name, is_complete) values (%s, %s, false)',
                (start, table_name))
    conn.commit()
    time.sleep(5)

    try:
        if truncate_first:
            cur.execute(f'truncate table ds.{table_name}')

        encodings = ['utf-8', 'cp1251', 'latin1', 'windows-1251']
        df = None
        for enc in encodings:
            try:
                df = pd.read_csv(f"/data/{csv_file}", sep=';', encoding=enc)
                print(f"{table_name}:  {enc}")
                break
            except UnicodeDecodeError:
                continue

        if df is None:
            raise Exception(f"Не удалось прочитать  {csv_file} ")

        for col in df.columns:
            if 'date' in col.lower():
                df[col] = df[col].apply(convert_date)

        for _, row in df.iterrows():
            columns = ', '.join(df.columns)
            placeholders = ', '.join(['%s'] * len(df.columns))
            sql = f"insert into ds.{table_name} ({columns}) values ({placeholders})"

            if has_pk and pk_columns:
                sql += f" on conflict ({pk_columns}) do update set "
                update_cols = [c for c in df.columns if c not in pk_columns.split(',')]
                sql += ', '.join([f"{c} = EXCLUDED.{c}" for c in update_cols])

            row_values = []
            for val in row:
                if table_name == 'md_currency_d' and isinstance(val, str):
                    val = val[:3]
                row_values.append(val)

            cur.execute(sql, tuple(row_values))

        cur.execute('update logs.logs_info set end_time = %s, is_complete = true where start_time = %s',
                    (datetime.now(), start))
        conn.commit()
        print(f"{table_name}: {len(df)} rows")

    except Exception as e:
        conn.rollback()
        cur.execute("update logs.logs_info set end_time = %s, is_complete = false where start_time = %s",
                    (datetime.now(), start))
        conn.commit()
        print(f'{table_name}: {e}')
        raise
    finally:
        cur.close()
        conn.close()


default_args = {
    'owner': 'neo',
    'start_date': datetime(2026, 1, 1),
    'retries': 1,
}

with DAG('bank_etl', default_args=default_args, schedule=None, catchup=False) as dag:
    ft_balance_f = PythonOperator(
        task_id='ft_balance_f',
        python_callable=load_table,
        op_kwargs={'table_name': 'ft_balance_f', 'csv_file': 'ft_balance_f.csv',
                   'has_pk': True, 'pk_columns': 'on_date, account_rk'}
    )

    ft_posting_f = PythonOperator(
        task_id='ft_posting_f',
        python_callable=load_table,
        op_kwargs={'table_name': 'ft_posting_f', 'csv_file': 'ft_posting_f.csv',
                   'truncate_first': True}
    )

    md_account_d = PythonOperator(
        task_id='md_account_d',
        python_callable=load_table,
        op_kwargs={'table_name': 'md_account_d', 'csv_file': 'md_account_d.csv',
                   'has_pk': True, 'pk_columns': 'data_actual_date, account_rk'}
    )

    md_currency_d = PythonOperator(
        task_id='md_currency_d',
        python_callable=load_table,
        op_kwargs={'table_name': 'md_currency_d', 'csv_file': 'md_currency_d.csv',
                   'has_pk': True, 'pk_columns': 'currency_rk, data_actual_date'}
    )

    md_exchange_rate_d = PythonOperator(
        task_id='md_exchange_rate_d',
        python_callable=load_table,
        op_kwargs={'table_name': 'md_exchange_rate_d', 'csv_file': 'md_exchange_rate_d.csv',
                   'has_pk': True, 'pk_columns': 'data_actual_date, currency_rk'}
    )

    md_ledger_account_s = PythonOperator(
        task_id='md_ledger_account_s',
        python_callable=load_table,
        op_kwargs={'table_name': 'md_ledger_account_s', 'csv_file': 'md_ledger_account_s.csv',
                   'has_pk': True, 'pk_columns': 'ledger_account, start_date'}
    )

    ft_balance_f >> ft_posting_f >> md_account_d >> md_currency_d \
    >> md_exchange_rate_d >> md_ledger_account_s