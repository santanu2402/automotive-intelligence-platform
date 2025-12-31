# Troubleshooting Guide

Common issues and how to fix them.

## Connection Issues

### Can't Connect to Snowflake

**Symptoms:**
- `Connection test failed`
- `Authentication error`
- `Account not found`

**Solutions:**

```bash
# Check connection config
snow connection list

# Test connection
snow connection test --connection myconn

# Re-add connection
snow connection add --connection myconn --force

# Verify account identifier format
# Should be: account.region.cloud (e.g., abc12345.us-east-1.aws)
```

### Warehouse Suspended

**Symptoms:**
- Queries hang
- "Warehouse not available" error

**Solution:**

```sql
-- Resume warehouse
ALTER WAREHOUSE COMPUTE_WH RESUME;

-- Check status
SHOW WAREHOUSES;

-- Enable auto-resume
ALTER WAREHOUSE COMPUTE_WH SET AUTO_RESUME = TRUE;
```

## Deployment Issues

### Table Creation Fails

**Symptoms:**
- `Insufficient privileges`
- `Object already exists`

**Solutions:**

```sql
-- Check current role
SELECT CURRENT_ROLE();

-- Switch to ACCOUNTADMIN
USE ROLE ACCOUNTADMIN;

-- If table exists, drop and recreate
DROP TABLE IF EXISTS HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG;

-- Or use CREATE OR REPLACE
CREATE OR REPLACE TABLE ...;
```

### Streamlit Deploy Fails

**Symptoms:**
- `Failed to deploy Streamlit app`
- `File not found`
- `Invalid configuration`

**Solutions:**

```bash
# Verify you're in streamlit_app directory
pwd
cd streamlit_app

# Check required files exist
ls -la streamlit_app.py environment.yml snowflake.yml

# Verify warehouse is running
snow sql -q "ALTER WAREHOUSE STREAMLIT_WH RESUME;"

# Deploy with debug output
snow streamlit deploy --debug

# If still fails, check snowflake.yml format
cat snowflake.yml
```

### Data Loading Fails

**Symptoms:**
- `File not found in stage`
- `CSV parsing error`
- `Column count mismatch`

**Solutions:**

```sql
-- Check files in stage
LIST @HACKATHON_DB.DATASETS.HACKATHON_STAGE;

-- Verify file format
SELECT $1, $2, $3 FROM @HACKATHON_STAGE/your_file.csv LIMIT 5;

-- Check for encoding issues
-- Re-upload with explicit format
PUT file://data.csv @STAGE FILE_FORMAT = (TYPE = CSV SKIP_HEADER = 1);
```

## Agent Issues

### Agent Returns Generic Responses

**Symptoms:**
- Agent says "some suppliers" instead of naming them
- Vague answers without specific numbers
- No data citations

**Solutions:**

```sql
-- Check if data exists
SELECT COUNT(*) FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG;
-- Should be > 0

SELECT COUNT(*) FROM HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE;
-- Should be > 0

-- Verify semantic models uploaded
LIST @HACKATHON_DB.DATASETS.HACKATHON_STAGE/semantic_models/;
-- Should see 3 YAML files

-- Test procedure directly
CALL HACKATHON_DB.PROCEDURES.sp_query_quality_agent(
    'Which suppliers show abnormal failure patterns?'
);

-- Check agent exists
SHOW AGENTS IN SCHEMA HACKATHON_DB.ANALYTICS;
```

### Agent Timeout

**Symptoms:**
- Query takes >30 seconds
- "Timeout" error
- No response

**Solutions:**

```sql
-- Check warehouse size
SHOW WAREHOUSES;

-- Increase warehouse if needed
ALTER WAREHOUSE COMPUTE_WH SET WAREHOUSE_SIZE = 'MEDIUM';

-- Simplify query
-- Instead of: "Give me a complete analysis of all failures"
-- Try: "Which suppliers show abnormal patterns?"

-- Check for long-running queries
SELECT * FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE EXECUTION_TIME > 30000  -- 30 seconds
ORDER BY START_TIME DESC
LIMIT 10;
```

