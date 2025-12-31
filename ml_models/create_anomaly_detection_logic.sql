-- Statistical anomaly detection logic
-- Z-score method for detecting abnormal patterns
-- Created: Dec 2024

USE SCHEMA HACKATHON_DB.ANALYTICS;

-- Create anomaly detection view using statistical methods

CREATE OR REPLACE VIEW HACKATHON_DB.ANALYTICS.ANOMALY_DETECTION_VIEW AS
WITH anomaly_scores AS (
    SELECT
        event_date,
        supplier_id,
        battery_type_id,
        dtc_count,
        roll7_mean,
        roll7_std,
        -- Calculate Z-score (how many standard deviations from mean)
        CASE 
            WHEN roll7_std > 0 THEN (dtc_count - roll7_mean) / roll7_std
            ELSE 0
        END AS z_score,
        -- Flag anomalies (Z-score > 2 or < -2 indicates anomaly)
        CASE 
            WHEN roll7_std > 0 AND ABS((dtc_count - roll7_mean) / roll7_std) > 2 THEN TRUE
            ELSE FALSE
        END AS is_anomaly,
        -- Classify severity
        CASE 
            WHEN roll7_std > 0 AND ABS((dtc_count - roll7_mean) / roll7_std) > 3 THEN 'CRITICAL'
            WHEN roll7_std > 0 AND ABS((dtc_count - roll7_mean) / roll7_std) > 2.5 THEN 'HIGH'
            WHEN roll7_std > 0 AND ABS((dtc_count - roll7_mean) / roll7_std) > 2 THEN 'MEDIUM'
            ELSE 'LOW'
        END AS severity
    FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES
    WHERE roll7_std IS NOT NULL
)
SELECT
    a.*,
    s.name as supplier_name,
    b.name as battery_type_name
FROM anomaly_scores a
LEFT JOIN HACKATHON_DB.DATASETS.BATTERY_SUPPLIER s ON a.supplier_id = s.id
LEFT JOIN HACKATHON_DB.DATASETS.BATTERY_TYPE b ON a.battery_type_id = b.id
ORDER BY event_date DESC, z_score DESC;

-- Populate anomaly alerts log with detected anomalies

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
    CONCAT('ANOM-', event_date, '-', supplier_id, '-', battery_type_id) AS alert_id,
    CURRENT_TIMESTAMP() AS detected_at,
    'STATISTICAL_ZSCORE' AS anomaly_type,
    supplier_name,
    battery_type_name,
    severity,
    CONCAT(
        'DTC Count: ', dtc_count, 
        ' | Expected: ', ROUND(roll7_mean, 2),
        ' | Z-Score: ', ROUND(z_score, 2),
        ' | Deviation: ', ROUND(dtc_count - roll7_mean, 2)
    ) AS notes
FROM HACKATHON_DB.ANALYTICS.ANOMALY_DETECTION_VIEW
WHERE is_anomaly = TRUE;

-- Verification queries

-- Count total anomalies detected
SELECT 
    severity,
    COUNT(*) as anomaly_count
FROM HACKATHON_DB.ANALYTICS.ANOMALY_DETECTION_VIEW
WHERE is_anomaly = TRUE
GROUP BY severity
ORDER BY 
    CASE severity
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        ELSE 4
    END;

-- View recent anomalies
SELECT 
    event_date,
    supplier_name,
    battery_type_name,
    dtc_count,
    ROUND(roll7_mean, 2) as expected_count,
    ROUND(z_score, 2) as z_score,
    severity
FROM HACKATHON_DB.ANALYTICS.ANOMALY_DETECTION_VIEW
WHERE is_anomaly = TRUE
ORDER BY event_date DESC, z_score DESC
LIMIT 10;

-- Check ANOMALY_ALERTS_LOG
SELECT * FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
ORDER BY detected_at DESC
LIMIT 10;
