CREATE SCHEMA IF NOT EXISTS DM;

CREATE TABLE DM.DM_ACCOUNT_TURNOVER_F (
    on_date DATE NOT NULL,
    account_rk NUMERIC NOT NULL,
    credit_amount NUMERIC(23,8),
    credit_amount_rub NUMERIC(23,8),
    debet_amount NUMERIC(23,8),
    debet_amount_rub NUMERIC(23,8),
    PRIMARY KEY (on_date, account_rk)
);
CREATE TABLE DM.DM_ACCOUNT_BALANCE_F (
    on_date DATE NOT NULL,
    account_rk NUMERIC NOT NULL,
    balance_out NUMERIC(23,8),
    balance_out_rub NUMERIC(23,8),
    PRIMARY KEY (on_date, account_rk)
);


CREATE OR REPLACE PROCEDURE DS.FILL_ACCOUNT_TURNOVER_F(i_OnDate DATE)
LANGUAGE plpgsql
AS $$
DECLARE
    v_start_time TIMESTAMP;
    v_log_id INTEGER;
    v_row_count INTEGER;
BEGIN
    v_start_time := NOW();

    INSERT INTO LOGS.logs_info (start_time, table_name, is_complete)
    VALUES (v_start_time, 'DM_ACCOUNT_TURNOVER_F', false)
    RETURNING log_id INTO v_log_id;

    DELETE FROM DM.DM_ACCOUNT_TURNOVER_F WHERE on_date = i_OnDate;

    INSERT INTO DM.DM_ACCOUNT_TURNOVER_F (on_date, account_rk, credit_amount, credit_amount_rub, debet_amount, debet_amount_rub)
    SELECT
        i_OnDate,
        COALESCE(c.account_rk, d.account_rk),
        COALESCE(c.credit_amount, 0),
        COALESCE(c.credit_amount_rub, 0),
        COALESCE(d.debet_amount, 0),
        COALESCE(d.debet_amount_rub, 0)
    FROM (
        SELECT
            p.credit_account_rk AS account_rk,
            SUM(p.credit_amount) AS credit_amount,
            SUM(p.credit_amount * COALESCE(r.reduced_cource, 1.0)) AS credit_amount_rub
        FROM DS.FT_POSTING_F p
        LEFT JOIN DS.MD_ACCOUNT_D a ON a.account_rk = p.credit_account_rk
            AND i_OnDate BETWEEN a.data_actual_date AND COALESCE(a.data_actual_end_date, '2999-12-31')
        LEFT JOIN DS.MD_EXCHANGE_RATE_D r ON r.currency_rk = a.currency_rk
            AND i_OnDate BETWEEN r.data_actual_date AND COALESCE(r.data_actual_end_date, '2999-12-31')
        WHERE p.oper_date = i_OnDate
        GROUP BY p.credit_account_rk
    ) c
    FULL JOIN (
        SELECT
            p.debet_account_rk AS account_rk,
            SUM(p.debet_amount) AS debet_amount,
            SUM(p.debet_amount * COALESCE(r.reduced_cource, 1.0)) AS debet_amount_rub
        FROM DS.FT_POSTING_F p
        LEFT JOIN DS.MD_ACCOUNT_D a ON a.account_rk = p.debet_account_rk
            AND i_OnDate BETWEEN a.data_actual_date AND COALESCE(a.data_actual_end_date, '2999-12-31')
        LEFT JOIN DS.MD_EXCHANGE_RATE_D r ON r.currency_rk = a.currency_rk
            AND i_OnDate BETWEEN r.data_actual_date AND COALESCE(r.data_actual_end_date, '2999-12-31')
        WHERE p.oper_date = i_OnDate
        GROUP BY p.debet_account_rk
    ) d ON c.account_rk = d.account_rk;

    GET DIAGNOSTICS v_row_count = ROW_COUNT;

    UPDATE LOGS.logs_info
    SET end_time = NOW(), is_complete = true, rows_processed = v_row_count
    WHERE log_id = v_log_id;

    RAISE NOTICE 'Витрина оборотов за % заполнена, строк: %', i_OnDate, v_row_count;

EXCEPTION WHEN OTHERS THEN
    UPDATE LOGS.logs_info
    SET end_time = NOW(), is_complete = false, error_message = SQLERRM
    WHERE log_id = v_log_id;
    RAISE;
END;
$$;

