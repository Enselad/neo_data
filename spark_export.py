from pyspark.sql import SparkSession
from datetime import datetime

JAR_PATH = "file:///E:/airflow-project/jars/postgresql-42.7.11.jar"
JDBC_URL = "jdbc:postgresql://localhost:5433/airflow"
CSV_EXPORT_PATH = "file:///E:/Pycharm_projects/PythonProject/dm_f101_round_f"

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
                'EXPORT_F101',
                {status}
            )
        """)
    except Exception as e:
        print(f"Ошибка логирования: {e}")

spark = SparkSession.builder \
    .appName('Form101') \
    .config('spark.jars', JAR_PATH) \
    .getOrCreate()

start_time = datetime.now()

try:
    df = spark.read.jdbc(url=JDBC_URL, table="dm.dm_f101_round_f", properties=DB_PROPERTIES)
    row_count = df.count()
    print(f"прочитано {row_count} строк")

    df.write.mode("overwrite") \
        .option("header", "true") \
        .option("delimiter", ";") \
        .csv(CSV_EXPORT_PATH)
    print("Файл экспортирован")
    log_to_db(start_time, True)

except Exception as e:
    print(e)
    log_to_db(start_time, False)
    spark.stop()
    exit(1)

try:
    df_mirr = spark.read.option("header", "true").option("delimiter", ";").csv(CSV_EXPORT_PATH)
    print("Валидация CSV")
    df_mirr.show(3)
except Exception as e:
    print(e)

spark.stop()