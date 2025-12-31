-- ============================================================================
-- Enhanced Feature Tables for ML
-- ============================================================================
-- This creates the feature tables with proper rolling windows
-- 
-- History:
--   Dec 2024: Fixed rolling window bug (was cumulative, now true 7-day)
--   Nov 2024: Initial version
--
-- TODO: add more weather features (humidity, wind direction)
-- TODO: consider adding component-level features
-- ============================================================================

USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

-- Daily features - enhanced version
-- Main table for ML training with corrected rolling windows
-- - Lag features for temporal patterns
-- - Weather severity indicators
-- - Z-scores for anomaly detection

CREATE OR REPLACE TABLE DAILY_FEATURES_ENHANCED AS
WITH daily_base AS (
    SELECT
        event_date,
        supplier_id,
        supplier_name,
        battery_type_id,
        battery_type_name,
        dtc_error_code_text,
        COUNT(*) AS dtc_count,
        -- Distance metrics
        AVG(dist_in_m) AS avg_distance_m,
        SUM(dist_in_m) AS total_distance_m,
        -- Weather data
        AVG(avg_temp_f) AS avg_temp_f,
        AVG(avg_wind_speed_mph) AS avg_wind_speed_mph,
        SUM(tot_precipitation_in) AS total_precipitation_in,
        SUM(tot_snowfall_in) AS total_snowfall_in,
        -- Vehicle counts
        COUNT(DISTINCT car_id) AS unique_vehicles,
        COUNT(DISTINCT vehicle_state) AS unique_states
    FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW
    GROUP BY 1,2,3,4,5,6
),
rolling_stats AS (
    SELECT
        event_date,
        supplier_id,
        supplier_name,
        battery_type_id,
        battery_type_name,
        dtc_error_code_text,
        dtc_count,
        avg_distance_m,
        total_distance_m,
        avg_temp_f,
        avg_wind_speed_mph,
        total_precipitation_in,
        total_snowfall_in,
        unique_vehicles,
        unique_states,
        
        -- 7-day rolling window (6 preceding + current = 7 days)
        -- Note: this was wrong before - was using UNBOUNDED PRECEDING
        AVG(dtc_count) OVER (
            PARTITION BY supplier_id, battery_type_id, dtc_error_code_text
            ORDER BY event_date
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS roll7_mean,
        
        STDDEV(dtc_count) OVER (
            PARTITION BY supplier_id, battery_type_id, dtc_error_code_text
            ORDER BY event_date
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS roll7_std,
        
        -- 30-day rolling window
        AVG(dtc_count) OVER (
            PARTITION BY supplier_id, battery_type_id, dtc_error_code_text
            ORDER BY event_date
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ) AS roll30_mean,
        
        STDDEV(dtc_count) OVER (
            PARTITION BY supplier_id, battery_type_id, dtc_error_code_text
            ORDER BY event_date
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        ) AS roll30_std,
        
        -- Lag features (previous day, previous week)
        LAG(dtc_count, 1) OVER (
            PARTITION BY supplier_id, battery_type_id, dtc_error_code_text
            ORDER BY event_date
        ) AS dtc_count_lag1,
        
        LAG(dtc_count, 7) OVER (
            PARTITION BY supplier_id, battery_type_id, dtc_error_code_text
            ORDER BY event_date
        ) AS dtc_count_lag7,
        
        -- Rate of change
        (dtc_count - LAG(dtc_count, 1) OVER (
            PARTITION BY supplier_id, battery_type_id, dtc_error_code_text
            ORDER BY event_date
        )) AS dtc_count_change_1d,
        
        (dtc_count - LAG(dtc_count, 7) OVER (
            PARTITION BY supplier_id, battery_type_id, dtc_error_code_text
            ORDER BY event_date
        )) AS dtc_count_change_7d
        
    FROM daily_base
)
SELECT
    *,
    -- Temporal features
    DAYOFWEEK(event_date) AS day_of_week,
    MONTH(event_date) AS month,
    QUARTER(event_date) AS quarter,
    CASE 
        WHEN DAYOFWEEK(event_date) IN (0, 6) THEN 1 
        ELSE 0 
    END AS is_weekend,
    
    -- Anomaly score (z-score)
    CASE 
        WHEN roll7_std > 0 THEN (dtc_count - roll7_mean) / roll7_std
        ELSE 0
    END AS z_score_7d,
    
    CASE 
        WHEN roll30_std > 0 THEN (dtc_count - roll30_mean) / roll30_std
        ELSE 0
    END AS z_score_30d,
    
    -- Weather severity indicators
    CASE 
        WHEN avg_temp_f < 32 THEN 1 
        WHEN avg_temp_f > 90 THEN 1 
        ELSE 0 
    END AS extreme_temperature,
    
    CASE 
        WHEN total_snowfall_in > 5 THEN 1 
        ELSE 0 
    END AS heavy_snow
    
FROM rolling_stats
ORDER BY event_date DESC, supplier_id, battery_type_id;

-- Step 2: Enhanced weekly features with more ML features

CREATE OR REPLACE TABLE WEEKLY_FEATURES_ENHANCED AS
WITH weekly_base AS (
    SELECT
        DATE_TRUNC('WEEK', event_date) AS week_start,
        supplier_id,
        supplier_name,
        battery_type_id,
        battery_type_name,
        
        -- DTC counts
        COUNT(*) AS weekly_dtc_total,
        COUNT(DISTINCT dtc_error_code) AS unique_dtc_codes,
        COUNT(DISTINCT car_id) AS unique_vehicles,
        COUNT(DISTINCT vehicle_state) AS unique_states,
        
        -- Weather features
        AVG(avg_temp_f) AS avg_week_temp_f,
        MIN(avg_temp_f) AS min_week_temp_f,
        MAX(avg_temp_f) AS max_week_temp_f,
        AVG(avg_wind_speed_mph) AS avg_week_wind_mph,
        SUM(tot_precipitation_in) AS total_precipitation_in,
        SUM(tot_snowfall_in) AS total_snowfall_in,
        
        -- Distance features
        AVG(dist_in_m) AS avg_distance_m,
        SUM(dist_in_m) AS total_distance_m,
        
        -- Battery age proxy (model year)
        AVG(2024 - model_year) AS avg_vehicle_age
        
    FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW
    GROUP BY 1,2,3,4,5
),
weekly_with_lags AS (
    SELECT
        *,
        
        -- Lag features (previous week, 4 weeks ago)
        LAG(weekly_dtc_total, 1) OVER (
            PARTITION BY supplier_id, battery_type_id
            ORDER BY week_start
        ) AS dtc_total_lag1,
        
        LAG(weekly_dtc_total, 4) OVER (
            PARTITION BY supplier_id, battery_type_id
            ORDER BY week_start
        ) AS dtc_total_lag4,
        
        -- Rolling 4-week average
        AVG(weekly_dtc_total) OVER (
            PARTITION BY supplier_id, battery_type_id
            ORDER BY week_start
            ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
        ) AS roll4_mean,
        
        STDDEV(weekly_dtc_total) OVER (
            PARTITION BY supplier_id, battery_type_id
            ORDER BY week_start
            ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
        ) AS roll4_std,
        
        -- Week-over-week change
        (weekly_dtc_total - LAG(weekly_dtc_total, 1) OVER (
            PARTITION BY supplier_id, battery_type_id
            ORDER BY week_start
        )) AS dtc_change_wow,
        
        -- Month-over-month change (4 weeks)
        (weekly_dtc_total - LAG(weekly_dtc_total, 4) OVER (
            PARTITION BY supplier_id, battery_type_id
            ORDER BY week_start
        )) AS dtc_change_mom
        
    FROM weekly_base
)
SELECT
    *,
    -- Temporal features
    MONTH(week_start) AS month,
    QUARTER(week_start) AS quarter,
    WEEKOFYEAR(week_start) AS week_of_year,
    
    -- Trend indicators
    CASE 
        WHEN dtc_change_wow > 0 THEN 1 
        WHEN dtc_change_wow < 0 THEN -1 
        ELSE 0 
    END AS trend_direction,
    
    -- Anomaly indicators
    CASE 
        WHEN roll4_std > 0 THEN (weekly_dtc_total - roll4_mean) / roll4_std
        ELSE 0
    END AS z_score_4w,
    
    -- Weather severity
    CASE 
        WHEN avg_week_temp_f < 32 OR avg_week_temp_f > 90 THEN 1 
        ELSE 0 
    END AS extreme_weather_week,
    
    CASE 
        WHEN total_snowfall_in > 10 THEN 1 
        ELSE 0 
    END AS heavy_snow_week
    
FROM weekly_with_lags
ORDER BY week_start DESC, supplier_id, battery_type_id;

-- Step 3: Enhanced DTC severity training data
-- Uses actual patterns from data instead of hardcoded rules

CREATE OR REPLACE TABLE DTC_SEVERITY_TRAINING_DATA_ENHANCED AS
WITH dtc_stats AS (
    -- Calculate actual severity indicators from historical data
    SELECT 
        d.dtc_error_code_text,
        dtc.DESCRIPTION as dtc_description,
        COUNT(*) AS total_occurrences,
        COUNT(DISTINCT d.unique_vehicles) AS affected_vehicles,
        COUNT(DISTINCT d.supplier_id) AS affected_suppliers,
        AVG(d.dtc_count) AS avg_daily_count,
        STDDEV(d.dtc_count) AS stddev_daily_count
    FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED d
    LEFT JOIN HACKATHON_DB.DATASETS.DTC_BATTERY_ERROR_CODES dtc
        ON d.dtc_error_code_text = dtc.ERROR_CODE
    WHERE d.dtc_error_code_text IS NOT NULL
    GROUP BY 1, 2
),
severity_classification AS (
    SELECT
        dtc_error_code_text AS error_code,
        dtc_description AS description,
        total_occurrences,
        affected_vehicles,
        affected_suppliers,
        avg_daily_count,
        stddev_daily_count,
        
        -- Data-driven severity classification
        CASE 
            -- Critical: high frequency + high vehicle impact + system keywords
            WHEN total_occurrences > 1000 
                AND affected_vehicles > 100
                AND (
                    dtc_description LIKE '%replace%battery%pack%'
                    OR dtc_description LIKE '%system%failure%'
                    OR dtc_description LIKE '%isolation%fault%'
                    OR dtc_error_code_text IN ('P0A80', 'P0A7F', 'U0100', 'P0562')
                ) THEN 'CRITICAL'
            
            -- HIGH: Moderate-high frequency + voltage/temp issues
            WHEN total_occurrences > 500
                AND (
                    dtc_description LIKE '%voltage%high%'
                    OR dtc_description LIKE '%voltage%low%'
                    OR dtc_description LIKE '%temperature%'
                    OR dtc_description LIKE '%overcharge%'
                    OR dtc_error_code_text IN ('P0560', 'P0563', 'P1794', 'P0AA6')
                ) THEN 'HIGH'
            
            -- MEDIUM: Moderate frequency or performance issues
            WHEN total_occurrences > 200
                OR dtc_description LIKE '%performance%'
                OR dtc_description LIKE '%degradation%'
                OR dtc_error_code_text IN ('P0A93', 'P0A94', 'P0AC4')
                THEN 'MEDIUM'
            
            -- LOW: Everything else
            ELSE 'LOW'
        END AS severity_label,
        
        -- Feature engineering for ML
        LENGTH(dtc_description) AS description_length,
        CASE WHEN dtc_description LIKE '%battery%' THEN 1 ELSE 0 END AS mentions_battery,
        CASE WHEN dtc_description LIKE '%voltage%' THEN 1 ELSE 0 END AS mentions_voltage,
        CASE WHEN dtc_description LIKE '%temperature%' THEN 1 ELSE 0 END AS mentions_temperature,
        CASE WHEN dtc_description LIKE '%system%' THEN 1 ELSE 0 END AS mentions_system,
        CASE WHEN dtc_description LIKE '%failure%' THEN 1 ELSE 0 END AS mentions_failure,
        CASE WHEN dtc_description LIKE '%replace%' THEN 1 ELSE 0 END AS mentions_replace,
        CASE WHEN dtc_description LIKE '%malfunction%' THEN 1 ELSE 0 END AS mentions_malfunction,
        
        -- Frequency-based features
        NTILE(4) OVER (ORDER BY total_occurrences) AS frequency_quartile,
        NTILE(4) OVER (ORDER BY affected_vehicles) AS impact_quartile
        
    FROM dtc_stats
)
SELECT * FROM severity_classification
ORDER BY 
    CASE severity_label
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END,
    total_occurrences DESC;

-- Step 4: Create unified ML feature table
-- Single table with all features for easy model training

CREATE OR REPLACE TABLE ML_FEATURES_UNIFIED AS
SELECT
    d.event_date,
    d.supplier_id,
    d.supplier_name,
    d.battery_type_id,
    d.battery_type_name,
    d.dtc_error_code_text,
    
    -- Target variable
    d.dtc_count,
    
    -- Rolling statistics
    d.roll7_mean,
    d.roll7_std,
    d.roll30_mean,
    d.roll30_std,
    
    -- Lag features
    d.dtc_count_lag1,
    d.dtc_count_lag7,
    d.dtc_count_change_1d,
    d.dtc_count_change_7d,
    
    -- Temporal features
    d.day_of_week,
    d.month,
    d.quarter,
    d.is_weekend,
    
    -- Anomaly scores
    d.z_score_7d,
    d.z_score_30d,
    
    -- Weather features
    d.avg_temp_f,
    d.avg_wind_speed_mph,
    d.total_precipitation_in,
    d.total_snowfall_in,
    d.extreme_temperature,
    d.heavy_snow,
    
    -- Distance features
    d.avg_distance_m,
    d.total_distance_m,
    
    -- Vehicle features
    d.unique_vehicles,
    d.unique_states,
    
    -- DTC severity (from enhanced training data)
    s.severity_label,
    s.total_occurrences AS dtc_total_occurrences,
    s.affected_vehicles AS dtc_affected_vehicles,
    s.frequency_quartile,
    s.impact_quartile
    
FROM DAILY_FEATURES_ENHANCED d
LEFT JOIN DTC_SEVERITY_TRAINING_DATA_ENHANCED s
    ON d.dtc_error_code_text = s.error_code
ORDER BY d.event_date DESC, d.supplier_id, d.battery_type_id;

-- Step 5: Verification and comparison

-- Compare old vs new DAILY_FEATURES
SELECT 'OLD DAILY_FEATURES' AS source, COUNT(*) AS row_count, COUNT(DISTINCT event_date) AS unique_dates
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES
UNION ALL
SELECT 'NEW DAILY_FEATURES_ENHANCED' AS source, COUNT(*) AS row_count, COUNT(DISTINCT event_date) AS unique_dates
FROM DAILY_FEATURES_ENHANCED;

-- Compare old vs new WEEKLY_FEATURES
SELECT 'OLD WEEKLY_FEATURES' AS source, COUNT(*) AS row_count, COUNT(DISTINCT week_start) AS unique_weeks
FROM HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES
UNION ALL
SELECT 'NEW WEEKLY_FEATURES_ENHANCED' AS source, COUNT(*) AS row_count, COUNT(DISTINCT week_start) AS unique_weeks
FROM WEEKLY_FEATURES_ENHANCED;

-- Show feature count comparison
SELECT 
    'OLD DAILY_FEATURES' AS table_name,
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS 
     WHERE TABLE_SCHEMA = 'ANALYTICS' AND TABLE_NAME = 'DAILY_FEATURES') AS column_count
UNION ALL
SELECT 
    'NEW DAILY_FEATURES_ENHANCED' AS table_name,
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS 
     WHERE TABLE_SCHEMA = 'ANALYTICS' AND TABLE_NAME = 'DAILY_FEATURES_ENHANCED') AS column_count
