# Automation

Scheduled tasks and alerts for the platform.

## Tasks

### Daily Tasks

**refresh_daily_features**
- Schedule: Daily at 2 AM UTC
- Purpose: Refresh daily feature table
- Warehouse: COMPUTE_WH
- Procedure: `sp_refresh_daily_features_enhanced()`

**run_anomaly_detection**
- Schedule: After `refresh_daily_features` completes
- Purpose: Train anomaly model and detect anomalies
- Warehouse: ML_WH
- Procedure: `sp_train_anomaly_model()`, `sp_detect_anomalies()`

### Weekly Tasks

**run_weekly_forecast**
- Schedule: Sunday at 3 AM UTC
- Purpose: Generate 30-day forecasts
- Warehouse: ML_WH
- Procedure: `sp_train_forecast_model()`, `sp_generate_forecasts()`

## Alerts

**critical_anomaly_alert**
- Schedule: Every 5 minutes
- Condition: severity = 'CRITICAL' in last 5 minutes
- Action: Email notification
- Purpose: Immediate notification of critical quality issues

## Setup

```bash
# Deploy tasks and alerts
snow sql -f create_tasks.sql
snow sql -f create_alerts.sql

# Resume tasks
snow sql -q "ALTER TASK HACKATHON_DB.ANALYTICS.refresh_daily_features RESUME;"
snow sql -q "ALTER TASK HACKATHON_DB.ANALYTICS.run_anomaly_detection RESUME;"
snow sql -q "ALTER TASK HACKATHON_DB.ANALYTICS.run_weekly_forecast RESUME;"

# Resume alert
snow sql -q "ALTER ALERT HACKATHON_DB.ANALYTICS.critical_anomaly_alert RESUME;"
```

## Monitoring

```sql
-- Check task status
SHOW TASKS IN SCHEMA HACKATHON_DB.ANALYTICS;

-- View task history
SELECT *
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
    SCHEDULED_TIME_RANGE_START => DATEADD(day, -7, CURRENT_TIMESTAMP())
))
ORDER BY scheduled_time DESC;

-- Check alert status
SHOW ALERTS IN SCHEMA HACKATHON_DB.ANALYTICS;

-- View alert history
SELECT *
FROM TABLE(INFORMATION_SCHEMA.ALERT_HISTORY(
    SCHEDULED_TIME_RANGE_START => DATEADD(day, -1, CURRENT_TIMESTAMP())
))
ORDER BY scheduled_time DESC;
```

## Customization

### Change Schedule

```sql
-- Run daily refresh at 6 AM instead of 2 AM
ALTER TASK refresh_daily_features 
SET SCHEDULE = 'USING CRON 0 6 * * * UTC';

-- Run weekly forecast on Monday instead of Sunday
ALTER TASK run_weekly_forecast 
SET SCHEDULE = 'USING CRON 0 3 * * 1 UTC';
```

### Change Warehouse

```sql
-- Use larger warehouse for ML tasks
ALTER TASK run_anomaly_detection 
SET WAREHOUSE = 'ML_WH_LARGE';
```

### Modify Alert Condition

```sql
-- Alert on HIGH severity instead of just CRITICAL
ALTER ALERT critical_anomaly_alert 
SET CONDITION = 
    EXISTS (
        SELECT 1 
        FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
        WHERE severity IN ('CRITICAL', 'HIGH')
        AND detected_at > DATEADD(minute, -5, CURRENT_TIMESTAMP())
    );
```

## Troubleshooting

### Task Not Running

```sql
-- Check if suspended
SHOW TASKS;

-- Resume if needed
ALTER TASK refresh_daily_features RESUME;

-- Check for errors
SELECT * FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY())
WHERE error_code IS NOT NULL
ORDER BY scheduled_time DESC;
```

### Alert Not Firing

```sql
-- Check if suspended
SHOW ALERTS;

-- Resume if needed
ALTER ALERT critical_anomaly_alert RESUME;

-- Verify condition
SELECT COUNT(*) 
FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
WHERE severity = 'CRITICAL'
AND detected_at > DATEADD(minute, -5, CURRENT_TIMESTAMP());
```

## Best Practices

1. **Monitor Task Execution**
   - Check task history regularly
   - Set up notifications for failures
   - Review execution times

2. **Optimize Schedules**
   - Run during off-peak hours
   - Avoid overlapping heavy tasks
   - Consider time zones

3. **Right-Size Warehouses**
   - Start small, scale up if needed
   - Use auto-suspend aggressively
   - Monitor credit consumption

4. **Test Before Production**
   - Test tasks manually first
   - Verify outputs are correct
   - Check for data quality issues

5. **Document Changes**
   - Keep track of schedule changes
   - Document custom configurations
   - Note any dependencies
