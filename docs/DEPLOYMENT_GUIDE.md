# Deployment Guide

Getting the Automotive Intelligence Platform up and running in your Snowflake account.

## Prerequisites

You'll need:
- Snowflake account (trial works fine)
- Snowflake CLI installed (`pip install snowflake-cli-labs`)
- Python 3.8+
- About 30-45 minutes for first-time setup

## Quick Deploy (5 minutes)

If you know what you're doing:

```bash
# Clone and navigate
git clone https://github.com/your-org/automotive-intelligence-platform.git
cd automotive-intelligence-platform

# Configure connection
snow connection add

# Deploy database objects
snow sql -f deployment/deploy_all.sql

# Deploy Streamlit app
cd streamlit_app
snow streamlit deploy

# Get your app URL
snow streamlit get-url
```

Done! Open the URL and start exploring.

## Detailed Steps

### 1. Set Up Snowflake Connection

```bash
snow connection add --connection myconn

# You'll be prompted for:
# - Account (e.g., abc12345.us-east-1)
# - Username
# - Password
# - Database: HACKATHON_DB
# - Schema: ANALYTICS
# - Warehouse: COMPUTE_WH
# - Role: ACCOUNTADMIN

# Test it
snow connection test --connection myconn
```

### 2. Create Database Structure

```sql
-- Run in Snowflake UI or via CLI
USE ROLE ACCOUNTADMIN;

-- Database and schemas
CREATE DATABASE IF NOT EXISTS HACKATHON_DB;
CREATE SCHEMA IF NOT EXISTS HACKATHON_DB.DATASETS;
CREATE SCHEMA IF NOT EXISTS HACKATHON_DB.ANALYTICS;
CREATE SCHEMA IF NOT EXISTS HACKATHON_DB.ML_MODELS;
CREATE SCHEMA IF NOT EXISTS HACKATHON_DB.PROCEDURES;

-- Warehouses
CREATE WAREHOUSE IF NOT EXISTS COMPUTE_WH
    WAREHOUSE_SIZE = 'SMALL'
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE;

CREATE WAREHOUSE IF NOT EXISTS STREAMLIT_WH
    WAREHOUSE_SIZE = 'SMALL'
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE;

CREATE WAREHOUSE IF NOT EXISTS ML_WH
    WAREHOUSE_SIZE = 'MEDIUM'
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE;
```

### 3. Load Your Data

You'll need CSV files with battery failure data. The schema expects:
- Battery telemetry data
- Supplier information
- Weather data
- DTC error codes
- Vehicle information

```bash
# Create stage
snow sql -q "CREATE STAGE IF NOT EXISTS HACKATHON_DB.DATASETS.HACKATHON_STAGE;"

# Upload your CSV files
snow sql -q "PUT file://your_data.csv @HACKATHON_DB.DATASETS.HACKATHON_STAGE;"

# Load into tables
snow sql -f deployment/create_base_tables.sql
```

### 4. Deploy Analytics Layer

```bash
# Create views and feature tables
snow sql -f deployment/create_analytics_views.sql
cd ml_models
snow sql -f optimized_feature_tables.sql
```

This creates:
- Master view joining all data
- Daily and weekly feature tables
- Analytics views for dashboards

### 5. Deploy ML Models

```bash
# From ml_models directory
snow sql -f update_ml_models.sql
```

Creates:
- Anomaly detection model
- 30-day forecasting model
- DTC severity classifier

### 6. Deploy Snowpark Procedures

```bash
cd snowpark_procedures
python deploy_enhanced_procedures.py
```

These procedures handle:
- Feature engineering
- Model training
- Anomaly detection
- Forecast generation

### 7. Deploy AI Agents

```bash
# Upload semantic models
cd semantic_models
snow sql -q "PUT file://quality_monitoring.yaml @HACKATHON_DB.DATASETS.HACKATHON_STAGE/semantic_models/;"
snow sql -q "PUT file://root_cause.yaml @HACKATHON_DB.DATASETS.HACKATHON_STAGE/semantic_models/;"
snow sql -q "PUT file://predictive.yaml @HACKATHON_DB.DATASETS.HACKATHON_STAGE/semantic_models/;"

# Create agents
cd cortex_agents
snow sql -f create_expert_agents.sql
snow sql -f create_agent_procedures.sql
```