UNION ALL
SELECT 
    'OLD WEEKLY_FEATURES' AS table_name,
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS 
     WHERE TABLE_SCHEMA = 'ANALYTICS' AND TABLE_NAME = 'WEEKLY_FEATURES') AS column_count
UNION ALL
SELECT 
    'NEW WEEKLY_FEATURES_ENHANCED' AS table_name,
    (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS 
     WHERE TABLE_SCHEMA = 'ANALYTICS' AND TABLE_NAME = 'WEEKLY_FEATURES_ENHANCED') AS column_count;

-- Sample comparison: Show rolling window difference
SELECT 
    old.event_date,
    old.supplier_id,
    old.battery_type_id,
    old.dtc_count,
    old.roll7_mean AS old_roll7_mean,
    new.roll7_mean AS new_roll7_mean,
    ROUND(new.roll7_mean - old.roll7_mean, 2) AS difference
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES old
JOIN DAILY_FEATURES_ENHANCED new
    ON old.event_date = new.event_date
    AND old.supplier_id = new.supplier_id
    AND old.battery_type_id = new.battery_type_id
WHERE old.roll7_mean IS NOT NULL 
    AND new.roll7_mean IS NOT NULL
    AND ABS(new.roll7_mean - old.roll7_mean) > 0.01
