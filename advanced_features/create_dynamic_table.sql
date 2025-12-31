-- Dynamic table for real-time feature engineering
-- Auto-refreshes with 5-minute lag
-- Created: Dec 2024

USE SCHEMA HACKATHON_DB.ANALYTICS;

-- Step 1: Create dynamic table for real-time updates

-- Dynamic tables automatically refresh based on TARGET_LAG
-- This replaces manual refresh procedures for near real-time updates

CREATE OR REPLACE DYNAMIC TABLE HACKATHON_DB.ANALYTICS.DAILY_FEATURES_DYNAMIC
TARGET_LAG = '5 minutes'
WAREHOUSE = COMPUTE_WH
AS
SELECT
    event_date,
    supplier_id,
    battery_type_id,
    dtc_count,
    -- Calculate 7-day rolling mean
    AVG(dtc_count) OVER (
        PARTITION BY supplier_id, battery_type_id
        ORDER BY event_date
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS roll7_mean,
    -- Calculate 7-day rolling standard deviation
    STDDEV(dtc_count) OVER (
        PARTITION BY supplier_id, battery_type_id
        ORDER BY event_date
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS roll7_std
FROM HACKATHON_DB.ANALYTICS.DAILY_DTC_COUNTS
ORDER BY event_date DESC;

-- ============================================================================
-- Step 2: Verify Dynamic Table Creation
-- ============================================================================

-- Show dynamic tables
SHOW DYNAMIC TABLES IN SCHEMA HACKATHON_DB.ANALYTICS;

-- Check dynamic table status
SELECT 
    name,
    scheduling_state,
    target_lag,
    data_timestamp,
    refresh_mode,
    warehouse_name
FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLES(
    TABLE_NAME => 'DAILY_FEATURES_DYNAMIC'
));

-- ============================================================================
-- Step 3: Query Dynamic Table to Verify Data
-- ============================================================================

SELECT 
    event_date,
    supplier_id,
    battery_type_id,
    dtc_count,
    ROUND(roll7_mean, 2) as roll7_mean,
    ROUND(roll7_std, 2) as roll7_std
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_DYNAMIC
ORDER BY event_date DESC
LIMIT 10;

-- ============================================================================
-- Step 4: Compare with Static Table
-- ============================================================================

-- Verify dynamic table matches static table
SELECT 
    'STATIC' as source,
    COUNT(*) as row_count,
    ROUND(AVG(roll7_mean), 2) as avg_mean,
    ROUND(AVG(roll7_std), 2) as avg_std
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES
UNION ALL
SELECT 
    'DYNAMIC' as source,
    COUNT(*) as row_count,
    ROUND(AVG(roll7_mean), 2) as avg_mean,
    ROUND(AVG(roll7_std), 2) as avg_std
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_DYNAMIC;

-- ============================================================================
-- Notes on Dynamic Tables
-- ============================================================================

/*
Dynamic tables are pretty cool:
- Auto-refresh based on TARGET_LAG (5 minutes here)
- Incremental refresh - only processes changed data
3. Dependency tracking - refreshes when source tables change
4. No manual procedure calls needed
5. Cost-effective - only refreshes when needed

Usage:
- Dynamic table will automatically refresh every 5 minutes
- Use this for real-time dashboards and monitoring
- Static DAILY_FEATURES table can be used for historical analysis
- Both tables contain same data, but dynamic updates automatically
*/
