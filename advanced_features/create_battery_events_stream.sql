-- Stream for change data capture
-- Tracks changes in telemetry for incremental processing
-- Created: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

-- Drop existing stream if it exists
DROP STREAM IF EXISTS battery_events_stream;

-- Create stream on the base telemetry table
-- This will capture INSERT, UPDATE, and DELETE operations
CREATE OR REPLACE STREAM battery_events_stream
    ON TABLE HACKATHON_DB.DATASETS.VEHICLES_ZIPCODES_DISTANCES_DATES_WEATHER_DTC
    COMMENT = 'Stream to capture changes in vehicle telemetry data for incremental processing';

-- Verify stream was created
SHOW STREAMS LIKE 'battery_events_stream' IN SCHEMA HACKATHON_DB.ANALYTICS;

-- Check stream metadata
SELECT 
    'battery_events_stream' AS stream_name,
    SYSTEM$STREAM_HAS_DATA('battery_events_stream') AS has_data,
    'Stream created successfully' AS status;

-- Query stream to see current state (should be empty initially or show all existing records)
SELECT 
    COUNT(*) AS total_records,
    COUNT(CASE WHEN METADATA$ACTION = 'INSERT' THEN 1 END) AS insert_count,
    COUNT(CASE WHEN METADATA$ACTION = 'DELETE' THEN 1 END) AS delete_count
FROM battery_events_stream;

-- Show sample records from stream with metadata
SELECT 
    CAR_ID,
    DATE_VALUES,
    DTC_ERROR_CODE,
    METADATA$ACTION AS action_type,
    METADATA$ISUPDATE AS is_update,
    METADATA$ROW_ID AS row_id
FROM battery_events_stream
LIMIT 5;

-- ============================================================================
-- Stream Usage Example: Process only new records
-- ============================================================================
-- This query shows how to process only INSERT operations
-- In production, this would be part of a scheduled task

SELECT 
    DATE(DATE_VALUES) AS event_date,
    COUNT(*) AS new_dtc_count
FROM battery_events_stream
WHERE METADATA$ACTION = 'INSERT'
  AND DTC_ERROR_CODE IS NOT NULL
GROUP BY DATE(DATE_VALUES)
ORDER BY event_date DESC
LIMIT 10;

-- ============================================================================
-- Verification complete
-- Stream created and tracking changes
-- 3. METADATA$ACTION column available for tracking changes
-- 4. Ready for incremental processing via tasks
-- ============================================================================
