-- Snowflake Horizon governance setup
-- Data classification, access policies, and audit logging
-- Created: Dec 2024

-- Use ACCOUNTADMIN role for governance setup
USE ROLE ACCOUNTADMIN;
USE DATABASE HACKATHON_DB;

-- Data classification tags setup
-- Tags for sensitivity, PII, and data categories

-- Create sensitivity tag
CREATE TAG IF NOT EXISTS sensitivity
    ALLOWED_VALUES 'public', 'internal', 'confidential', 'restricted'
    COMMENT = 'Data sensitivity classification for governance';

-- Create PII tag
CREATE TAG IF NOT EXISTS contains_pii
    ALLOWED_VALUES 'yes', 'no'
    COMMENT = 'Indicates if data contains Personally Identifiable Information';

-- Create data_category tag
CREATE TAG IF NOT EXISTS data_category
    ALLOWED_VALUES 'telemetry', 'quality', 'supplier', 'forecast', 'agent_interaction'
    COMMENT = 'Category of data for governance and lineage';

-- Verify tags created
SHOW TAGS IN DATABASE HACKATHON_DB;

-- Apply sensitivity tags to tables
ALTER TABLE HACKATHON_DB.DATASETS.VEHICLES 
    SET TAG sensitivity = 'confidential', contains_pii = 'yes', data_category = 'telemetry';

ALTER TABLE HACKATHON_DB.DATASETS.VEHICLES_ZIPCODES_DISTANCES_DATES_WEATHER_DTC
    SET TAG sensitivity = 'confidential', contains_pii = 'yes', data_category = 'telemetry';

ALTER TABLE HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW
    SET TAG sensitivity = 'internal', contains_pii = 'no', data_category = 'telemetry';

ALTER TABLE HACKATHON_DB.ANALYTICS.DAILY_FEATURES
    SET TAG sensitivity = 'internal', contains_pii = 'no', data_category = 'quality';

ALTER TABLE HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES
    SET TAG sensitivity = 'internal', contains_pii = 'no', data_category = 'quality';

ALTER TABLE HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
    SET TAG sensitivity = 'internal', contains_pii = 'no', data_category = 'quality';

ALTER TABLE HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE
    SET TAG sensitivity = 'internal', contains_pii = 'no', data_category = 'forecast';

ALTER TABLE HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG
    SET TAG sensitivity = 'internal', contains_pii = 'no', data_category = 'agent_interaction';

ALTER TABLE HACKATHON_DB.DATASETS.BATTERY_SUPPLIER
    SET TAG sensitivity = 'confidential', contains_pii = 'no', data_category = 'supplier';

-- Apply tags to sensitive columns
ALTER TABLE HACKATHON_DB.DATASETS.VEHICLES 
    MODIFY COLUMN vin SET TAG sensitivity = 'restricted', contains_pii = 'yes';

ALTER TABLE HACKATHON_DB.DATASETS.ZIP_CODE_INFO
    MODIFY COLUMN zip_code SET TAG sensitivity = 'internal', contains_pii = 'no';

-- Query tagged objects
SELECT 
    tag_database,
    tag_schema,
    tag_name,
    tag_value,
    object_database,
    object_schema,
    object_name,
    column_name,
    domain
FROM SNOWFLAKE.ACCOUNT_USAGE.TAG_REFERENCES
WHERE tag_database = 'HACKATHON_DB'
ORDER BY object_name, column_name;

-- Row access policies for data security
-- Restricts supplier data by role

-- Create row access policy for supplier data
CREATE OR REPLACE ROW ACCESS POLICY supplier_access_policy
AS (supplier_id NUMBER) RETURNS BOOLEAN ->
    CASE
        -- ACCOUNTADMIN and SYSADMIN can see all data
        WHEN CURRENT_ROLE() IN ('ACCOUNTADMIN', 'SYSADMIN') THEN TRUE
        
        -- STREAMLIT_USER can see all data for dashboard
        WHEN CURRENT_ROLE() = 'STREAMLIT_USER' THEN TRUE
        
        -- SUPPLIER_USER can only see their own supplier data
        WHEN CURRENT_ROLE() = 'SUPPLIER_USER' THEN
            supplier_id IN (
                SELECT allowed_supplier_id 
                FROM HACKATHON_DB.ANALYTICS.USER_SUPPLIER_ACCESS
                WHERE user_name = CURRENT_USER()
            )
        
        -- Default: deny access
        ELSE FALSE
    END
    COMMENT = 'Row access policy to restrict supplier data by role';

