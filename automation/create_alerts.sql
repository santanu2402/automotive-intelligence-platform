-- Email alerts for critical battery anomalies
-- Sends notifications when severity is CRITICAL
-- Created: Dec 2024

-- Use the correct database and schema
USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

-- Critical anomaly alert - checks every 5 minutes
-- Sends email when critical issues detected

-- First, we need to create an email integration (if not already exists)
-- Note: this requires ACCOUNTADMIN privileges

-- Create notification integration for email
-- Uncomment and run with ACCOUNTADMIN role if not already created:
/*
USE ROLE ACCOUNTADMIN;

CREATE OR REPLACE NOTIFICATION INTEGRATION email_notification
    TYPE = EMAIL
    ENABLED = TRUE
    ALLOWED_RECIPIENTS = ('thinkerselastic@gmail.com');

-- Grant usage to appropriate role
GRANT USAGE ON INTEGRATION email_notification TO ROLE SYSADMIN;
*/

-- Switch back to appropriate role
USE ROLE SYSADMIN;
USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

-- Create the alert
CREATE OR REPLACE ALERT critical_anomaly_alert
    WAREHOUSE = COMPUTE_WH
    SCHEDULE = '5 MINUTE'
    COMMENT = 'Alert for critical battery anomalies detected in the last 5 minutes'
    IF (EXISTS (
        SELECT 1 
        FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
        WHERE severity = 'CRITICAL'
          AND detected_at > DATEADD(MINUTE, -5, CURRENT_TIMESTAMP())
    ))
    THEN
        CALL SYSTEM$SEND_EMAIL(
            'email_notification',
            'thinkerselastic@gmail.com',
            'CRITICAL: Battery Anomaly Detected - Automotive Intelligence Platform',
            'A critical battery anomaly has been detected in the last 5 minutes. 
            
Details:
- Severity: CRITICAL
- Detection Time: ' || CURRENT_TIMESTAMP()::STRING || '
- Platform: Automotive Intelligence Platform
- Database: HACKATHON_DB

Please review the Anomaly Alerts dashboard immediately:
- Navigate to the Streamlit application
- Go to the "Anomaly Alerts" tab
- Filter for CRITICAL severity

Action Required:
1. Review the anomaly details
2. Investigate affected suppliers and battery types
3. Initiate root cause analysis if needed
4. Contact relevant stakeholders

This is an automated alert from the Automotive Intelligence Platform.
Do not reply to this email.
            '
        );

-- Verify alert creation
SHOW ALERTS LIKE 'critical_anomaly_alert';

-- View alert details
DESC ALERT critical_anomaly_alert;

-- Resume the alert to activate it
ALTER ALERT critical_anomaly_alert RESUME;

-- Test alert with sample data

-- Insert test critical anomaly
INSERT INTO HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG (
    alert_id,
    detected_at,
    anomaly_type,
    supplier_name,
    battery_type_name,
    severity,
    notes
)
VALUES (
    'TEST_' || UUID_STRING(),
    CURRENT_TIMESTAMP(),
    'SPIKE',
    'TEST_SUPPLIER',
    'TEST_BATTERY_TYPE',
    'CRITICAL',
    'This is a test anomaly to verify the alert system. Generated at ' || CURRENT_TIMESTAMP()::STRING
);

-- Verify the test record was inserted
SELECT *
FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
WHERE severity = 'CRITICAL'
  AND detected_at > DATEADD(MINUTE, -5, CURRENT_TIMESTAMP())
ORDER BY detected_at DESC
LIMIT 5;

-- Note: the alert will trigger within 5 minutes if the condition is met
-- Check your email at thinkerselastic@gmail.com for the notification

-- Check alert status and history

-- Show all alerts and their status
SHOW ALERTS IN SCHEMA HACKATHON_DB.ANALYTICS;

-- Query alert history to see execution status
SELECT 
    name,
    state,
    scheduled_time,
    completed_time,
    condition_met,
    action_result,
    error_code,
    error_message
FROM TABLE(INFORMATION_SCHEMA.ALERT_HISTORY(
    SCHEDULED_TIME_RANGE_START => DATEADD('day', -7, CURRENT_TIMESTAMP())
))
WHERE database_name = 'HACKATHON_DB'
    AND schema_name = 'ANALYTICS'
ORDER BY scheduled_time DESC
LIMIT 20;

-- Check when the alert last fired
SELECT 
    name,
    scheduled_time,
    condition_met,
    action_result
