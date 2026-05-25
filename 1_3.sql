CREATE TABLE IF NOT EXISTS DM.DM_F101_ROUND_F (
    FROM_DATE DATE NOT NULL,
    TO_DATE DATE NOT NULL,
    CHAPTER CHAR(1) NOT NULL,
    LEDGER_ACCOUNT CHAR(5) NOT NULL,
    CHARACTERISTIC CHAR(1) NOT NULL,
    BALANCE_IN_RUB NUMERIC(23,8),
    BALANCE_IN_VAL NUMERIC(23,8),
    BALANCE_IN_TOTAL NUMERIC(23,8),
    TURN_DEB_RUB NUMERIC(23,8),
    TURN_DEB_VAL NUMERIC(23,8),
    TURN_DEB_TOTAL NUMERIC(23,8),
    TURN_CRE_RUB NUMERIC(23,8),
    TURN_CRE_VAL NUMERIC(23,8),
    TURN_CRE_TOTAL NUMERIC(23,8),
    BALANCE_OUT_RUB NUMERIC(23,8),
    BALANCE_OUT_VAL NUMERIC(23,8),
    BALANCE_OUT_TOTAL NUMERIC(23,8),
    PRIMARY KEY (FROM_DATE, TO_DATE, CHAPTER, LEDGER_ACCOUNT, CHARACTERISTIC)
);


CREATE OR REPLACE PROCEDURE DM.FILL_F101_ROUND_F(i_OnDate DATE)
LANGUAGE plpgsql
AS $$
DECLARE
    v_start_date DATE;
    v_end_date DATE;
    v_start_time TIMESTAMP;
    v_log_id INTEGER;
BEGIN
    v_start_time := NOW();
    v_start_date := DATE_TRUNC('month', i_OnDate - INTERVAL '1 month')::DATE;
    v_end_date := DATE_TRUNC('month', i_OnDate)::DATE - 1;

    INSERT INTO LOGS.logs_info (start_time, table_name, is_complete)
    VALUES (v_start_time, 'DM_F101_ROUND_F', false)
    RETURNING log_id INTO v_log_id;

    DELETE FROM DM.DM_F101_ROUND_F WHERE FROM_DATE = v_start_date AND TO_DATE = v_end_date;

    INSERT INTO DM.DM_F101_ROUND_F (
        FROM_DATE,
        TO_DATE,
        CHAPTER,
        LEDGER_ACCOUNT,
        CHARACTERISTIC,
        BALANCE_IN_RUB,
        BALANCE_IN_VAL,
        BALANCE_IN_TOTAL,
        TURN_DEB_RUB,
        TURN_DEB_VAL,
        TURN_DEB_TOTAL,
        TURN_CRE_RUB,
        TURN_CRE_VAL,
        TURN_CRE_TOTAL,
        BALANCE_OUT_RUB,
        BALANCE_OUT_VAL,
        BALANCE_OUT_TOTAL
    )
    SELECT
        v_start_date,
        v_end_date,
        la.chapter,
        LEFT(ad.account_number, 5) AS ledger_account,
        ad.char_type AS characteristic,

        COALESCE(SUM(CASE WHEN ad.currency_code IN ('810', '643') THEN ab.balance_out_rub ELSE 0 END), 0) AS balance_in_rub,
        COALESCE(SUM(CASE WHEN ad.currency_code NOT IN ('810', '643') THEN ab.balance_out_rub ELSE 0 END), 0) AS balance_in_val,
        COALESCE(SUM(ab.balance_out_rub), 0) AS balance_in_total,

        COALESCE(SUM(CASE WHEN ad.currency_code IN ('810', '643') THEN at.debet_amount_rub ELSE 0 END), 0) AS turn_deb_rub,
        COALESCE(SUM(CASE WHEN ad.currency_code NOT IN ('810', '643') THEN at.debet_amount_rub ELSE 0 END), 0) AS turn_deb_val,
        COALESCE(SUM(at.debet_amount_rub), 0) AS turn_deb_total,

        COALESCE(SUM(CASE WHEN ad.currency_code IN ('810', '643') THEN at.credit_amount_rub ELSE 0 END), 0) AS turn_cre_rub,
        COALESCE(SUM(CASE WHEN ad.currency_code NOT IN ('810', '643') THEN at.credit_amount_rub ELSE 0 END), 0) AS turn_cre_val,
        COALESCE(SUM(at.credit_amount_rub), 0) AS turn_cre_total,

        COALESCE(SUM(CASE WHEN ad.currency_code IN ('810', '643') THEN ab_out.balance_out_rub ELSE 0 END), 0) AS balance_out_rub,
        COALESCE(SUM(CASE WHEN ad.currency_code NOT IN ('810', '643') THEN ab_out.balance_out_rub ELSE 0 END), 0) AS balance_out_val,
        COALESCE(SUM(ab_out.balance_out_rub), 0) AS balance_out_total

    FROM DS.MD_ACCOUNT_D AS ad

    LEFT JOIN DS.MD_LEDGER_ACCOUNT_S AS la
        ON la.ledger_account = LEFT(ad.account_number, 5)::INTEGER
        AND v_start_date BETWEEN la.start_date AND COALESCE(la.end_date, '2999-12-31')

    LEFT JOIN DM.DM_ACCOUNT_BALANCE_F AS ab
        ON ab.account_rk = ad.account_rk
        AND ab.on_date = v_start_date - 1

    LEFT JOIN DM.DM_ACCOUNT_TURNOVER_F AS at
        ON at.account_rk = ad.account_rk
        AND at.on_date BETWEEN v_start_date AND v_end_date

    LEFT JOIN DM.DM_ACCOUNT_BALANCE_F AS ab_out
        ON ab_out.account_rk = ad.account_rk
        AND ab_out.on_date = v_end_date

    WHERE v_start_date BETWEEN ad.data_actual_date AND COALESCE(ad.data_actual_end_date, '2999-12-31')

    GROUP BY la.chapter, LEFT(ad.account_number, 5), ad.char_type;

    UPDATE LOGS.logs_info
    SET end_time = NOW(), is_complete = true
    WHERE log_id = v_log_id;

    RAISE NOTICE 'Форма 101 за период % - % создана', v_start_date, v_end_date;

EXCEPTION WHEN OTHERS THEN
    UPDATE LOGS.logs_info
    SET end_time = NOW(), is_complete = false
    WHERE log_id = v_log_id;
    RAISE;
END;
$$;