-- Create user-supplier mapping table
CREATE TABLE IF NOT EXISTS HACKATHON_DB.ANALYTICS.USER_SUPPLIER_ACCESS (
    user_name VARCHAR,
    allowed_supplier_id NUMBER,
    granted_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
    granted_by VARCHAR DEFAULT CURRENT_USER()
);

-- Insert sample mappings (example)
INSERT INTO HACKATHON_DB.ANALYTICS.USER_SUPPLIER_ACCESS (user_name, allowed_supplier_id)
VALUES 
    ('supplier_user_1', 1),
    ('supplier_user_1', 2),
    ('supplier_user_2', 3);

-- Apply row access policy to tables
ALTER TABLE HACKATHON_DB.ANALYTICS.DAILY_FEATURES
    ADD ROW ACCESS POLICY supplier_access_policy ON (supplier_id);

ALTER TABLE HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES
    ADD ROW ACCESS POLICY supplier_access_policy ON (supplier_id);

ALTER TABLE HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
    ADD ROW ACCESS POLICY supplier_access_policy ON (supplier_id);

-- Verify row access policies
SHOW ROW ACCESS POLICIES IN DATABASE HACKATHON_DB;

-- Test row access policy (as different roles)
-- Switch to STREAMLIT_USER role
USE ROLE STREAMLIT_USER;
SELECT COUNT(*) as visible_records FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES;

-- Switch back to ACCOUNTADMIN
USE ROLE ACCOUNTADMIN;

-- Enable audit logging
-- Track all queries and data access

-- Query history is automatically enabled in Snowflake
-- Access QUERY_HISTORY view for audit trail

-- Create audit log view for governance
CREATE OR REPLACE VIEW HACKATHON_DB.ANALYTICS.AUDIT_LOG AS
SELECT 
    query_id,
    query_text,
    database_name,
    schema_name,
    user_name,
    role_name,
    warehouse_name,
    execution_status,
    error_code,
    error_message,
    start_time,
    end_time,
    total_elapsed_time / 1000 as execution_seconds,
    bytes_scanned,
    rows_produced,
    compilation_time / 1000 as compilation_seconds
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE database_name = 'HACKATHON_DB'
  AND start_time > DATEADD(day, -90, CURRENT_TIMESTAMP())
ORDER BY start_time DESC;

-- Create view for agent interaction audit
CREATE OR REPLACE VIEW HACKATHON_DB.ANALYTICS.AGENT_AUDIT_LOG AS
SELECT 
    timestamp,
    agent_name,
    user_question,
    interpreted_query,
    final_answer,
    LENGTH(final_answer) as response_length,
    CURRENT_USER() as audited_by,
    CURRENT_TIMESTAMP() as audit_timestamp
FROM HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG
ORDER BY timestamp DESC;

-- Create view for data access audit
CREATE OR REPLACE VIEW HACKATHON_DB.ANALYTICS.DATA_ACCESS_AUDIT AS
SELECT 
    query_id,
    user_name,
    role_name,
    query_text,
    start_time,
    execution_status,
    rows_produced,
    -- Extract table names from query
    REGEXP_SUBSTR(query_text, 'FROM\\s+([A-Z_]+\\.[A-Z_]+\\.[A-Z_]+)', 1, 1, 'i', 1) as accessed_table
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE database_name = 'HACKATHON_DB'
  AND query_type IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE')
  AND start_time > DATEADD(day, -30, CURRENT_TIMESTAMP())
ORDER BY start_time DESC;

-- Create view for ML model access audit
CREATE OR REPLACE VIEW HACKATHON_DB.ANALYTICS.ML_MODEL_AUDIT AS
SELECT 
    query_id,
    user_name,
    role_name,
    query_text,
    start_time,
    execution_status
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE database_name = 'HACKATHON_DB'
  AND (
      query_text ILIKE '%SNOWFLAKE.ML%'
      OR query_text ILIKE '%CORTEX%'
      OR query_text ILIKE '%AGENT%'
  )
  AND start_time > DATEADD(day, -30, CURRENT_TIMESTAMP())
ORDER BY start_time DESC;

-- Set up lineage tracking (automatic in Snowflake)
-- Query lineage information
SELECT 
    downstream_table_name,
    upstream_table_name,
    upstream_table_domain
FROM SNOWFLAKE.ACCOUNT_USAGE.OBJECT_DEPENDENCIES
WHERE downstream_table_domain = 'TABLE'
  AND downstream_table_name LIKE 'HACKATHON_DB%'
ORDER BY downstream_table_name;

-- Additional governance features
-- Data quality and user activity monitoring