FROM TABLE(INFORMATION_SCHEMA.ALERT_HISTORY())
WHERE database_name = 'HACKATHON_DB'
    AND schema_name = 'ANALYTICS'
    AND name = 'CRITICAL_ANOMALY_ALERT'
    AND condition_met = TRUE
ORDER BY scheduled_time DESC
LIMIT 10;

-- Additional alert examples (optional)

-- Alert for high anomaly count (more than 10 in last hour)
CREATE OR REPLACE ALERT high_anomaly_count_alert
    WAREHOUSE = COMPUTE_WH
    SCHEDULE = '15 MINUTE'
    COMMENT = 'Alert when more than 10 anomalies detected in the last hour'
    IF (
        (SELECT COUNT(*) 
         FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
         WHERE detected_at > DATEADD(HOUR, -1, CURRENT_TIMESTAMP())
        ) > 10
    )
    THEN
        CALL SYSTEM$SEND_EMAIL(
            'email_notification',
            'thinkerselastic@gmail.com',
            'WARNING: High Anomaly Count - Automotive Intelligence Platform',
            'More than 10 anomalies have been detected in the last hour. Please review the dashboard.'
        );

-- Alert for specific supplier issues
CREATE OR REPLACE ALERT supplier_critical_alert
    WAREHOUSE = COMPUTE_WH
    SCHEDULE = '10 MINUTE'
    COMMENT = 'Alert for critical issues with specific high-priority suppliers'
    IF (EXISTS (
        SELECT 1 
        FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
        WHERE severity IN ('CRITICAL', 'HIGH')
          AND detected_at > DATEADD(MINUTE, -10, CURRENT_TIMESTAMP())
          AND supplier_name IN ('ACME', 'PREMIUM_BATTERIES', 'GLOBAL_POWER')
    ))
    THEN
        CALL SYSTEM$SEND_EMAIL(
            'email_notification',
            'thinkerselastic@gmail.com',
            'URGENT: Critical Issue with Priority Supplier',
            'A critical or high severity anomaly has been detected for a priority supplier. Immediate attention required.'
        );

-- Note: these additional alerts are created but not resumed
-- Uncomment the following lines to activate them:
-- ALTER ALERT high_anomaly_count_alert RESUME;
-- ALTER ALERT supplier_critical_alert RESUME;

-- Alert management commands

-- To suspend an alert:
-- ALTER ALERT critical_anomaly_alert SUSPEND;

-- To manually execute an alert (for testing):
-- EXECUTE ALERT critical_anomaly_alert;

-- To modify alert schedule:
-- ALTER ALERT critical_anomaly_alert SET SCHEDULE = '10 MINUTE';

-- To drop an alert:
-- DROP ALERT IF EXISTS critical_anomaly_alert;

-- To view alert definition:
-- SELECT GET_DDL('ALERT', 'critical_anomaly_alert');

-- Cleanup test data (optional)

-- DELETE FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
-- WHERE alert_id LIKE 'TEST_%'
--   AND notes LIKE '%test anomaly%';

-- Notes:
-- - Email integration needs ACCOUNTADMIN role
-- - Alerts check conditions on schedule
-- - Actions only run when condition is TRUE
-- - History retained for 7 days
-- - Test with sample data before production

-- Email integration setup instructions
/*
To set up email notifications:

1. Connect as ACCOUNTADMIN:
   USE ROLE ACCOUNTADMIN;

2. Create the notification integration:
   CREATE OR REPLACE NOTIFICATION INTEGRATION email_notification
       TYPE = EMAIL
       ENABLED = TRUE
       ALLOWED_RECIPIENTS = ('thinkerselastic@gmail.com');

3. Verify the integration:
   SHOW INTEGRATIONS LIKE 'email_notification';
   DESC INTEGRATION email_notification;

4. Grant usage to roles that need it:
   GRANT USAGE ON INTEGRATION email_notification TO ROLE SYSADMIN;
   GRANT USAGE ON INTEGRATION email_notification TO ROLE STREAMLIT_USER;

5. Test the integration:
   CALL SYSTEM$SEND_EMAIL(
       'email_notification',
       'thinkerselastic@gmail.com',
       'Test Email from Snowflake',
       'This is a test email to verify the notification integration is working.'
   );

6. Check your email inbox for the test message

Note: Email delivery may take a few minutes. Check spam folder if not received.
*/
