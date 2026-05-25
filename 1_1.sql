create schema if not exists DS;
create schema if not exists LOGS;

create table if not exists ft_balance_f (
on_date date not null,
account_rk numeric not null,
currency_rk numeric,
balance_out float,
constraint pk_ft_balance primary key (on_date, account_rk)
)

CREATE TABLE IF NOT EXISTS DS.FT_POSTING_F (
    oper_date DATE NOT NULL,
    credit_account_rk NUMERIC NOT NULL,
    debet_account_rk NUMERIC NOT NULL,
    credit_amount FLOAT,
    debet_amount FLOAT
);
CREATE TABLE IF NOT EXISTS DS.MD_ACCOUNT_D (
    data_actual_date DATE NOT NULL,
    data_actual_end_date DATE NOT NULL,
    account_rk NUMERIC NOT NULL,
    account_number VARCHAR(20) NOT NULL,
    char_type VARCHAR(1) NOT NULL,
    currency_rk NUMERIC NOT NULL,
    currency_code VARCHAR(3) NOT NULL,
    CONSTRAINT pk_md_account PRIMARY KEY (data_actual_date, account_rk)
);

CREATE TABLE IF NOT EXISTS DS.MD_CURRENCY_D (
    currency_rk NUMERIC NOT NULL,
    data_actual_date DATE NOT NULL,
    data_actual_end_date DATE,
    currency_code VARCHAR(3),
    code_iso_char VARCHAR(3),
    CONSTRAINT pk_md_currency PRIMARY KEY (currency_rk, data_actual_date)
);
CREATE TABLE IF NOT EXISTS DS.MD_EXCHANGE_RATE_D (
    data_actual_date DATE NOT NULL,
    data_actual_end_date DATE,
    currency_rk NUMERIC NOT NULL,
    reduced_cource FLOAT,
    code_iso_num VARCHAR(3),
    CONSTRAINT pk_md_exchange PRIMARY KEY (data_actual_date, currency_rk)
);
CREATE TABLE IF NOT EXISTS DS.MD_LEDGER_ACCOUNT_S (
    ledger_account INTEGER NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE,
    chapter CHAR(1),
    chapter_name VARCHAR(16),
    section_number INTEGER,
    section_name VARCHAR(22),
    subsection_name VARCHAR(21),
    ledger1_account INTEGER,
    ledger1_account_name VARCHAR(47),
    ledger_account_name VARCHAR(153),
    characteristic CHAR(1),
    is_resident INTEGER,
    is_reserve INTEGER,
    is_reserved INTEGER,
    is_loan INTEGER,
    is_reserved_assets INTEGER,
    is_overdue INTEGER,
    is_interest INTEGER,
    pair_account VARCHAR(5),
    is_rub_only INTEGER,
    min_term VARCHAR(1),
    min_term_measure VARCHAR(1),
    max_term VARCHAR(1),
    max_term_measure VARCHAR(1),
    ledger_acc_full_name_translit VARCHAR(1),
    is_revaluation VARCHAR(1),
    is_correct VARCHAR(1),
    CONSTRAINT pk_ledger_account PRIMARY KEY (ledger_account, start_date)
);

create table if not exists LOGS.logs_info (
	log_id serial primary key,
	start_time timestamp not null,
	end_time timestamp,
	is_complete boolean default false,
	table_name varchar(30)
