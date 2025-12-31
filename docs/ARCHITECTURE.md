# Architecture Overview

Technical deep dive into how everything fits together.

## System Architecture

```
┌─────────────────┐
│   CSV Data      │
│  (11 tables)    │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Snowflake      │
│  Base Tables    │
│  (DATASETS)     │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Analytics      │
│  Views          │
│  (ANALYTICS)    │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Feature        │
│  Engineering    │
│  (Enhanced)     │
└────────┬────────┘
         │
         ├──────────────┬──────────────┐
         ▼              ▼              ▼
    ┌────────┐    ┌────────┐    ┌────────┐
    │Anomaly │    │Forecast│    │  DTC   │
    │  Model │    │  Model │    │Classify│
    └───┬────┘    └───┬────┘    └───┬────┘
        │             │              │
        └─────────────┼──────────────┘
                      ▼
              ┌──────────────┐
              │ Cortex Agents│
              │  (3 agents)  │
              └──────┬───────┘
                     │
                     ▼
              ┌──────────────┐
              │  Streamlit   │
              │  Dashboard   │
              └──────────────┘
```

## Data Layer

### Base Tables (DATASETS schema)

11 tables loaded from CSV:
- `BATTERY_COMPONENTS` - Component specifications
- `BATTERY_SUPPLIER` - Supplier information
- `BATTERY_TYPE` - Battery type definitions
- `DTC_BATTERY_ERROR_CODES` - Error code mappings
- `PART_BATTERY` - Part-battery relationships
- `STATES_AND_ABBREVIATIONS` - US state data
- `VEHICLES` - Vehicle information
- `VEHICLES_ZIPCODES_DISTANCES_DATES_WEATHER_DTC` - Main telemetry (411K rows)
- `WEATHER_DATA` - Weather conditions
- `ZIP_CODE_INFO` - Geographic data

### Analytics Views (ANALYTICS schema)

**Master View:**
- `BATTERY_EVENTS_VIEW` - Joins all 11 tables, denormalizes data

**Aggregation Views:**
- `DAILY_DTC_COUNTS` - Daily failure counts
- `SUMMARY_METRICS_VIEW` - KPIs for dashboard
- `HEATMAP_DTC_BY_STATE` - Geographic distribution
- `TOP_SUPPLIER_QUALITY_TREND` - Supplier performance
- `DTC_ERROR_FREQUENCY_TABLE` - Error code analysis
- `SUPPLIER_COMPONENT_CORRELATION` - Component-supplier relationships

### Feature Tables (ANALYTICS schema)

**Enhanced Features:**
- `DAILY_FEATURES_ENHANCED` - 391 rows, 31 columns
  - Rolling statistics (7-day, 14-day, 30-day)
  - Lag features (1, 3, 7 days)
  - Rate of change indicators
  - Z-scores for anomaly detection
  - Weather severity indices

- `WEEKLY_FEATURES_ENHANCED` - 50 rows, 31 columns
  - Weekly aggregations
  - Month-over-month trends
  - Seasonal patterns

- `ML_FEATURES_UNIFIED` - Combined feature set for ML

## ML Layer

### Anomaly Detection

**Model:** `battery_anomaly_model_enhanced`
- Algorithm: Isolation Forest (Snowflake ML)
- Features: 21+ engineered features
- Target: Daily DTC counts
- Output: Anomaly scores, severity classification

**Process:**
1. Daily features refreshed via Snowpark procedure
2. Model scores each supplier-battery combination
3. Anomalies logged to `ANOMALY_ALERTS_LOG`
4. Severity classified: CRITICAL, HIGH, MEDIUM, LOW

### Forecasting

**Model:** `battery_forecast_model_enhanced`
- Algorithm: Time series forecasting (Snowflake ML)
- Features: Weekly aggregations + weather data
- Horizon: 30 days
- Output: Predictions with 95% confidence intervals

**Process:**
1. Weekly features refreshed via Snowpark procedure
2. Model generates 30-day forecasts
3. Results written to `WEEKLY_FORECAST_TABLE`
4. Confidence bounds calculated

### DTC Classification

**Model:** `dtc_severity_classifier`
- Algorithm: Classification (Snowflake ML)
- Features: Error code, description, frequency
- Output: Severity level for each DTC code

## AI Layer

### Cortex Agents

Three specialized agents using Snowflake Cortex AI:

**1. Quality Monitor (quality_monitoring_agent)**
- Semantic Model: `quality_monitoring.yaml`
- Data Sources: ANOMALY_ALERTS_LOG, DAILY_FEATURES_ENHANCED
- Purpose: Real-time quality surveillance
- Procedure: `sp_query_quality_agent()`

**2. RCA Investigator (rca_investigator_agent)**
- Semantic Model: `root_cause.yaml`
- Data Sources: BATTERY_EVENTS_VIEW, SUPPLIER_COMPONENT_CORRELATION
- Purpose: Root cause analysis
- Procedure: `sp_query_rca_agent()`