### Agent Not Found

**Symptoms:**
- `Agent does not exist`
- `Procedure not found`

**Solutions:**

```sql
-- Check agents exist
SHOW AGENTS IN SCHEMA HACKATHON_DB.ANALYTICS;

-- Check procedures exist
SHOW PROCEDURES LIKE 'sp_query_%' IN SCHEMA HACKATHON_DB.PROCEDURES;

-- Redeploy agents if missing
-- Run: cortex_agents/create_expert_agents.sql

-- Redeploy procedures if missing
-- Run: cortex_agents/create_agent_procedures.sql
```

## Dashboard Issues

### Page Won't Load

**Symptoms:**
- Blank page
- Spinner forever
- Error message

**Solutions:**

```python
# Check Streamlit logs
# In Snowflake UI: Navigate to app → View Logs

# Common issues:
# 1. Missing data
SELECT COUNT(*) FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW;

# 2. Warehouse suspended
ALTER WAREHOUSE STREAMLIT_WH RESUME;

# 3. Permission issues
GRANT SELECT ON ALL VIEWS IN SCHEMA HACKATHON_DB.ANALYTICS 
TO ROLE STREAMLIT_USER;

# Refresh the page
# Clear browser cache if needed
```

### Slow Dashboard Performance

**Symptoms:**
- Queries take >10 seconds
- Dashboard feels sluggish
- Timeout errors

**Solutions:**

```sql
-- Check warehouse size
SHOW WAREHOUSES;

-- Increase Streamlit warehouse
ALTER WAREHOUSE STREAMLIT_WH SET WAREHOUSE_SIZE = 'MEDIUM';

-- Enable result caching
ALTER SESSION SET USE_CACHED_RESULT = TRUE;

-- Check for slow queries
SELECT 
    query_text,
    execution_time / 1000 as seconds,
    warehouse_name
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE warehouse_name = 'STREAMLIT_WH'
AND execution_time > 10000
ORDER BY start_time DESC
LIMIT 10;
```

### Map Not Displaying

**Symptoms:**
- Geo Analysis page shows no map
- "No data" message
- Map is blank

**Solutions:**

```sql
-- Check heatmap view has data
SELECT COUNT(*) FROM HACKATHON_DB.ANALYTICS.HEATMAP_DTC_BY_STATE;

-- Verify state abbreviations are valid
SELECT DISTINCT state_abbreviation 
FROM HACKATHON_DB.ANALYTICS.HEATMAP_DTC_BY_STATE;

-- Check for NULL values
SELECT COUNT(*) 
FROM HACKATHON_DB.ANALYTICS.HEATMAP_DTC_BY_STATE
WHERE state_abbreviation IS NULL;
```

## ML Model Issues

### Model Training Fails

**Symptoms:**
- `Model training error`
- `Insufficient data`
- `Feature not found`

**Solutions:**

```sql
-- Check feature tables have data
SELECT COUNT(*) FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED;
-- Should be > 100

SELECT COUNT(*) FROM HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES_ENHANCED;
-- Should be > 10

-- Verify features exist
DESCRIBE TABLE HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED;

-- Check for NULL values
SELECT 
    COUNT(*) as total_rows,
    COUNT(dtc_count) as non_null_dtc,
    COUNT(avg_temp_f) as non_null_temp
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED;

-- Retrain model
CALL HACKATHON_DB.PROCEDURES.sp_train_anomaly_model();
```

### Predictions Look Wrong

**Symptoms:**
- Forecast values are unrealistic
- All predictions are the same
- Confidence intervals are too wide

**Solutions:**

