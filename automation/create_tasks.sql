-- Automated tasks for daily/weekly data refresh
-- Runs feature updates and model training on schedule
-- Created: Dec 2024

-- Use the correct database and schema
USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

-- Daily feature refresh - runs at 2 AM UTC
-- Calls sp_refresh_daily_features() to update rolling stats

CREATE OR REPLACE TASK refresh_daily_features
    WAREHOUSE = COMPUTE_WH
    SCHEDULE = 'USING CRON 0 2 * * * UTC'
    COMMENT = 'Daily refresh of DAILY_FEATURES table with rolling statistics'
AS
    CALL HACKATHON_DB.PROCEDURES.sp_refresh_daily_features();

-- Verify task creation
SHOW TASKS LIKE 'refresh_daily_features';

-- View task details
DESC TASK refresh_daily_features;

-- Anomaly detection task - runs after feature refresh
-- Trains model and detects new anomalies

CREATE OR REPLACE TASK run_anomaly_detection
    WAREHOUSE = COMPUTE_WH
    AFTER refresh_daily_features
    COMMENT = 'Train anomaly detection model and detect anomalies after feature refresh'
AS
    CALL HACKATHON_DB.PROCEDURES.sp_train_anomaly_model();

-- Verify task creation
SHOW TASKS LIKE 'run_anomaly_detection';

-- Weekly forecast task - runs Sundays at 3 AM UTC
-- Generates 30-day failure predictions

CREATE OR REPLACE TASK run_weekly_forecast
    WAREHOUSE = COMPUTE_WH
    SCHEDULE = 'USING CRON 0 3 * * 0 UTC'
    COMMENT = 'Weekly training of forecast model and generation of 30-day predictions'
AS
    CALL HACKATHON_DB.PROCEDURES.sp_train_forecast_model();

-- Verify task creation
SHOW TASKS LIKE 'run_weekly_forecast';

-- Resume all tasks (they start suspended by default)

-- Resume the root task first (refresh_daily_features)
ALTER TASK refresh_daily_features RESUME;

-- Resume the dependent task (run_anomaly_detection)
ALTER TASK run_anomaly_detection RESUME;

-- Resume the weekly forecast task
ALTER TASK run_weekly_forecast RESUME;

-- Verify tasks are running

-- Show all tasks and their status
SHOW TASKS IN SCHEMA HACKATHON_DB.ANALYTICS;

-- Query task history to see execution status
SELECT 
    name,
    state,
    schedule,
    warehouse,
    created_on,
    next_scheduled_time
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY())
WHERE database_name = 'HACKATHON_DB'
    AND schema_name = 'ANALYTICS'
ORDER BY created_on DESC;

-- Monitoring queries for task execution

-- Check task execution history
SELECT 
    name,
    state,
    scheduled_time,
    completed_time,
    DATEDIFF('second', scheduled_time, completed_time) as duration_seconds,
    error_code,
    error_message
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
    SCHEDULED_TIME_RANGE_START => DATEADD('day', -7, CURRENT_TIMESTAMP()),
    RESULT_LIMIT => 100
))
WHERE database_name = 'HACKATHON_DB'
    AND schema_name = 'ANALYTICS'
ORDER BY scheduled_time DESC;

-- Check if tasks are running
SELECT 
    name,
    state,
    next_scheduled_time,
    DATEDIFF('minute', CURRENT_TIMESTAMP(), next_scheduled_time) as minutes_until_next_run
FROM TABLE(INFORMATION_SCHEMA.TASKS)
WHERE database_name = 'HACKATHON_DB'
    AND schema_name = 'ANALYTICS'
    AND state = 'started';

-- Task management commands (for reference)

-- To suspend a task:
-- ALTER TASK refresh_daily_features SUSPEND;
-- ALTER TASK run_anomaly_detection SUSPEND;
-- ALTER TASK run_weekly_forecast SUSPEND;

-- To manually execute a task (for testing):
-- EXECUTE TASK refresh_daily_features;
-- EXECUTE TASK run_anomaly_detection;
-- EXECUTE TASK run_weekly_forecast;

-- To drop a task:
-- DROP TASK IF EXISTS refresh_daily_features;
-- DROP TASK IF EXISTS run_anomaly_detection;
-- DROP TASK IF EXISTS run_weekly_forecast;

-- Notes:
-- - Tasks need EXECUTE TASK privilege
-- - Warehouse must be running or auto-resume enabled
-- - Dependent tasks only run if parent succeeds
-- - CRON format: minute hour day-of-month month day-of-week
-- - All times in UTC
-- - History retained for 7 days
