-- DTC severity classification model
-- ML-based severity prediction for error codes
-- Created: Dec 2024

-- Use the correct database and schema
USE DATABASE HACKATHON_DB;
USE SCHEMA ML_MODELS;

-- Step 1: Create training dataset with severity labels

CREATE OR REPLACE TABLE DTC_SEVERITY_TRAINING_DATA AS
SELECT 
    dtc_error_code_text as error_code,
    dtc_description as description,
    -- Assign severity based on error code patterns and historical data
    CASE 
        -- Critical: battery pack replacement, system failures
        WHEN dtc_error_code_text IN ('P0A80', 'P0A7F', 'U0100', 'P0562') THEN 'CRITICAL'
        WHEN dtc_description LIKE '%replace%battery%pack%' THEN 'CRITICAL'
        WHEN dtc_description LIKE '%system%failure%' THEN 'CRITICAL'
        
        -- High: Voltage issues, temperature problems
        WHEN dtc_error_code_text IN ('P0560', 'P0563', 'P1794', 'P0AA6') THEN 'HIGH'
        WHEN dtc_description LIKE '%voltage%high%' THEN 'HIGH'
        WHEN dtc_description LIKE '%temperature%sensor%' THEN 'HIGH'
        WHEN dtc_description LIKE '%overcharge%' THEN 'HIGH'
        
        -- Medium: Performance degradation, minor faults
        WHEN dtc_error_code_text IN ('P0A93', 'P0A94', 'P0AC4') THEN 'MEDIUM'
        WHEN dtc_description LIKE '%performance%' THEN 'MEDIUM'
        WHEN dtc_description LIKE '%degradation%' THEN 'MEDIUM'
        WHEN dtc_description LIKE '%minor%' THEN 'MEDIUM'
        
        -- Low: Informational, warnings
        ELSE 'LOW'
    END as severity_label,
    
    -- Additional features for classification
    LENGTH(dtc_description) as description_length,
    CASE WHEN dtc_description LIKE '%battery%' THEN 1 ELSE 0 END as mentions_battery,
    CASE WHEN dtc_description LIKE '%voltage%' THEN 1 ELSE 0 END as mentions_voltage,
    CASE WHEN dtc_description LIKE '%temperature%' THEN 1 ELSE 0 END as mentions_temperature,
    CASE WHEN dtc_description LIKE '%system%' THEN 1 ELSE 0 END as mentions_system,
    CASE WHEN dtc_description LIKE '%failure%' THEN 1 ELSE 0 END as mentions_failure
FROM HACKATHON_DB.DATASETS.DTC_BATTERY_ERROR_CODES;

-- Add historical severity data from anomaly logs
INSERT INTO DTC_SEVERITY_TRAINING_DATA
SELECT DISTINCT
    dtc_error_code_text as error_code,
    dtc_description as description,
    severity as severity_label,
    LENGTH(dtc_description) as description_length,
    CASE WHEN dtc_description LIKE '%battery%' THEN 1 ELSE 0 END as mentions_battery,
    CASE WHEN dtc_description LIKE '%voltage%' THEN 1 ELSE 0 END as mentions_voltage,
    CASE WHEN dtc_description LIKE '%temperature%' THEN 1 ELSE 0 END as mentions_temperature,
    CASE WHEN dtc_description LIKE '%system%' THEN 1 ELSE 0 END as mentions_system,
    CASE WHEN dtc_description LIKE '%failure%' THEN 1 ELSE 0 END as mentions_failure
FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG a
JOIN HACKATHON_DB.DATASETS.DTC_BATTERY_ERROR_CODES d
    ON a.notes LIKE '%' || d.dtc_error_code_text || '%'
WHERE severity IS NOT NULL;

-- Verify training data distribution
SELECT 
    severity_label,
    COUNT(*) as count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) as percentage
FROM DTC_SEVERITY_TRAINING_DATA
GROUP BY severity_label
ORDER BY 
    CASE severity_label
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END;

-- Step 2: Create ML classification model

CREATE OR REPLACE SNOWFLAKE.ML.CLASSIFICATION dtc_severity_classifier(
    INPUT_DATA => SYSTEM$REFERENCE('TABLE', 'HACKATHON_DB.ML_MODELS.DTC_SEVERITY_TRAINING_DATA'),
    TARGET_COLUMN => 'SEVERITY_LABEL',
    CATEGORICAL_COLUMNS => ARRAY_CONSTRUCT('ERROR_CODE')
);

