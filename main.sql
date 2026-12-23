DROP EVENT TRIGGER IF EXISTS trg_ddl_audit;
DROP VIEW IF EXISTS vw_run_performance CASCADE;
DROP VIEW IF EXISTS vw_asset_activity CASCADE;
DROP TABLE IF EXISTS trade_audit_log CASCADE;
DROP TABLE IF EXISTS trades CASCADE;
DROP TABLE IF EXISTS backtest_runs CASCADE;
DROP TABLE IF EXISTS strategies CASCADE;
DROP TABLE IF EXISTS assets CASCADE;

CREATE TABLE assets (
    asset_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ticker VARCHAR(20) NOT NULL UNIQUE,
    asset_name VARCHAR(100) NOT NULL,
    asset_class VARCHAR(30) NOT NULL
);

CREATE TABLE strategies (
    strategy_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    strategy_name VARCHAR(50) NOT NULL UNIQUE,
    description TEXT,
    model_type VARCHAR(50) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE backtest_runs (
    run_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    strategy_id INT NOT NULL REFERENCES strategies(strategy_id) ON DELETE CASCADE,
    start_date DATE NOT NULL CHECK (end_date >= start_date),
    end_date DATE NOT NULL CHECK (end_date >= start_date),
    initial_capital NUMERIC(14, 2) NOT NULL CHECK (initial_capital > 0),
    hyperparameters JSONB NOT NULL DEFAULT '{}'::jsonb,
    executed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE trades (
    trade_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    run_id INT NOT NULL REFERENCES backtest_runs(run_id) ON DELETE CASCADE,
    asset_id INT NOT NULL REFERENCES assets(asset_id),
    side VARCHAR(4) NOT NULL CHECK (side IN ('BUY', 'SELL')),
    quantity NUMERIC(16, 6) NOT NULL CHECK (quantity > 0),
    execution_price NUMERIC(14, 4) NOT NULL CHECK (execution_price > 0),
    fee NUMERIC(10, 4) NOT NULL CHECK (fee >= 0),
    executed_at TIMESTAMPTZ NOT NULL
);

CREATE TABLE trade_audit_log (
    audit_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    trade_id INT NOT NULL,
    run_id INT NOT NULL,
    action_type VARCHAR(10) NOT NULL,
    logged_price NUMERIC(14, 4) NOT NULL,
    logged_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Inserts
INSERT INTO assets (ticker, asset_name, asset_class)
VALUES
    ('BTC-USD', 'Bitcoin', 'CRYPTO'),
    ('AAPL', 'Apple Inc.', 'EQUITY'),
    ('SPY', 'SPDR S&P 500 ETF', 'ETF'),
    ('ETH-USD', 'Ethereum', 'CRYPTO'),
    ('NVDA', 'NVIDIA Corporation', 'EQUITY'),
    ('QQQ', 'Invesco QQQ Trust', 'ETF'),
    ('GLD', 'SPDR Gold Shares', 'COMMODITY')
RETURNING *;

INSERT INTO strategies (strategy_name, description, model_type)
VALUES
    ('SMA_CROSSOVER', '50/200-day simple moving average crossover baseline', 'RULE_BASED'),
    ('XGB_ALPHA_V1', 'Gradient boosted tree predicting 4-hour return direction', 'XGBOOST'),
    ('RSI_MEAN_REVERSION', 'Buys oversold RSI < 30 and exits at RSI > 70', 'RULE_BASED'),
    ('LSTM_SEQ_V2', 'Recurrent neural network forecasting 1-day volatility breakouts', 'LSTM')
RETURNING *;

INSERT INTO backtest_runs (strategy_id, start_date, end_date, initial_capital, hyperparameters)
VALUES
    (1, '2026-01-01', '2026-06-30', 10000.00, '{"fast_window": 50, "slow_window": 200}'::jsonb),
    (2, '2026-01-01', '2026-06-30', 10000.00, '{"n_estimators": 100, "max_depth": 4, "learning_rate": 0.05}'::jsonb),
    (2, '2026-01-01', '2026-06-30', 10000.00, '{"n_estimators": 500, "max_depth": 4, "learning_rate": 0.05}'::jsonb),
    (3, '2026-01-01', '2026-06-30', 15000.00, '{"rsi_period": 14, "oversold": 30, "overbought": 70}'::jsonb),
    (4, '2026-01-01', '2026-06-30', 25000.00, '{"layers": 2, "hidden_units": 64, "dropout": 0.2}'::jsonb),
    (4, '2026-03-01', '2026-06-30', 25000.00, '{"layers": 3, "hidden_units": 128, "dropout": 0.1}'::jsonb)
RETURNING *;

INSERT INTO trades (run_id, asset_id, side, quantity, execution_price, fee, executed_at)
VALUES
    -- Initial Runs (1-3)
    (1, 2, 'BUY',  20,   180.00,   1.00, '2026-02-01 10:00:00+00'),
    (1, 2, 'SELL', 20,   192.00,   1.00, '2026-03-01 12:30:00+00'),
    (2, 1, 'BUY',  0.10, 60000.00, 12.50, '2026-04-01 01:32:00+00'),
    (2, 1, 'SELL', 0.10, 68500.00, 12.50, '2026-04-25 05:23:00+00'),
    (2, 3, 'BUY',  5,    728.32,   25.00, '2026-04-26 12:00:00+00'),
    (2, 3, 'SELL', 5,    729.00,   25.00, '2026-04-30 04:00:00+00'),
    (1, 3, 'BUY',  26,   728.32,   9.45, '2026-05-02 09:00:00+00'),
    (1, 3, 'SELL', 26,   734.00,   9.45, '2026-05-10 01:00:00+00'),
    (3, 1, 'BUY',  50,   59672.14, 0.35, '2026-06-10 05:00:00+00'),
    (3, 1, 'SELL', 50,   60000.00, 0.35, '2026-06-28 14:43:00+00'),

    -- Additional Run 3 Trades
    (3, 2, 'BUY',  15,   185.00,   5.00, '2026-02-05 10:15:00+00'),
    (3, 2, 'SELL', 15,   184.20,   5.00, '2026-02-06 14:20:00+00'),
    (3, 5, 'BUY',  10,   120.00,   4.50, '2026-02-12 09:45:00+00'),
    (3, 5, 'SELL', 10,   121.10,   4.50, '2026-02-14 15:50:00+00'),
    (3, 4, 'BUY',  1.50, 3100.00,  15.00, '2026-03-03 11:00:00+00'),
    (3, 4, 'SELL', 1.50, 3080.00,  15.00, '2026-03-05 16:10:00+00'),

    -- Run 4 (RSI Mean Reversion)
    (4, 6, 'BUY',  20,   440.00,   2.00, '2026-01-15 10:30:00+00'),
    (4, 6, 'SELL', 20,   458.50,   2.00, '2026-02-02 15:00:00+00'),
    (4, 7, 'BUY',  30,   215.00,   1.50, '2026-02-18 11:20:00+00'),
    (4, 7, 'SELL', 30,   224.00,   1.50, '2026-03-10 14:40:00+00'),
    (4, 2, 'BUY',  25,   178.00,   1.25, '2026-03-22 09:35:00+00'),
    (4, 2, 'SELL', 25,   189.40,   1.25, '2026-04-12 15:55:00+00'),
    (4, 3, 'BUY',  15,   510.00,   1.50, '2026-04-20 10:05:00+00'),
    (4, 3, 'SELL', 15,   526.00,   1.50, '2026-05-14 14:15:00+00'),

    -- Run 5 (LSTM V2 - Conservative)
    (5, 1, 'BUY',  0.25, 58000.00, 20.00, '2026-01-20 08:00:00+00'),
    (5, 1, 'SELL', 0.25, 64500.00, 20.00, '2026-02-19 18:30:00+00'),
    (5, 4, 'BUY',  4.00, 2950.00,  12.00, '2026-03-01 09:00:00+00'),
    (5, 4, 'SELL', 4.00, 3320.00,  12.00, '2026-03-28 21:15:00+00'),
    (5, 5, 'BUY',  50,   118.50,   3.00,  '2026-04-05 13:45:00+00'),
    (5, 5, 'SELL', 50,   134.00,   3.00,  '2026-05-01 19:50:00+00'),
    (5, 6, 'BUY',  30,   452.00,   2.50,  '2026-05-12 14:10:00+00'),
    (5, 6, 'SELL', 30,   471.20,   2.50,  '2026-06-08 19:30:00+00'),

    -- Run 6 (LSTM V2 - Aggressive)
    (6, 5, 'BUY',  80,   125.00,   4.00,  '2026-03-12 14:00:00+00'),
    (6, 5, 'SELL', 80,   138.75,   4.00,  '2026-04-02 19:45:00+00'),
    (6, 1, 'BUY',  0.30, 62000.00, 25.00, '2026-04-10 04:20:00+00'),
    (6, 1, 'SELL', 0.30, 69200.00, 25.00, '2026-05-05 16:40:00+00'),
    (6, 4, 'BUY',  5.00, 3150.00,  15.00, '2026-05-15 11:10:00+00'),
    (6, 4, 'SELL', 5.00, 3410.00,  15.00, '2026-06-12 17:05:00+00'),
    (6, 7, 'BUY',  40,   222.00,   2.00,  '2026-06-15 13:30:00+00'),
    (6, 7, 'SELL', 40,   229.50,   2.00,  '2026-06-25 19:00:00+00')
RETURNING *;

-- Triggers
CREATE OR REPLACE FUNCTION fn_audit_trade_changes()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO trade_audit_log (trade_id, run_id, action_type, logged_price)
        VALUES (NEW.trade_id, NEW.run_id, 'INSERT', NEW.execution_price);
        RETURN NEW;
    ELSIF TG_OP = 'UPDATE' THEN
        INSERT INTO trade_audit_log (trade_id, run_id, action_type, logged_price)
        VALUES (NEW.trade_id, NEW.run_id, 'UPDATE', NEW.execution_price);
        RETURN NEW;
    END IF;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_audit_trades
AFTER INSERT OR UPDATE ON trades
FOR EACH ROW
EXECUTE FUNCTION fn_audit_trade_changes();

CREATE OR REPLACE FUNCTION fn_log_ddl_event()
RETURNS event_trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE NOTICE 'DDL Event Executed: % on command %', tg_event, tg_tag;
END;
$$;

CREATE EVENT TRIGGER trg_ddl_audit
ON ddl_command_end
EXECUTE FUNCTION fn_log_ddl_event();

-- Functions 
CREATE OR REPLACE FUNCTION fn_calculate_run_net_pnl(p_run_id INT)
RETURNS NUMERIC(14, 2)
LANGUAGE plpgsql
AS $$
DECLARE
    v_net_pnl NUMERIC(14, 2);
BEGIN
    SELECT COALESCE(
        SUM(
            CASE 
                WHEN side = 'SELL' THEN (quantity * execution_price) - fee
                ELSE -(quantity * execution_price) - fee
            END
        ), 0.00
    )
    INTO v_net_pnl
    FROM trades
    WHERE run_id = p_run_id;

    RETURN v_net_pnl;
END;
$$;

CREATE OR REPLACE FUNCTION fn_get_strategy_trades(p_strategy_name VARCHAR)
RETURNS TABLE (
    trade_id INT,
    run_id INT,
    ticker VARCHAR,
    side VARCHAR,
    quantity NUMERIC,
    execution_price NUMERIC,
    fee NUMERIC,
    executed_at TIMESTAMPTZ
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT 
        t.trade_id,
        t.run_id,
        a.ticker,
        t.side,
        t.quantity,
        t.execution_price,
        t.fee,
        t.executed_at
    FROM trades t
    JOIN backtest_runs r ON t.run_id = r.run_id
    JOIN strategies s ON r.strategy_id = s.strategy_id
    JOIN assets a ON t.asset_id = a.asset_id
    WHERE s.strategy_name = p_strategy_name
    ORDER BY t.executed_at;
END;
$$;

-- Two views
CREATE OR REPLACE VIEW vw_run_performance AS
SELECT 
    r.run_id,
    s.strategy_name,
    s.model_type,
    r.initial_capital,
    COUNT(t.trade_id) AS total_trades,
    COALESCE(SUM(t.fee), 0.00) AS total_fees,
    fn_calculate_run_net_pnl(r.run_id) AS net_pnl,
    ROUND((fn_calculate_run_net_pnl(r.run_id) / r.initial_capital) * 100, 2) AS roi_pct
FROM backtest_runs r
JOIN strategies s ON r.strategy_id = s.strategy_id
LEFT JOIN trades t ON r.run_id = t.run_id
GROUP BY r.run_id, s.strategy_name, s.model_type, r.initial_capital
ORDER BY net_pnl DESC;

CREATE OR REPLACE VIEW vw_asset_activity AS
SELECT 
    a.asset_id,
    a.ticker,
    a.asset_name,
    a.asset_class,
    COUNT(t.trade_id) AS execution_count,
    COALESCE(SUM(t.quantity * t.execution_price), 0.00) AS gross_notional_volume,
    COALESCE(SUM(t.fee), 0.00) AS total_fees_paid
FROM assets a
LEFT JOIN trades t ON a.asset_id = t.asset_id
GROUP BY a.asset_id, a.ticker, a.asset_name, a.asset_class
ORDER BY gross_notional_volume DESC;

-- Stored Procedures
CREATE OR REPLACE PROCEDURE sp_log_trade (
    p_run_id INT,
    p_asset_id INT,
    p_side VARCHAR,
    p_quantity NUMERIC,
    p_execution_price NUMERIC,
    p_fee NUMERIC DEFAULT 0
)
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO trades (run_id, asset_id, side, quantity, execution_price, fee, executed_at)
    VALUES (p_run_id, p_asset_id, UPPER(p_side), p_quantity, p_execution_price, p_fee, CURRENT_TIMESTAMP);
END;
$$;

CREATE OR REPLACE PROCEDURE sp_update_run_capital(
    p_run_id INT,
    p_new_capital NUMERIC
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE backtest_runs
    SET initial_capital = p_new_capital
    WHERE run_id = p_run_id;
END;
$$;

CREATE OR REPLACE PROCEDURE sp_delete_trade (
    p_trade_id INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    DELETE FROM trades
    WHERE trade_id = p_trade_id;
END;
$$;

-- CRUD stuff
CALL sp_log_trade (3, 2, 'buy', 10, 195.00, 1.00);
-- CALL sp_update_run_capital (1, 'fifteen thousand'); -- CALL sp_update_run_capital(1, 'fifteen thousand'); This call will result in error. I've commented it out so it doesn't interfere with anything.
CALL sp_delete_trade (6);

-- Joins
SELECT br.run_id, a.ticker, s.strategy_name, br.initial_capital
FROM trades t
JOIN backtest_runs br ON t.run_id = br.run_id
JOIN assets a ON t.asset_id = a.asset_id
JOIN strategies s ON br.strategy_id = s.strategy_id
WHERE a.ticker = 'BTC-USD'
  AND s.strategy_name = 'XGB_ALPHA_V1'
  AND br.initial_capital >= 10000.00;

-- Subquery demo
SELECT run_id, strategy_id, initial_capital
FROM backtest_runs
WHERE initial_capital > (SELECT AVG(initial_capital) FROM backtest_runs);

-- Functions Tets
SELECT 
    r.run_id,
    s.strategy_name,
    r.initial_capital,
    fn_calculate_run_net_pnl(r.run_id) AS net_pnl
FROM backtest_runs r
JOIN strategies s ON r.strategy_id = s.strategy_id
ORDER BY net_pnl DESC;

SELECT * FROM fn_get_strategy_trades('XGB_ALPHA_V1');

-- View tests
SELECT * FROM vw_run_performance;
SELECT * FROM vw_asset_activity;

-- Trigger audit log verifier
SELECT * FROM trade_audit_log ORDER BY audit_id DESC LIMIT 10;

-- Event Trigger
CREATE TEMP TABLE _event_trigger_test (id INT);
DROP TABLE _event_trigger_test;

-- All Records
SELECT 'assets' AS table_name, COUNT(*) AS row_count FROM assets
UNION ALL
SELECT 'strategies', COUNT(*) FROM strategies
UNION ALL
SELECT 'backtest_runs', COUNT(*) FROM backtest_runs
UNION ALL
SELECT 'trades', COUNT(*) FROM trades
UNION ALL
SELECT 'trade_audit_log', COUNT(*) FROM trade_audit_log;