```sql
-- Check training data quality
SELECT 
    MIN(weekly_dtc_total) as min_dtc,
    MAX(weekly_dtc_total) as max_dtc,
    AVG(weekly_dtc_total) as avg_dtc,
    STDDEV(weekly_dtc_total) as stddev_dtc
FROM HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES_ENHANCED;

-- Verify forecast table
SELECT * FROM HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE
ORDER BY forecast_date DESC
LIMIT 10;

-- Check for data drift
-- Compare recent data to training data
SELECT 
    DATE_TRUNC('month', week_start) as month,
    AVG(weekly_dtc_total) as avg_failures
FROM HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES_ENHANCED
GROUP BY month
ORDER BY month DESC;

-- Retrain with fresh data
CALL HACKATHON_DB.PROCEDURES.sp_train_forecast_model();
```

## Task & Alert Issues

### Tasks Not Running

**Symptoms:**
- Tasks show as SUSPENDED
- No new data in output tables
- Scheduled time passed but no execution

**Solutions:**

```sql
-- Check task status
SHOW TASKS IN SCHEMA HACKATHON_DB.ANALYTICS;

-- Resume tasks
ALTER TASK HACKATHON_DB.ANALYTICS.refresh_daily_features RESUME;
ALTER TASK HACKATHON_DB.ANALYTICS.run_anomaly_detection RESUME;
ALTER TASK HACKATHON_DB.ANALYTICS.run_weekly_forecast RESUME;

-- Check task history
SELECT *
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
    TASK_NAME => 'REFRESH_DAILY_FEATURES',
    SCHEDULED_TIME_RANGE_START => DATEADD(day, -7, CURRENT_TIMESTAMP())
))
ORDER BY scheduled_time DESC;

-- Check for errors
SELECT 
    name,
    state,
    error_code,
    error_message
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY())
WHERE error_code IS NOT NULL
ORDER BY scheduled_time DESC
LIMIT 10;
```

### Alerts Not Firing

**Symptoms:**
- No email notifications
- Alert shows as SUSPENDED
- Critical anomalies exist but no alert

**Solutions:**

```sql
-- Check alert status
SHOW ALERTS IN SCHEMA HACKATHON_DB.ANALYTICS;

-- Resume alert
ALTER ALERT HACKATHON_DB.ANALYTICS.critical_anomaly_alert RESUME;

-- Check alert history
SELECT *
FROM TABLE(INFORMATION_SCHEMA.ALERT_HISTORY(
    ALERT_NAME => 'CRITICAL_ANOMALY_ALERT',
    SCHEDULED_TIME_RANGE_START => DATEADD(day, -1, CURRENT_TIMESTAMP())
))
ORDER BY scheduled_time DESC;

-- Verify condition is met
SELECT COUNT(*) 
FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
WHERE severity = 'CRITICAL'
AND detected_at > DATEADD(minute, -5, CURRENT_TIMESTAMP());

-- Check email integration
-- Verify SYSTEM$SEND_EMAIL is configured
```

## Performance Issues

### High Credit Consumption

**Symptoms:**
- Credits depleting quickly
- Unexpected costs
- Warehouses running constantly

**Solutions:**

```sql
-- Check warehouse usage
SELECT 
    warehouse_name,
    SUM(credits_used) as total_credits,
    COUNT(*) as query_count
FROM SNOWFLAKE.ACCOUNT_USAGE.WAREHOUSE_METERING_HISTORY
WHERE start_time > DATEADD(day, -7, CURRENT_TIMESTAMP())
GROUP BY warehouse_name
ORDER BY total_credits DESC;

-- Reduce warehouse sizes
ALTER WAREHOUSE COMPUTE_WH SET WAREHOUSE_SIZE = 'XSMALL';
ALTER WAREHOUSE STREAMLIT_WH SET WAREHOUSE_SIZE = 'XSMALL';

-- Aggressive auto-suspend
ALTER WAREHOUSE COMPUTE_WH SET AUTO_SUSPEND = 60;
ALTER WAREHOUSE STREAMLIT_WH SET AUTO_SUSPEND = 60;

-- Check for runaway queries
SELECT 
    query_text,
    execution_time / 1000 as seconds,
    credits_used_cloud_services
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE execution_time > 60000  -- 1 minute
ORDER BY start_time DESC
LIMIT 20;
```