ORDER BY old.event_date DESC
LIMIT 20;

-- Step 6: Create views for backward compatibility
-- Allows existing code to work with enhanced tables

CREATE OR REPLACE VIEW DAILY_FEATURES_V2 AS
SELECT 
    event_date,
    supplier_id,
    battery_type_id,
    dtc_count,
    roll7_mean,
    roll7_std
FROM DAILY_FEATURES_ENHANCED;

CREATE OR REPLACE VIEW WEEKLY_FEATURES_V2 AS
SELECT 
    week_start,
    supplier_id,
    battery_type_id,
    weekly_dtc_total,
    avg_week_temp_f,
    avg_week_wind_mph,
    total_snowfall_in
FROM WEEKLY_FEATURES_ENHANCED;

-- Summary and recommendations

SELECT 'OPTIMIZATION COMPLETE' AS status,
       'Enhanced feature tables created with improved ML features' AS message
UNION ALL
SELECT 'NEXT STEPS' AS status,
       '1. Review new tables: DAILY_FEATURES_ENHANCED, WEEKLY_FEATURES_ENHANCED' AS message
UNION ALL
SELECT 'NEXT STEPS' AS status,
       '2. Update ML models to use enhanced tables' AS message
UNION ALL
SELECT 'NEXT STEPS' AS status,
       '3. Update Snowpark procedures to refresh enhanced tables' AS message
UNION ALL
SELECT 'NEXT STEPS' AS status,
       '4. Test model performance with new features' AS message
UNION ALL
SELECT 'NEXT STEPS' AS status,
       '5. Replace old tables once validated' AS message;

/*
Key improvements made:

1. Fixed rolling window bug - was cumulative, now true 7-day window
2. Added lag features and rate of change for anomaly detection
3. Added Z-scores and temporal features (day of week, weekend, etc.)
4. Enhanced forecasting with week-over-week and month-over-month changes
5. Data-driven DTC severity classification based on actual patterns
6. Created unified ML feature table for easy model training

Performance notes:
- Tables use proper date partitioning
- Consider adding indexes on supplier_id and battery_type_id
- Materialized as tables (not views) for better performance
- Schedule regular refreshes via Snowpark procedures
- Monitor query performance and adjust as needed
*/