### 8. Set Up Automation

```bash
cd automation
snow sql -f create_tasks.sql
snow sql -f create_alerts.sql

# Resume tasks
snow sql -q "ALTER TASK HACKATHON_DB.ANALYTICS.refresh_daily_features RESUME;"
snow sql -q "ALTER TASK HACKATHON_DB.ANALYTICS.run_anomaly_detection RESUME;"
snow sql -q "ALTER TASK HACKATHON_DB.ANALYTICS.run_weekly_forecast RESUME;"
```

### 9. Deploy Streamlit Dashboard

```bash
cd streamlit_app

# Deploy to Snowflake
snow streamlit deploy \
  --database HACKATHON_DB \
  --schema ANALYTICS \
  --name automotive_intelligence_app \
  --warehouse STREAMLIT_WH

# Get URL
snow streamlit get-url \
  --database HACKATHON_DB \
  --schema ANALYTICS \
  --name automotive_intelligence_app
```

### 10. Verify Everything Works

```sql
-- Check data loaded
SELECT COUNT(*) FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW;
-- Should see your telemetry data

-- Check features generated
SELECT COUNT(*) FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED;
-- Should see daily aggregations

-- Test an agent
CALL HACKATHON_DB.PROCEDURES.sp_query_quality_agent(
    'Which suppliers show abnormal failure patterns?'
);
-- Should get specific supplier names
```

## Configuration

### Warehouse Sizing

Adjust based on your data volume:

```sql
-- Small dataset (<1M rows)
ALTER WAREHOUSE COMPUTE_WH SET WAREHOUSE_SIZE = 'XSMALL';

-- Medium dataset (1M-10M rows)
ALTER WAREHOUSE COMPUTE_WH SET WAREHOUSE_SIZE = 'SMALL';

-- Large dataset (>10M rows)
ALTER WAREHOUSE COMPUTE_WH SET WAREHOUSE_SIZE = 'MEDIUM';
```

### Task Schedules

Change when things run:

```sql
-- Daily refresh at 6 AM UTC instead of 2 AM
ALTER TASK refresh_daily_features SET SCHEDULE = 'USING CRON 0 6 * * * UTC';

-- Weekly forecast on Monday instead of Sunday
ALTER TASK run_weekly_forecast SET SCHEDULE = 'USING CRON 0 3 * * 1 UTC';
```

## Troubleshooting

### Connection Issues

```bash
# Verify connection
snow connection test

# Re-add if needed
snow connection add --force
```

### Deployment Fails

```bash
# Check you're in the right directory
pwd

# Verify files exist
ls -la

# Try with debug output
snow streamlit deploy --debug
```

### Agent Returns Generic Responses

```sql
-- Check data exists
SELECT COUNT(*) FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG;

-- Verify semantic models uploaded
LIST @HACKATHON_DB.DATASETS.HACKATHON_STAGE/semantic_models/;

-- Test procedure directly
CALL HACKATHON_DB.PROCEDURES.sp_query_quality_agent('test query');
```

### Slow Performance

```sql
-- Check warehouse size
SHOW WAREHOUSES;

-- Increase if needed
ALTER WAREHOUSE COMPUTE_WH SET WAREHOUSE_SIZE = 'MEDIUM';

-- Check query history for slow queries
SELECT * FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE EXECUTION_TIME > 10000  -- 10 seconds
ORDER BY START_TIME DESC
LIMIT 10;
```

## Next Steps

After deployment:
1. Test all dashboard pages
2. Try the example queries with AI agents
3. Review the [Agent Usage Guide](AGENT_USAGE.md)
4. Check out the [Architecture docs](ARCHITECTURE.md)

## Common Issues

**"Insufficient privileges"** - Make sure you're using ACCOUNTADMIN role

**"Table not found"** - Verify you ran all deployment scripts in order

**"Warehouse suspended"** - Resume it: `ALTER WAREHOUSE COMPUTE_WH RESUME;`

**"Streamlit app not found"** - Check you deployed to correct database/schema

For more help, see [TROUBLESHOOTING.md](TROUBLESHOOTING.md)

---

**Estimated Time:** 30-45 minutes first time, 10-15 minutes after that

**Questions?** Open an issue on GitHub
