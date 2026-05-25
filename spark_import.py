from pyspark.sql import SparkSession
from datetime import datetime

JAR_PATH = "file:///E:/airflow-project/jars/postgresql-42.7.11.jar"
JDBC_URL = "jdbc:postgresql://localhost:5433/airflow"
CSV_IMPORT_PATH = "file:///E:/Pycharm_projects/PythonProject/dm_f101_round_f_modified.csv"

DB_PROPERTIES = {
    "user": "airflow",
    "password": "airflow",
    "driver": "org.postgresql.Driver"
}

def log_to_db(start_time, success):
    try:
        spark = SparkSession.builder.getOrCreate()
        if success:
            status = 'true'
        else:
            status = 'false'
        spark.sql(f"""
            INSERT INTO logs.logs_info (start_time, end_time, table_name, is_complete)
            VALUES (
                to_timestamp('{start_time}'),
                to_timestamp('{datetime.now()}'),
                'IMPORT_F101_V2',
                {status}
            )
        """)
    except Exception as e:
        print(f"Ошибка логирования: {e}")

spark = SparkSession.builder \
    .appName('Form101_Import') \
    .config('spark.jars', JAR_PATH) \
    .getOrCreate()

start_time = datetime.now()

try:
    df = spark.read.option("header", "true").option("delimiter", ";").csv(CSV_IMPORT_PATH)
    row_count = df.count()
    print(f"прочитано {row_count} строк из CSV")

    df.write.mode("overwrite") \
        .jdbc(url=JDBC_URL, table="dm.dm_f101_round_f_v2", properties=DB_PROPERTIES)
    print("Данные импортированы в dm.dm_f101_round_f_v2")
    log_to_db(start_time, True)

except Exception as e:
    print(e)
    log_to_db(start_time, False)
    spark.stop()
    exit(1)

try:
    df_check = spark.read.jdbc(url=JDBC_URL, table="dm.dm_f101_round_f_v2", properties=DB_PROPERTIES)
    print("Проверка импорта")
    df_check.show(3)
except Exception as e:
    print(e)

spark.stop()