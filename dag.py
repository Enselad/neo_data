from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.operators.dummy import DummyOperator
from airflow.providers.postgres.hooks.postgres import PostgresHook
from datetime import datetime
import pandas


def insert_data(table_name):
    df = pandas.read_csv(f"/files/{table_name}.csv", delimiter=';')
    postgres_hook = PostgresHook('postgres-db')
    engine = postgres_hook.get_sqlalchemy_engine()
    df.to_sql(table_name, con=engine, index=False, if_exists='replace', schema='stage')


default_args = {
    'owner': 'blanche',
    'start_date': datetime(2024, 1, 1),
    'retries': 2
}

with DAG(
        'insert_data',
        default_args=default_args,
        description='Загрузка данных в stage',
        catchup=False,
        schedule=None
) as dag:
    start = DummyOperator(task_id='start')

    ft_balance_f = PythonOperator(
        task_id='ft_balance_f',
        python_callable=insert_data,
        op_kwargs={'table_name': 'ft_balance_f'},
    )

    ft_posting_f = PythonOperator(
        task_id='ft_posting_f',
        python_callable=insert_data,
        op_kwargs={'table_name': 'ft_posting_f'},
    )

    md_account_d = PythonOperator(
        task_id='md_account_d',
        python_callable=insert_data,
        op_kwargs={'table_name': 'md_account_d'},
    )

    md_currency_d = PythonOperator(
        task_id='md_currency_d',
        python_callable=insert_data,
        op_kwargs={'table_name': 'md_currency_d'},
    )

    md_exchange_rate_d = PythonOperator(
        task_id='md_exchange_rate_d',
        python_callable=insert_data,
        op_kwargs={'table_name': 'md_exchange_rate_d'},
    )

    md_ledger_account_s = PythonOperator(
        task_id='md_ledger_account_s',
        python_callable=insert_data,
        op_kwargs={'table_name': 'md_ledger_account_s'},
    )

    end = DummyOperator(task_id='end')

    start >> [ft_balance_f, ft_posting_f, md_account_d, md_currency_d, md_exchange_rate_d, md_ledger_account_s] >> end