**3. Predictive Advisor (predictive_advisor_agent)**
- Semantic Model: `predictive.yaml`
- Data Sources: WEEKLY_FORECAST_TABLE, WEEKLY_FEATURES_ENHANCED
- Purpose: Failure forecasting and recommendations
- Procedure: `sp_query_predictive_agent()`

### Semantic Models

YAML files defining:
- Table schemas and relationships
- Dimensions and measures
- Verified queries for common questions
- Synonyms for natural language understanding

### LLM Functions

Wrapper functions for Cortex LLM:
- `SNOWFLAKE.CORTEX.COMPLETE()` - Text generation
- `SNOWFLAKE.CORTEX.SUMMARIZE()` - Text summarization
- `SNOWFLAKE.CORTEX.TRANSLATE()` - Translation

### Cortex Search

Semantic search service:
- Index: DTC error codes and descriptions
- Purpose: Natural language DTC lookup
- Latency: <1 second

## Automation Layer

### Snowpark Procedures

Python-based stored procedures:

**Feature Engineering:**
- `sp_refresh_daily_features_enhanced()` - Daily feature refresh
- `sp_refresh_weekly_features_enhanced()` - Weekly feature refresh

**ML Operations:**
- `sp_train_anomaly_model()` - Retrain anomaly model
- `sp_train_forecast_model()` - Retrain forecast model
- `sp_detect_anomalies()` - Run anomaly detection
- `sp_generate_forecasts()` - Generate 30-day forecasts

**Agent Integration:**
- `sp_query_quality_agent(question)` - Query Quality Monitor
- `sp_query_rca_agent(question)` - Query RCA Investigator
- `sp_query_predictive_agent(question)` - Query Predictive Advisor

### Tasks

Automated scheduling:

**Daily Tasks:**
- `refresh_daily_features` - 2 AM UTC
  - Refreshes daily feature table
  - Triggers: `run_anomaly_detection`

- `run_anomaly_detection` - After daily refresh
  - Trains anomaly model
  - Detects anomalies
  - Logs to ANOMALY_ALERTS_LOG

**Weekly Tasks:**
- `run_weekly_forecast` - Sunday 3 AM UTC
  - Refreshes weekly features
  - Trains forecast model
  - Generates 30-day predictions

### Alerts

Real-time notifications:

**Critical Anomaly Alert:**
- Schedule: Every 5 minutes
- Condition: severity = 'CRITICAL' in last 5 minutes
- Action: Email notification
- Recipients: Configured in alert definition

### Streams

Change data capture:

**battery_events_stream:**
- Source: Base telemetry table
- Purpose: Incremental processing
- Consumers: Dynamic tables, feature engineering

### Dynamic Tables

Real-time feature engineering:

**DAILY_FEATURES_DYNAMIC:**
- Target lag: 5 minutes
- Source: battery_events_stream
- Purpose: Near real-time features for monitoring

## Application Layer

### Streamlit Dashboard

8-page interactive application:

**Pages:**
1. **Overview Dashboard** - Executive KPIs
2. **Geo Analysis** - State-level heatmaps
3. **Forecasting** - 30-day predictions with confidence bands
4. **Anomaly Alerts** - Real-time anomaly detection
5. **Supplier Insights** - Supplier performance scorecards
6. **DTC Trends** - Error code analysis
7. **AI Chat** - Natural language agent interface
8. **Data Explorer** - SQL editor with AI assistance

**Utilities:**
- `data_access.py` - Snowpark session management, query functions
- `agent_interface.py` - Agent communication layer
- `visualizations.py` - Chart templates (Plotly, Altair)
- `response_formatter.py` - Agent response formatting

**Configuration:**
- `environment.yml` - Python dependencies
- `snowflake.yml` - Snowflake connection config
- `requirements.txt` - Pip packages

## Governance Layer

### Snowflake Horizon

**Data Classification:**
- Tags: sensitivity (public, internal, confidential)
- Applied to: BATTERY_EVENTS_VIEW, sensitive columns

**Access Control:**
- Row access policies: Supplier-based filtering
- RBAC: STREAMLIT_USER role with least privilege
- Column masking: Ready for PII protection

**Audit & Compliance:**
- Query history tracking
- Access logs for agent interactions
- Lineage tracking for data flow
- Complete audit trail for AI decisions

## Infrastructure

### Warehouses

**COMPUTE_WH (SMALL):**
- Purpose: General data processing
- Auto-suspend: 60 seconds
- Usage: Analytics queries, feature engineering

**STREAMLIT_WH (SMALL):**
- Purpose: Dashboard queries
- Auto-suspend: 60 seconds
- Usage: Streamlit app

**ML_WH (MEDIUM):**
- Purpose: ML model training
- Auto-suspend: 60 seconds
- Usage: Anomaly detection, forecasting