create or replace procedure ds.fill_account_balance_f_from_ft_balance_f()
language plpgsql
as $$
begin
	insert into DM.DM_ACCOUNT_BALANCE_F(on_date, account_rk, balance_out, balance_out_rub)
	select
		b.on_date,
		b.account_rk,
		b.balance_out,
		b.balance_out * coalesce(reduced_cource, 1.0)
		from ds.ft_balance_f b
		left join ds.MD_ACCOUNT_D a ON a.account_rk = b.account_rk
		AND '2017-12-31' BETWEEN a.data_actual_date AND COALESCE(a.data_actual_end_date, '2999-12-31')
    LEFT JOIN DS.MD_EXCHANGE_RATE_D r ON r.currency_rk = a.currency_rk
        AND '2017-12-31' BETWEEN r.data_actual_date AND COALESCE(r.data_actual_end_date, '2999-12-31')
    WHERE b.on_date = '2017-12-31';
	raise notice 'Данные из ft_balance_f заполнены';
end;
$$;

SELECT * FROM DM.DM_ACCOUNT_BALANCE_F WHERE on_date = '2017-12-31';

CREATE OR REPLACE PROCEDURE DS.FILL_ACCOUNT_BALANCE_F(i_OnDate DATE)
LANGUAGE plpgsql
AS $$
DECLARE
    v_prev_date DATE;
    v_start_time TIMESTAMP;
    v_log_id INTEGER;
BEGIN
    v_start_time := NOW();
    v_prev_date := i_OnDate - 1;

    INSERT INTO LOGS.logs_info (start_time, table_name, is_complete)
    VALUES (v_start_time, 'DM_ACCOUNT_BALANCE_F', false)
    RETURNING log_id INTO v_log_id;

    DELETE FROM DM.DM_ACCOUNT_BALANCE_F WHERE on_date = i_OnDate;

    INSERT INTO DM.DM_ACCOUNT_BALANCE_F (on_date, account_rk, balance_out, balance_out_rub)
    SELECT
        i_OnDate,
        a.account_rk,
        CASE
            WHEN a.char_type = 'А' THEN
                COALESCE(prev.balance_out, 0) + COALESCE(turn.debet_amount, 0) - COALESCE(turn.credit_amount, 0)
            WHEN a.char_type = 'П' THEN
                COALESCE(prev.balance_out, 0) - COALESCE(turn.debet_amount, 0) + COALESCE(turn.credit_amount, 0)
            ELSE 0
        END,
        CASE
            WHEN a.char_type = 'А' THEN
                COALESCE(prev.balance_out_rub, 0) + COALESCE(turn.debet_amount_rub, 0) - COALESCE(turn.credit_amount_rub, 0)
            WHEN a.char_type = 'П' THEN
                COALESCE(prev.balance_out_rub, 0) - COALESCE(turn.debet_amount_rub, 0) + COALESCE(turn.credit_amount_rub, 0)
            ELSE 0
        END
    FROM DS.MD_ACCOUNT_D a
    LEFT JOIN DM.DM_ACCOUNT_BALANCE_F prev ON prev.account_rk = a.account_rk AND prev.on_date = v_prev_date
    LEFT JOIN DM.DM_ACCOUNT_TURNOVER_F turn ON turn.account_rk = a.account_rk AND turn.on_date = i_OnDate
    WHERE i_OnDate BETWEEN a.data_actual_date AND COALESCE(a.data_actual_end_date, '2999-12-31');

    GET DIAGNOSTICS v_row_count = ROW_COUNT;

    UPDATE LOGS.logs_info
    SET end_time = NOW(), is_complete = true, rows_processed = v_row_count
    WHERE log_id = v_log_id;

    RAISE NOTICE 'Витрина остатков за % заполнена, строк: %', i_OnDate, v_row_count;

EXCEPTION WHEN OTHERS THEN
    UPDATE LOGS.logs_info
    SET end_time = NOW(), is_complete = false
    WHERE log_id = v_log_id;
    RAISE;
END;
$$;


CALL DS.FILL_ACCOUNT_BALANCE_F('2018-01-15');
SELECT * FROM DM.DM_ACCOUNT_BALANCE_F WHERE on_date = '2018-01-15' LIMIT 10;

do $$
declare
	d date := '2018-01-01';
begin
	while d <= '2018-01-31'
	loop
		call DS.FILL_ACCOUNT_BALANCE_F(d);
		d := d + 1;
	end loop;
end $$;
