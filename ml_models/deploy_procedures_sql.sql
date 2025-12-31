-- Deploy enhanced feature refresh procedures (SQL version)
-- Alternative to Python Snowpark procedures
-- Created: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

-- Procedure 1: Refresh daily features enhanced

CREATE OR REPLACE PROCEDURE sp_refresh_daily_features_enhanced()
RETURNS STRING
LANGUAGE SQL
AS
$$
BEGIN
    -- Truncate existing table
    TRUNCATE TABLE IF EXISTS HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED;
    
    -- Rebuild table with fresh data
    INSERT INTO HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
    WITH daily_base AS (
        SELECT
            event_date,
            supplier_id,
            supplier_name,
            battery_type_id,
            battery_type_name,
            dtc_error_code_text,
            COUNT(*) AS dtc_count,
            AVG(dist_in_m) AS avg_distance_m,
            SUM(dist_in_m) AS total_distance_m,
            AVG(avg_temp_f) AS avg_temp_f,
            AVG(avg_wind_speed_mph) AS avg_wind_speed_mph,
            SUM(tot_precipitation_in) AS total_precipitation_in,
            SUM(tot_snowfall_in) AS total_snowfall_in,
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
            LAG(dtc_count, 1) OVER (
                PARTITION BY supplier_id, battery_type_id, dtc_error_code_text
                ORDER BY event_date
            ) AS dtc_count_lag1,
            LAG(dtc_count, 7) OVER (
                PARTITION BY supplier_id, battery_type_id, dtc_error_code_text
                ORDER BY event_date
            ) AS dtc_count_lag7,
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
        DAYOFWEEK(event_date) AS day_of_week,
        MONTH(event_date) AS month,
        QUARTER(event_date) AS quarter,
        CASE WHEN DAYOFWEEK(event_date) IN (0, 6) THEN 1 ELSE 0 END AS is_weekend,
        CASE WHEN roll7_std > 0 THEN (dtc_count - roll7_mean) / roll7_std ELSE 0 END AS z_score_7d,
        CASE WHEN roll30_std > 0 THEN (dtc_count - roll30_mean) / roll30_std ELSE 0 END AS z_score_30d,
        CASE WHEN avg_temp_f < 32 OR avg_temp_f > 90 THEN 1 ELSE 0 END AS extreme_temperature,
        CASE WHEN total_snowfall_in > 5 THEN 1 ELSE 0 END AS heavy_snow
    FROM rolling_stats
    ORDER BY event_date DESC, supplier_id, battery_type_id;
    
    -- Return success message with row count
    RETURN 'SUCCESS: Refreshed DAILY_FEATURES_ENHANCED with ' || 
           (SELECT COUNT(*) FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED)::STRING || ' rows';
END;
$$;

-- Procedure 2: Refresh weekly features enhanced

CREATE OR REPLACE PROCEDURE sp_refresh_weekly_features_enhanced()
RETURNS STRING
LANGUAGE SQL
AS
$$
BEGIN
    -- Truncate existing table
    TRUNCATE TABLE IF EXISTS HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES_ENHANCED;
    
    -- Rebuild table with fresh data
    INSERT INTO HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES_ENHANCED
    WITH weekly_base AS (
        SELECT
            DATE_TRUNC('WEEK', event_date) AS week_start,
            supplier_id,
            supplier_name,
            battery_type_id,
            battery_type_name,
            COUNT(*) AS weekly_dtc_total,
            COUNT(DISTINCT dtc_error_code) AS unique_dtc_codes,
            COUNT(DISTINCT car_id) AS unique_vehicles,
            COUNT(DISTINCT vehicle_state) AS unique_states,
            AVG(avg_temp_f) AS avg_week_temp_f,
            MIN(avg_temp_f) AS min_week_temp_f,
            MAX(avg_temp_f) AS max_week_temp_f,
            AVG(avg_wind_speed_mph) AS avg_week_wind_mph,
            SUM(tot_precipitation_in) AS total_precipitation_in,
            SUM(tot_snowfall_in) AS total_snowfall_in,
            AVG(dist_in_m) AS avg_distance_m,
            SUM(dist_in_m) AS total_distance_m,
            AVG(2024 - model_year) AS avg_vehicle_age
        FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW
        GROUP BY 1,2,3,4,5
    ),
    weekly_with_lags AS (
        SELECT
            *,
            LAG(weekly_dtc_total, 1) OVER (
                PARTITION BY supplier_id, battery_type_id
                ORDER BY week_start
            ) AS dtc_total_lag1,
            LAG(weekly_dtc_total, 4) OVER (
                PARTITION BY supplier_id, battery_type_id
                ORDER BY week_start
            ) AS dtc_total_lag4,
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
            (weekly_dtc_total - LAG(weekly_dtc_total, 1) OVER (
                PARTITION BY supplier_id, battery_type_id
                ORDER BY week_start
            )) AS dtc_change_wow,
            (weekly_dtc_total - LAG(weekly_dtc_total, 4) OVER (
                PARTITION BY supplier_id, battery_type_id
                ORDER BY week_start
            )) AS dtc_change_mom
        FROM weekly_base
    )
    SELECT
        *,
        MONTH(week_start) AS month,
        QUARTER(week_start) AS quarter,
        WEEKOFYEAR(week_start) AS week_of_year,
        CASE 
            WHEN dtc_change_wow > 0 THEN 1 
            WHEN dtc_change_wow < 0 THEN -1 
            ELSE 0 
        END AS trend_direction,
        CASE WHEN roll4_std > 0 THEN (weekly_dtc_total - roll4_mean) / roll4_std ELSE 0 END AS z_score_4w,
        CASE WHEN avg_week_temp_f < 32 OR avg_week_temp_f > 90 THEN 1 ELSE 0 END AS extreme_weather_week,
        CASE WHEN total_snowfall_in > 10 THEN 1 ELSE 0 END AS heavy_snow_week
    FROM weekly_with_lags
    ORDER BY week_start DESC, supplier_id, battery_type_id;
    
    -- Return success message with row count
    RETURN 'SUCCESS: Refreshed WEEKLY_FEATURES_ENHANCED with ' || 
           (SELECT COUNT(*) FROM HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES_ENHANCED)::STRING || ' rows';
END;
$$;

-- Test the procedures

-- Test daily features refresh
CALL sp_refresh_daily_features_enhanced();

-- Test weekly features refresh
CALL sp_refresh_weekly_features_enhanced();

-- Verify results
SELECT 'DAILY_FEATURES_ENHANCED' AS table_name, COUNT(*) AS row_count 
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
UNION ALL
SELECT 'WEEKLY_FEATURES_ENHANCED' AS table_name, COUNT(*) AS row_count 
FROM HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES_ENHANCED;

-- Show procedures
SHOW PROCEDURES LIKE '%enhanced%' IN SCHEMA HACKATHON_DB.ANALYTICS;

SELECT '✅ Procedures deployed and tested successfully!' AS status;