### Slow Queries

**Symptoms:**
- Queries take minutes instead of seconds
- Dashboard times out
- Users complaining about performance

**Solutions:**

```sql
-- Identify slow queries
SELECT 
    query_text,
    execution_time / 1000 as seconds,
    rows_produced,
    bytes_scanned
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE execution_time > 10000
ORDER BY execution_time DESC
LIMIT 10;

-- Add clustering keys
ALTER TABLE HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
CLUSTER BY (event_date, supplier_id);

-- Enable result caching
ALTER SESSION SET USE_CACHED_RESULT = TRUE;

-- Increase warehouse size temporarily
ALTER WAREHOUSE COMPUTE_WH SET WAREHOUSE_SIZE = 'LARGE';

-- Optimize views
-- Replace complex views with materialized tables
```

## Data Quality Issues

### Missing Data

**Symptoms:**
- Row counts lower than expected
- NULL values in critical columns
- Gaps in time series

**Solutions:**

```sql
-- Check for NULLs
SELECT 
    COUNT(*) as total_rows,
    COUNT(supplier_id) as non_null_supplier,
    COUNT(battery_type_id) as non_null_battery,
    COUNT(dtc_count) as non_null_dtc
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED;

-- Find gaps in dates
SELECT 
    event_date,
    LAG(event_date) OVER (ORDER BY event_date) as prev_date,
    DATEDIFF(day, LAG(event_date) OVER (ORDER BY event_date), event_date) as gap_days
FROM (
    SELECT DISTINCT event_date 
    FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
)
WHERE gap_days > 1;

-- Reload data if needed
-- Check source CSV files
-- Re-run data loading scripts
```

### Duplicate Data

**Symptoms:**
- Row counts higher than expected
- Duplicate records in results
- Incorrect aggregations

**Solutions:**

```sql
-- Check for duplicates
SELECT 
    event_date,
    supplier_id,
    battery_type_id,
    COUNT(*) as duplicate_count
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
GROUP BY event_date, supplier_id, battery_type_id
HAVING COUNT(*) > 1;

-- Remove duplicates
CREATE OR REPLACE TABLE HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED AS
SELECT DISTINCT * 
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED;

-- Add unique constraint
ALTER TABLE HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
ADD CONSTRAINT unique_daily_features 
UNIQUE (event_date, supplier_id, battery_type_id);
```

## Getting More Help

### Check Logs

```sql
-- Query history
SELECT * FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE user_name = CURRENT_USER()
ORDER BY start_time DESC
LIMIT 100;

-- Task history
SELECT * FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY())
ORDER BY scheduled_time DESC
LIMIT 100;

-- Agent response logs
SELECT * FROM HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG
ORDER BY created_at DESC
LIMIT 100;
```

### Useful Commands

```sql
-- System status
SELECT CURRENT_ACCOUNT();
SELECT CURRENT_USER();
SELECT CURRENT_ROLE();
SELECT CURRENT_WAREHOUSE();
SELECT CURRENT_DATABASE();
SELECT CURRENT_SCHEMA();

-- Resource usage
SHOW WAREHOUSES;
SHOW DATABASES;
SHOW SCHEMAS;
SHOW TABLES;
SHOW VIEWS;
SHOW PROCEDURES;
SHOW TASKS;
SHOW ALERTS;
SHOW AGENTS;

-- Permissions
SHOW GRANTS TO ROLE STREAMLIT_USER;
SHOW GRANTS ON DATABASE HACKATHON_DB;
```

### Still Stuck?

1. Check Snowflake documentation
2. Review error messages carefully
3. Search Snowflake community forums
4. Open an issue on GitHub
5. Check system status: status.snowflake.com

---

**Pro Tip:** Most issues are permissions or data-related. Always check:
1. Do I have the right role?
2. Does the data exist?
3. Is the warehouse running?
