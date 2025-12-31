-- Update ML models to use enhanced feature tables
-- Improves model accuracy with better features
-- Created: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA ML_MODELS;

-- Step 1: Update anomaly detection model

SELECT '🔄 Creating Enhanced Anomaly Detection Model...' AS status;

CREATE OR REPLACE SNOWFLAKE.ML.ANOMALY_DETECTION battery_anomaly_model_enhanced(
    INPUT_DATA => SYSTEM$QUERY_REFERENCE('
        SELECT 
            EVENT_DATE,
            SUPPLIER_ID,
            BATTERY_TYPE_ID,
            DTC_COUNT,
            ROLL7_MEAN,
            ROLL7_STD,
            ROLL30_MEAN,
            ROLL30_STD,
            Z_SCORE_7D,
            Z_SCORE_30D,
            DTC_COUNT_LAG1,
            DTC_COUNT_LAG7,
            DTC_COUNT_CHANGE_1D,
            DTC_COUNT_CHANGE_7D,
            DAY_OF_WEEK,
            MONTH,
            QUARTER,
            IS_WEEKEND,
            AVG_TEMP_F,
            EXTREME_TEMPERATURE,
            HEAVY_SNOW
        FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
        WHERE EVENT_DATE <= (
            SELECT DATEADD(day, -CAST(DATEDIFF(day, MIN(EVENT_DATE), MAX(EVENT_DATE)) * 0.05 AS INT), MAX(EVENT_DATE))
            FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
        )
    '),
    TIMESTAMP_COLNAME => 'EVENT_DATE',
    TARGET_COLNAME => 'DTC_COUNT',
    LABEL_COLNAME => ''
);

SELECT '✅ Enhanced Anomaly Detection Model Created' AS status;

-- Test the enhanced model
SELECT '🧪 Testing Enhanced Anomaly Detection Model...' AS status;

CALL battery_anomaly_model_enhanced!DETECT_ANOMALIES(
    INPUT_DATA => SYSTEM$QUERY_REFERENCE('
        SELECT 
            EVENT_DATE,
            SUPPLIER_ID,
            BATTERY_TYPE_ID,
            DTC_COUNT,
            ROLL7_MEAN,
            ROLL7_STD,
            ROLL30_MEAN,
            ROLL30_STD,
            Z_SCORE_7D,
            Z_SCORE_30D,
            DTC_COUNT_LAG1,
            DTC_COUNT_LAG7,
            DTC_COUNT_CHANGE_1D,
            DTC_COUNT_CHANGE_7D,
            DAY_OF_WEEK,
            MONTH,
            QUARTER,
            IS_WEEKEND,
            AVG_TEMP_F,
            EXTREME_TEMPERATURE,
            HEAVY_SNOW
        FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
        WHERE EVENT_DATE > (
            SELECT DATEADD(day, -CAST(DATEDIFF(day, MIN(EVENT_DATE), MAX(EVENT_DATE)) * 0.05 AS INT), MAX(EVENT_DATE))
            FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
        )
    '),
    TIMESTAMP_COLNAME => 'EVENT_DATE',
    TARGET_COLNAME => 'DTC_COUNT',
    CONFIG_OBJECT => {'prediction_interval': 0.95}
);

-- View enhanced model results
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

SELECT '✅ Enhanced Anomaly Detection Model Tested' AS status;

-- Step 2: Update forecast model

SELECT '🔄 Creating Enhanced Forecast Model...' AS status;

CREATE OR REPLACE SNOWFLAKE.ML.FORECAST battery_forecast_model_enhanced(
    INPUT_DATA => SYSTEM$REFERENCE('TABLE', 'HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES_ENHANCED'),
    SERIES_COLNAME => 'SUPPLIER_ID',
    TIMESTAMP_COLNAME => 'WEEK_START',
    TARGET_COLNAME => 'WEEKLY_DTC_TOTAL',
    CONFIG_OBJECT => {
        'on_error': 'skip'
    }
);

SELECT '✅ Enhanced Forecast Model Created' AS status;

-- Test the enhanced forecast model
SELECT '🧪 Testing Enhanced Forecast Model...' AS status;

CALL battery_forecast_model_enhanced!FORECAST(
    FORECASTING_PERIODS => 4,
    CONFIG_OBJECT => {'prediction_interval': 0.95}
);

-- View enhanced forecast results
SELECT * FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
ORDER BY SUPPLIER_ID, TS
LIMIT 20;

SELECT '✅ Enhanced Forecast Model Tested' AS status;

-- Step 3: Update DTC severity classification model

SELECT '🔄 Creating Enhanced DTC Severity Classifier...' AS status;

CREATE OR REPLACE SNOWFLAKE.ML.CLASSIFICATION dtc_severity_classifier_enhanced(
    INPUT_DATA => SYSTEM$REFERENCE('TABLE', 'HACKATHON_DB.ML_MODELS.DTC_SEVERITY_TRAINING_DATA_ENHANCED'),
    TARGET_COLUMN => 'SEVERITY_LABEL',
    CATEGORICAL_COLUMNS => ARRAY_CONSTRUCT('ERROR_CODE')
);

SELECT '✅ Enhanced DTC Severity Classifier Created' AS status;

-- Test the enhanced classifier
SELECT '🧪 Testing Enhanced DTC Severity Classifier...' AS status;

SELECT 
    error_code,
    description,
    severity_label AS actual_severity,
    dtc_severity_classifier_enhanced!PREDICT(
        OBJECT_CONSTRUCT(
            'ERROR_CODE', error_code,
            'DESCRIPTION', description,
            'DESCRIPTION_LENGTH', description_length,
            'MENTIONS_BATTERY', mentions_battery,
            'MENTIONS_VOLTAGE', mentions_voltage,
            'MENTIONS_TEMPERATURE', mentions_temperature,
            'MENTIONS_SYSTEM', mentions_system,
            'MENTIONS_FAILURE', mentions_failure,
            'MENTIONS_REPLACE', mentions_replace,
            'MENTIONS_MALFUNCTION', mentions_malfunction,
            'TOTAL_OCCURRENCES', total_occurrences,
            'AFFECTED_VEHICLES', affected_vehicles,
            'FREQUENCY_QUARTILE', frequency_quartile,
            'IMPACT_QUARTILE', impact_quartile
        )
    ) AS predicted_severity
FROM HACKATHON_DB.ML_MODELS.DTC_SEVERITY_TRAINING_DATA_ENHANCED
LIMIT 20;

SELECT '✅ Enhanced DTC Severity Classifier Tested' AS status;

-- Step 4: Compare old vs enhanced models

SELECT '📊 Model Comparison Summary' AS status;

-- Show all models
SHOW SNOWFLAKE.ML.ANOMALY_DETECTION IN SCHEMA HACKATHON_DB.ML_MODELS;
SHOW SNOWFLAKE.ML.FORECAST IN SCHEMA HACKATHON_DB.ML_MODELS;
SHOW SNOWFLAKE.ML.CLASSIFICATION IN SCHEMA HACKATHON_DB.ML_MODELS;

-- Step 5: Create procedure to use enhanced models

CREATE OR REPLACE PROCEDURE sp_detect_anomalies_enhanced()
RETURNS STRING
LANGUAGE SQL
AS
$$
BEGIN
    -- Detect anomalies using enhanced model
    CALL battery_anomaly_model_enhanced!DETECT_ANOMALIES(
        INPUT_DATA => SYSTEM$QUERY_REFERENCE('
            SELECT * FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
            WHERE EVENT_DATE >= CURRENT_DATE - 30
        '),
        TIMESTAMP_COLNAME => 'EVENT_DATE',
        TARGET_COLNAME => 'DTC_COUNT',
        CONFIG_OBJECT => {'prediction_interval': 0.95}
    );
    
    -- Log anomalies to alerts table
    INSERT INTO HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG (
        alert_id,
        detected_at,
        anomaly_type,
        supplier_name,
        battery_type_name,
        severity,
        notes
    )
    SELECT 
        UUID_STRING() as alert_id,
        CURRENT_TIMESTAMP() as detected_at,
        'ANOMALY_DETECTED' as anomaly_type,
        d.supplier_name,
        d.battery_type_name,
        'HIGH' as severity,
        CONCAT('Anomaly detected: DTC Count = ', a.Y, ', Expected = ', a.FORECAST) as notes
    FROM TABLE(RESULT_SCAN(LAST_QUERY_ID())) a
    JOIN HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED d
        ON a.TS = d.EVENT_DATE
    WHERE a.IS_ANOMALY = TRUE
    LIMIT 100;
    
    RETURN 'SUCCESS: Anomalies detected and logged using enhanced model';
END;
$$;

SELECT '✅ Enhanced Anomaly Detection Procedure Created' AS status;

-- Summary

SELECT '🎉 ML Models Update Complete!' AS status;

SELECT 
    'Enhanced Models Created' AS step,
    '3 models updated to use enhanced feature tables' AS details
UNION ALL
SELECT 
    'Models Available' AS step,
    'battery_anomaly_model_enhanced, battery_forecast_model_enhanced, dtc_severity_classifier_enhanced' AS details
UNION ALL
SELECT 
    'Next Steps' AS step,
    'Test model performance and compare with old models' AS details
UNION ALL
SELECT 
    'Production Cutover' AS step,
    'Once validated, rename enhanced models to production names' AS details;

-- Optional: Production cutover commands (run after validation)

/*
-- Backup old models (rename)
ALTER SNOWFLAKE.ML.ANOMALY_DETECTION battery_anomaly_model RENAME TO battery_anomaly_model_old;
ALTER SNOWFLAKE.ML.FORECAST battery_forecast_model RENAME TO battery_forecast_model_old;
ALTER SNOWFLAKE.ML.CLASSIFICATION dtc_severity_classifier RENAME TO dtc_severity_classifier_old;

-- Promote enhanced models to production
ALTER SNOWFLAKE.ML.ANOMALY_DETECTION battery_anomaly_model_enhanced RENAME TO battery_anomaly_model;
ALTER SNOWFLAKE.ML.FORECAST battery_forecast_model_enhanced RENAME TO battery_forecast_model;
ALTER SNOWFLAKE.ML.CLASSIFICATION dtc_severity_classifier_enhanced RENAME TO dtc_severity_classifier;
*/
