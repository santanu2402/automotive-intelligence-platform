-- Forecasting model for failure prediction
-- 30-day forecasts with weather features
-- Created: Dec 2024

-- Use ML_MODELS schema
USE SCHEMA HACKATHON_DB.ML_MODELS;

-- Step 1: Create forecasting model

CREATE OR REPLACE SNOWFLAKE.ML.FORECAST battery_forecast_model(
    INPUT_DATA => SYSTEM$REFERENCE('TABLE', 'HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES'),
    SERIES_COLNAME => 'SUPPLIER_ID',
    TIMESTAMP_COLNAME => 'WEEK_START',
    TARGET_COLNAME => 'WEEKLY_DTC_TOTAL',
    CONFIG_OBJECT => {
        'ON_ERROR': 'SKIP',
        'PREDICTION_INTERVAL': 0.95
    }
);

-- Step 2: Generate 30-day forecasts

-- Call the model to generate forecasts
CALL battery_forecast_model!FORECAST(
    FORECASTING_PERIODS => 4,
    CONFIG_OBJECT => {'prediction_interval': 0.95}
);

-- Step 3: View forecast results

-- Query the forecast results
SELECT * FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
ORDER BY SUPPLIER_ID, TS
LIMIT 20;

-- Verification queries

-- Show created models
SHOW SNOWFLAKE.ML.FORECAST IN SCHEMA HACKATHON_DB.ML_MODELS;

-- Get model details
DESCRIBE SNOWFLAKE.ML.FORECAST battery_forecast_model;