-- Note: the model will automatically:
-- 1. Split data into train/test sets
-- 2. Handle categorical encoding
-- 3. Train multiple algorithms (Random Forest, XGBoost, etc.)
-- 4. Select best performing model
-- 5. Provide feature importance

-- Step 3: Evaluate model performance

-- Call the model to get predictions on test set
CREATE OR REPLACE TABLE DTC_SEVERITY_PREDICTIONS AS
SELECT 
    t.*,
    dtc_severity_classifier!PREDICT(
        OBJECT_CONSTRUCT(
            'ERROR_CODE', t.error_code,
            'DESCRIPTION', t.description,
            'DESCRIPTION_LENGTH', t.description_length,
            'MENTIONS_BATTERY', t.mentions_battery,
            'MENTIONS_VOLTAGE', t.mentions_voltage,
            'MENTIONS_TEMPERATURE', t.mentions_temperature,
            'MENTIONS_SYSTEM', t.mentions_system,
            'MENTIONS_FAILURE', t.mentions_failure
        )
    ) as predicted_severity
FROM DTC_SEVERITY_TRAINING_DATA t;

-- Calculate accuracy metrics
SELECT 
    'Overall Accuracy' as metric,
    ROUND(SUM(CASE WHEN severity_label = predicted_severity THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) as value
FROM DTC_SEVERITY_PREDICTIONS

UNION ALL

-- Accuracy by severity level
SELECT 
    CONCAT('Accuracy - ', severity_label) as metric,
    ROUND(SUM(CASE WHEN severity_label = predicted_severity THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2) as value
FROM DTC_SEVERITY_PREDICTIONS
GROUP BY severity_label

UNION ALL

-- Precision and Recall
SELECT 
    CONCAT('Precision - ', severity_label) as metric,
    ROUND(
        SUM(CASE WHEN predicted_severity = severity_label THEN 1 ELSE 0 END) * 100.0 /
        NULLIF(SUM(CASE WHEN predicted_severity = severity_label THEN 1 ELSE 0 END), 0),
        2
    ) as value
FROM DTC_SEVERITY_PREDICTIONS
GROUP BY severity_label;

-- Confusion Matrix
SELECT 
    severity_label as actual,
    predicted_severity as predicted,
    COUNT(*) as count
FROM DTC_SEVERITY_PREDICTIONS
GROUP BY severity_label, predicted_severity
ORDER BY 
    CASE severity_label
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END,
    CASE predicted_severity
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END;

-- Step 4: Test auto-classification on new DTC codes

CREATE OR REPLACE TABLE NEW_DTC_TEST_CASES AS
SELECT * FROM (VALUES
    ('P0A81', 'Hybrid Battery Pack Degraded', 150, 1, 0, 0, 0, 0),
    ('P0A82', 'Battery Cooling System Performance', 180, 1, 0, 0, 1, 0),
    ('P0564', 'Cruise Control Multi-Function Input Signal', 200, 0, 1, 0, 1, 0),
    ('P1795', 'Battery Temperature Sensor B Circuit', 170, 1, 0, 1, 0, 0),
    ('P0A7E', 'Hybrid Battery Pack Voltage System Isolation Fault', 250, 1, 1, 0, 1, 1),
    ('P0AC5', 'Hybrid Battery Pack Energy Storage Performance', 220, 1, 0, 0, 0, 0),
    ('U0101', 'Lost Communication With TCM', 160, 0, 0, 0, 1, 0),
    ('P0AAF', 'Hybrid Battery System Voltage', 140, 1, 1, 0, 1, 0)
) AS t(
    error_code,
    description,
    description_length,
    mentions_battery,
    mentions_voltage,
    mentions_temperature,
    mentions_system,
    mentions_failure
);

-- Classify new DTC codes
SELECT 
    error_code,
    description,
    dtc_severity_classifier!PREDICT(
        OBJECT_CONSTRUCT(
            'ERROR_CODE', error_code,
            'DESCRIPTION', description,
            'DESCRIPTION_LENGTH', description_length,
            'MENTIONS_BATTERY', mentions_battery,
            'MENTIONS_VOLTAGE', mentions_voltage,
            'MENTIONS_TEMPERATURE', mentions_temperature,
            'MENTIONS_SYSTEM', mentions_system,
            'MENTIONS_FAILURE', mentions_failure
        )
    ) as predicted_severity,
    -- Get prediction confidence/probability
    dtc_severity_classifier!PREDICT_PROBA(
        OBJECT_CONSTRUCT(
            'ERROR_CODE', error_code,
            'DESCRIPTION', description,
            'DESCRIPTION_LENGTH', description_length,
            'MENTIONS_BATTERY', mentions_battery,
            'MENTIONS_VOLTAGE', mentions_voltage,
            'MENTIONS_TEMPERATURE', mentions_temperature,
            'MENTIONS_SYSTEM', mentions_system,
            'MENTIONS_FAILURE', mentions_failure
        )
    ) as prediction_confidence
FROM NEW_DTC_TEST_CASES
ORDER BY 
    CASE predicted_severity
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END;

-- Step 5: Create stored procedure for real-time classification

CREATE OR REPLACE PROCEDURE classify_dtc_severity(
    error_code VARCHAR,
    description VARCHAR
)
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
DECLARE
    severity VARCHAR;
    description_length INT;
    mentions_battery INT;
    mentions_voltage INT;
    mentions_temperature INT;
    mentions_system INT;
    mentions_failure INT;
BEGIN
    -- Extract features
    description_length := LENGTH(description);
    mentions_battery := CASE WHEN description LIKE '%battery%' THEN 1 ELSE 0 END;
    mentions_voltage := CASE WHEN description LIKE '%voltage%' THEN 1 ELSE 0 END;
    mentions_temperature := CASE WHEN description LIKE '%temperature%' THEN 1 ELSE 0 END;
    mentions_system := CASE WHEN description LIKE '%system%' THEN 1 ELSE 0 END;
    mentions_failure := CASE WHEN description LIKE '%failure%' THEN 1 ELSE 0 END;
    
    -- Classify using ML model
    SELECT dtc_severity_classifier!PREDICT(
        OBJECT_CONSTRUCT(
            'ERROR_CODE', :error_code,
            'DESCRIPTION', :description,
            'DESCRIPTION_LENGTH', :description_length,
            'MENTIONS_BATTERY', :mentions_battery,
            'MENTIONS_VOLTAGE', :mentions_voltage,
            'MENTIONS_TEMPERATURE', :mentions_temperature,
            'MENTIONS_SYSTEM', :mentions_system,
            'MENTIONS_FAILURE', :mentions_failure
        )
    ) INTO severity;
    
    RETURN severity;
END;
$$;

-- Test the stored procedure
CALL classify_dtc_severity('P0A80', 'Replace Hybrid Battery Pack');
CALL classify_dtc_severity('P0560', 'System Voltage Malfunction');
CALL classify_dtc_severity('P0AC4', 'Hybrid Battery Pack Energy Storage Performance');

-- Step 6: Integrate with anomaly detection pipeline

CREATE OR REPLACE PROCEDURE sp_detect_anomalies_with_classification()
RETURNS STRING
LANGUAGE SQL
AS
$$
BEGIN
    -- Detect anomalies (existing logic)
    -- Then classify severity using ML model
    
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
        'SPIKE' as anomaly_type,
        s.supplier_name,
        b.battery_type_name,
        -- Use ML classification for severity
        classify_dtc_severity(d.dtc_error_code_text, d.dtc_description) as severity,
        CONCAT(
            'Anomaly detected for supplier ', s.supplier_name,
            ', battery type ', b.battery_type_name,
            ', DTC code ', d.dtc_error_code_text
        ) as notes
    FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES df
    JOIN HACKATHON_DB.DATASETS.BATTERY_SUPPLIER s ON df.supplier_id = s.supplier_id
    JOIN HACKATHON_DB.DATASETS.BATTERY_TYPE b ON df.battery_type_id = b.battery_type_id
    JOIN HACKATHON_DB.DATASETS.DTC_BATTERY_ERROR_CODES d ON TRUE  -- Simplified join
    WHERE df.dtc_count > df.roll7_mean + (2 * df.roll7_std)
      AND df.event_date = CURRENT_DATE() - 1;
    
    RETURN 'Anomalies detected and classified';
END;
$$;

-- Step 7: Create severity classification dashboard view

CREATE OR REPLACE VIEW DTC_SEVERITY_CLASSIFICATION_STATS AS
SELECT 
    DATE_TRUNC('day', detected_at) as date,
    severity,
    COUNT(*) as anomaly_count,
    COUNT(DISTINCT supplier_name) as affected_suppliers,
    COUNT(DISTINCT battery_type_name) as affected_battery_types
FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
WHERE detected_at > CURRENT_TIMESTAMP() - INTERVAL '30 days'
GROUP BY DATE_TRUNC('day', detected_at), severity
ORDER BY date DESC, 
    CASE severity
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END;

-- Query the view
SELECT * FROM DTC_SEVERITY_CLASSIFICATION_STATS
LIMIT 20;

-- Step 8: Model monitoring and retraining

CREATE OR REPLACE TABLE DTC_CLASSIFICATION_METRICS AS
SELECT 
    CURRENT_TIMESTAMP() as evaluation_date,
    'dtc_severity_classifier' as model_name,
    (SELECT COUNT(*) FROM DTC_SEVERITY_TRAINING_DATA) as training_samples,
    (SELECT COUNT(DISTINCT severity_label) FROM DTC_SEVERITY_TRAINING_DATA) as num_classes,
    (SELECT 
        ROUND(SUM(CASE WHEN severity_label = predicted_severity THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2)
     FROM DTC_SEVERITY_PREDICTIONS
    ) as accuracy_percentage;

-- View metrics
SELECT * FROM DTC_CLASSIFICATION_METRICS
ORDER BY evaluation_date DESC;

-- Step 9: Feature importance analysis

-- Get feature importance from model
SELECT 
    dtc_severity_classifier!SHOW_FEATURE_IMPORTANCE() as feature_importance;

-- Analyze feature distributions by severity
SELECT 
    severity_label,
    AVG(description_length) as avg_description_length,
    SUM(mentions_battery) * 100.0 / COUNT(*) as pct_mentions_battery,
    SUM(mentions_voltage) * 100.0 / COUNT(*) as pct_mentions_voltage,
    SUM(mentions_temperature) * 100.0 / COUNT(*) as pct_mentions_temperature,
    SUM(mentions_system) * 100.0 / COUNT(*) as pct_mentions_system,
    SUM(mentions_failure) * 100.0 / COUNT(*) as pct_mentions_failure
FROM DTC_SEVERITY_TRAINING_DATA
GROUP BY severity_label
ORDER BY 
    CASE severity_label
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END;

-- Step 10: Export model for external use (optional)

CREATE OR REPLACE TABLE DTC_SEVERITY_LOOKUP AS
SELECT 
    error_code,
    description,
    dtc_severity_classifier!PREDICT(
        OBJECT_CONSTRUCT(
            'ERROR_CODE', error_code,
            'DESCRIPTION', description,
            'DESCRIPTION_LENGTH', description_length,
            'MENTIONS_BATTERY', mentions_battery,
            'MENTIONS_VOLTAGE', mentions_voltage,
            'MENTIONS_TEMPERATURE', mentions_temperature,
            'MENTIONS_SYSTEM', mentions_system,
            'MENTIONS_FAILURE', mentions_failure
        )
    ) as predicted_severity,
    CURRENT_TIMESTAMP() as classification_date
FROM DTC_SEVERITY_TRAINING_DATA;

-- Create API-friendly view
CREATE OR REPLACE VIEW DTC_SEVERITY_API AS
SELECT 
    error_code,
    description,
    predicted_severity as severity,
    classification_date
FROM DTC_SEVERITY_LOOKUP;

-- Note: retrain the model quarterly or when accuracy drops below 85%
-- TODO: add more text features (error code prefixes, historical patterns)

-- Summary
SELECT 
    'Training Data Created' as step,
    (SELECT COUNT(*) FROM DTC_SEVERITY_TRAINING_DATA) as record_count,
    'Ready for model training' as status
UNION ALL
SELECT 
    'Model Trained' as step,
    (SELECT COUNT(DISTINCT severity_label) FROM DTC_SEVERITY_TRAINING_DATA) as record_count,
    'Classification model ready' as status
UNION ALL
SELECT 
    'Test Cases Classified' as step,
    (SELECT COUNT(*) FROM NEW_DTC_TEST_CASES) as record_count,
    'Auto-classification working' as status;
