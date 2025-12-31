-- Anomaly detection model
-- Detects abnormal battery failure patterns
-- Created: Dec 2024

-- Use ML_MODELS schema
USE SCHEMA HACKATHON_DB.ML_MODELS;

-- Step 1: Create anomaly detection model
-- Train on 95% of historical data

CREATE OR REPLACE SNOWFLAKE.ML.ANOMALY_DETECTION battery_anomaly_model(
    INPUT_DATA => SYSTEM$QUERY_REFERENCE('
        SELECT * FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES
        WHERE EVENT_DATE <= (
            SELECT DATEADD(day, -CAST(DATEDIFF(day, MIN(EVENT_DATE), MAX(EVENT_DATE)) * 0.05 AS INT), MAX(EVENT_DATE))
            FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES
        )
    '),
    TIMESTAMP_COLNAME => 'EVENT_DATE',
    TARGET_COLNAME => 'DTC_COUNT',
    LABEL_COLNAME => ''
);

-- Step 2: Detect anomalies on recent data

-- Detect anomalies in the most recent data (not used in training)
CALL battery_anomaly_model!DETECT_ANOMALIES(
    INPUT_DATA => SYSTEM$QUERY_REFERENCE('
        SELECT * FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES
        WHERE EVENT_DATE > (
            SELECT DATEADD(day, -CAST(DATEDIFF(day, MIN(EVENT_DATE), MAX(EVENT_DATE)) * 0.05 AS INT), MAX(EVENT_DATE))
            FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES
        )
    '),
    TIMESTAMP_COLNAME => 'EVENT_DATE',
    TARGET_COLNAME => 'DTC_COUNT',
    CONFIG_OBJECT => {'prediction_interval': 0.95}
);

-- Step 3: View anomaly detection results

-- Query the results to see detected anomalies
-- Note: result columns are SERIES, TS, Y, FORECAST, LOWER_BOUND, UPPER_BOUND, IS_ANOMALY, PERCENTILE, DISTANCE
SELECT 
    TS AS EVENT_DATE,
    Y AS ACTUAL_VALUE,
    FORECAST,
    LOWER_BOUND,
    UPPER_BOUND,
    IS_ANOMALY,
    PERCENTILE,
    DISTANCE
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
WHERE IS_ANOMALY = TRUE
ORDER BY TS DESC
LIMIT 10;

-- Verification queries

-- Show created models
SHOW SNOWFLAKE.ML.ANOMALY_DETECTION IN SCHEMA HACKATHON_DB.ML_MODELS;

-- Get model details (use SHOW for ML models, DESCRIBE doesn't work)
-- DESCRIBE SNOWFLAKE.ML.ANOMALY_DETECTION battery_anomaly_model;