-- Create data quality monitoring view
CREATE OR REPLACE VIEW HACKATHON_DB.ANALYTICS.DATA_QUALITY_MONITOR AS
SELECT 
    table_catalog as database_name,
    table_schema as schema_name,
    table_name,
    row_count,
    bytes,
    last_altered,
    DATEDIFF(day, last_altered, CURRENT_TIMESTAMP()) as days_since_update
FROM SNOWFLAKE.ACCOUNT_USAGE.TABLES
WHERE table_catalog = 'HACKATHON_DB'
  AND table_type = 'BASE TABLE'
ORDER BY last_altered DESC;

-- Create user activity monitoring view
CREATE OR REPLACE VIEW HACKATHON_DB.ANALYTICS.USER_ACTIVITY_MONITOR AS
SELECT 
    user_name,
    role_name,
    DATE_TRUNC('day', start_time) as activity_date,
    COUNT(*) as query_count,
    SUM(total_elapsed_time) / 1000 as total_execution_seconds,
    SUM(bytes_scanned) / 1024 / 1024 / 1024 as total_gb_scanned
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE database_name = 'HACKATHON_DB'
  AND start_time > DATEADD(day, -30, CURRENT_TIMESTAMP())
GROUP BY user_name, role_name, DATE_TRUNC('day', start_time)
ORDER BY activity_date DESC, query_count DESC;

-- Create security monitoring view
CREATE OR REPLACE VIEW HACKATHON_DB.ANALYTICS.SECURITY_MONITOR AS
SELECT 
    event_timestamp,
    user_name,
    client_ip,
    reported_client_type,
    first_authentication_factor,
    second_authentication_factor,
    is_success,
    error_code,
    error_message
FROM SNOWFLAKE.ACCOUNT_USAGE.LOGIN_HISTORY
WHERE event_timestamp > DATEADD(day, -30, CURRENT_TIMESTAMP())
ORDER BY event_timestamp DESC;

-- Governance dashboard queries
-- Summary views for compliance reporting

-- Query 1: Data Classification Summary
SELECT 
    tag_value as sensitivity_level,
    COUNT(DISTINCT object_name) as object_count,
    LISTAGG(DISTINCT object_name, ', ') WITHIN GROUP (ORDER BY object_name) as objects
FROM SNOWFLAKE.ACCOUNT_USAGE.TAG_REFERENCES
WHERE tag_name = 'SENSITIVITY'
  AND tag_database = 'HACKATHON_DB'
GROUP BY tag_value
ORDER BY 
    CASE tag_value
        WHEN 'restricted' THEN 1
        WHEN 'confidential' THEN 2
        WHEN 'internal' THEN 3
        WHEN 'public' THEN 4
    END;

-- Query 2: Recent Data Access by Sensitivity
SELECT 
    t.tag_value as sensitivity_level,
    q.user_name,
    q.role_name,
    COUNT(*) as access_count,
    MAX(q.start_time) as last_access
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY q
JOIN SNOWFLAKE.ACCOUNT_USAGE.TAG_REFERENCES t
    ON q.database_name = t.object_database
    AND q.schema_name = t.object_schema
WHERE q.database_name = 'HACKATHON_DB'
  AND t.tag_name = 'SENSITIVITY'
  AND q.start_time > DATEADD(day, -7, CURRENT_TIMESTAMP())
GROUP BY t.tag_value, q.user_name, q.role_name
ORDER BY sensitivity_level, access_count DESC;

-- Query 3: Agent Interaction Audit Summary
SELECT 
    agent_name,
    COUNT(*) as total_interactions,
    COUNT(DISTINCT user_question) as unique_questions,
    AVG(LENGTH(final_answer)) as avg_response_length,
    MIN(timestamp) as first_interaction,
    MAX(timestamp) as last_interaction
FROM HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG
WHERE timestamp > DATEADD(day, -30, CURRENT_TIMESTAMP())
GROUP BY agent_name
ORDER BY total_interactions DESC;

-- Query 4: Data Lineage Summary
SELECT 
    downstream_table_name as target_table,
    COUNT(DISTINCT upstream_table_name) as source_count,
    LISTAGG(DISTINCT upstream_table_name, ' -> ') WITHIN GROUP (ORDER BY upstream_table_name) as data_flow
FROM SNOWFLAKE.ACCOUNT_USAGE.OBJECT_DEPENDENCIES
WHERE downstream_table_name LIKE 'HACKATHON_DB%'
GROUP BY downstream_table_name
ORDER BY source_count DESC;

-- Query 5: Compliance Report
SELECT 
    'Total Tables' as metric,
    COUNT(*) as value