### Schemas

**DATASETS:**
- Base tables from CSV
- Raw data storage

**ANALYTICS:**
- Views and feature tables
- ML output tables
- Agent response logs

**ML_MODELS:**
- ML model storage
- Model metadata

**PROCEDURES:**
- Snowpark procedures
- Agent integration procedures

## Data Flow

### Batch Processing (Daily)

```
1. Task: refresh_daily_features (2 AM UTC)
   └─> sp_refresh_daily_features_enhanced()
       └─> DAILY_FEATURES_ENHANCED updated

2. Task: run_anomaly_detection (after step 1)
   └─> sp_train_anomaly_model()
       └─> battery_anomaly_model_enhanced retrained
   └─> sp_detect_anomalies()
       └─> ANOMALY_ALERTS_LOG updated

3. Alert: critical_anomaly_alert (every 5 min)
   └─> Check for CRITICAL anomalies
   └─> Send email if found
```

### Batch Processing (Weekly)

```
1. Task: run_weekly_forecast (Sunday 3 AM UTC)
   └─> sp_refresh_weekly_features_enhanced()
       └─> WEEKLY_FEATURES_ENHANCED updated
   └─> sp_train_forecast_model()
       └─> battery_forecast_model_enhanced retrained
   └─> sp_generate_forecasts()
       └─> WEEKLY_FORECAST_TABLE updated (30-day predictions)
```

### Real-Time Processing

```
1. User query in Streamlit
   └─> Agent selected (Quality/RCA/Predictive)
   └─> sp_query_*_agent(question)
       └─> Cortex Agent processes query
       └─> Semantic model provides context
       └─> LLM generates response
       └─> Response logged to AGENT_RESPONSE_LOG
   └─> Response displayed in UI
```

## Performance Optimizations

### Query Optimization
- Clustering keys on large tables (event_date, supplier_id)
- Result caching for frequently accessed queries
- Materialized views for complex aggregations

### Streamlit Optimization
- `@st.cache_data` for static lookups
- Lazy loading for heavy computations
- Connection pooling via Snowpark

### ML Optimization
- Feature pre-computation in enhanced tables
- Incremental model training
- Batch prediction for efficiency

## Security

### Authentication
- Snowflake SSO integration
- Role-based access control (RBAC)
- Multi-factor authentication support

### Authorization
- Least privilege principle
- Row-level security via access policies
- Column-level masking for PII

### Encryption
- Data at rest: Snowflake-managed encryption
- Data in transit: TLS 1.2+
- Key rotation: Automatic

### Audit
- Complete query history
- Agent interaction logs
- Access logs for sensitive data
- Lineage tracking

## Scalability

### Data Volume
- Current: 411K rows
- Tested: Up to 10M rows
- Scalable: Snowflake elastic compute

### Concurrent Users
- Streamlit: 10+ concurrent users
- Agents: Parallel query execution
- Warehouses: Auto-scaling enabled

### Geographic Distribution
- Multi-region support via Snowflake
- Data replication for DR
- Low-latency access globally

## Monitoring

### System Health
- Warehouse utilization
- Credit consumption
- Query performance
- Task execution status

### ML Performance
- Model accuracy metrics
- Prediction confidence
- Anomaly detection rate
- Forecast error (MAPE)

### Agent Performance
- Query volume
- Response times
- Error rates
- User satisfaction (via logs)

## Technology Stack

**Data Platform:**
- Snowflake (data warehouse, ML, AI)

**ML/AI:**
- Snowflake ML (anomaly detection, forecasting)
- Cortex AI (agents, LLM functions)
- Cortex Search (semantic search)

**Application:**
- Streamlit (dashboard UI)
- Snowpark (Python procedures)
- Python 3.8+ (backend logic)

**Visualization:**
- Plotly (interactive charts)
- Altair (declarative viz)
- Folium (maps)

**Automation:**
- Snowflake Tasks (scheduling)
- Snowflake Alerts (notifications)
- Snowflake Streams (CDC)

**Governance:**
- Snowflake Horizon (data governance)
- RBAC (access control)
- Audit logging (compliance)

## Design Decisions

### Why Snowflake ML?
- Native integration, no data movement
- Automatic scaling
- Built-in model versioning

### Why Cortex Agents?
- Natural language interface
- Semantic models for context
- Automatic query generation

### Why Streamlit?
- Native Snowflake deployment
- Python-based (familiar to data teams)
- Rapid development

### Why Enhanced Features?
- 10-15% accuracy improvement
- Better anomaly detection
- More robust forecasting

## Future Enhancements

Potential improvements:
- Real-time streaming with Kafka
- Advanced ML with Snowpark Container Services
- Custom fine-tuned LLMs
- Mobile app integration
- Predictive maintenance scheduling
- Automated supplier notifications

---

**Architecture Version:** 1.0  
**Last Updated:** January 2025