FROM SNOWFLAKE.ACCOUNT_USAGE.TABLES
WHERE table_catalog = 'HACKATHON_DB'
  AND table_type = 'BASE TABLE'

UNION ALL

SELECT 
    'Tables with Sensitivity Tags' as metric,
    COUNT(DISTINCT object_name) as value
FROM SNOWFLAKE.ACCOUNT_USAGE.TAG_REFERENCES
WHERE tag_database = 'HACKATHON_DB'
  AND tag_name = 'SENSITIVITY'

UNION ALL

SELECT 
    'Tables with Row Access Policies' as metric,
    COUNT(*) as value
FROM SNOWFLAKE.ACCOUNT_USAGE.POLICY_REFERENCES
WHERE ref_database_name = 'HACKATHON_DB'
  AND policy_kind = 'ROW_ACCESS_POLICY'

UNION ALL

SELECT 
    'Agent Interactions Logged' as metric,
    COUNT(*) as value
FROM HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG
WHERE timestamp > DATEADD(day, -30, CURRENT_TIMESTAMP())

UNION ALL

SELECT 
    'Queries Audited (30 days)' as metric,
    COUNT(*) as value
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE database_name = 'HACKATHON_DB'
  AND start_time > DATEADD(day, -30, CURRENT_TIMESTAMP());

-- Governance alerts for security monitoring

-- Alert for unauthorized access attempts
CREATE OR REPLACE ALERT unauthorized_access_alert
    WAREHOUSE = COMPUTE_WH
    SCHEDULE = '15 MINUTE'
    IF (EXISTS (
        SELECT 1
        FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
        WHERE database_name = 'HACKATHON_DB'
          AND execution_status = 'FAIL'
          AND error_code IN ('1063', '2003', '2043')  -- Access denied errors
          AND start_time > DATEADD(MINUTE, -15, CURRENT_TIMESTAMP())
    ))
    THEN
        CALL SYSTEM$SEND_EMAIL(
            'email_notification',
            'thinkerselastic@gmail.com',
            'SECURITY ALERT: Unauthorized Access Attempt',
            'Unauthorized access attempts detected in HACKATHON_DB. Review audit logs immediately.'
        );

-- Alert for suspicious data access patterns
CREATE OR REPLACE ALERT suspicious_data_access_alert
    WAREHOUSE = COMPUTE_WH
    SCHEDULE = '30 MINUTE'
    IF (EXISTS (
        SELECT user_name
        FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
        WHERE database_name = 'HACKATHON_DB'
          AND start_time > DATEADD(MINUTE, -30, CURRENT_TIMESTAMP())
        GROUP BY user_name
        HAVING COUNT(*) > 1000  -- More than 1000 queries in 30 minutes
    ))
    THEN
        CALL SYSTEM$SEND_EMAIL(
            'email_notification',
            'thinkerselastic@gmail.com',
            'SECURITY ALERT: Suspicious Data Access Pattern',
            'Unusual query volume detected. Review user activity logs.'
        );

-- Resume alerts
ALTER ALERT unauthorized_access_alert RESUME;
ALTER ALERT suspicious_data_access_alert RESUME;

-- Governance framework documentation
/*
Implemented features:
- Data classification with sensitivity tags
- Row-level security policies
- Complete audit logging
- User activity monitoring
- Security alerts
- Compliance reporting
*/

-- Verification and testing

-- Verify all governance components
SELECT 'Tags Created' as component, COUNT(*) as count
FROM SNOWFLAKE.ACCOUNT_USAGE.TAGS
WHERE tag_database = 'HACKATHON_DB'

UNION ALL

SELECT 'Objects Tagged' as component, COUNT(DISTINCT object_name) as count
FROM SNOWFLAKE.ACCOUNT_USAGE.TAG_REFERENCES
WHERE tag_database = 'HACKATHON_DB'

UNION ALL

SELECT 'Row Access Policies' as component, COUNT(*) as count
FROM SNOWFLAKE.ACCOUNT_USAGE.ROW_ACCESS_POLICIES
WHERE policy_database = 'HACKATHON_DB'

UNION ALL

SELECT 'Audit Views Created' as component, COUNT(*) as count
FROM SNOWFLAKE.ACCOUNT_USAGE.VIEWS
WHERE table_catalog = 'HACKATHON_DB'
  AND table_name LIKE '%AUDIT%'

UNION ALL

SELECT 'Governance Alerts' as component, COUNT(*) as count
FROM SNOWFLAKE.ACCOUNT_USAGE.ALERTS
WHERE alert_name LIKE '%access%alert%';

-- Governance setup complete
