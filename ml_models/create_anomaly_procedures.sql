-- Anomaly detection stored procedures
-- Automates anomaly detection and logging
-- Created: Dec 2024

USE SCHEMA HACKATHON_DB.PROCEDURES;

-- Procedure: sp_detect_anomalies
-- Detects anomalies and logs them

CREATE OR REPLACE PROCEDURE HACKATHON_DB.PROCEDURES.sp_detect_anomalies()
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.10'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'detect_anomalies'
AS
$$
def detect_anomalies(snowpark_session):
    """
    Detect anomalies using statistical Z-score method and log to ANOMALY_ALERTS_LOG.
    
    This procedure:
    1. Queries ANOMALY_DETECTION_VIEW for recent anomalies
    2. Inserts new anomalies into ANOMALY_ALERTS_LOG
    3. Returns count of anomalies detected
    """
    try:
        # Clear old alerts (keep last 90 days)
        snowpark_session.sql("""
            DELETE FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
            WHERE detected_at < DATEADD(day, -90, CURRENT_TIMESTAMP())
        """).collect()
        
        # Insert new anomalies from last 7 days
        insert_sql = """
        INSERT INTO HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG (
            alert_id,
            detected_at,
            anomaly_type,
            supplier_name,
            battery_type_name,
            severity,
            notes
        )
        SELECT
            CONCAT('ANOM-', event_date, '-', supplier_id, '-', battery_type_id) AS alert_id,
            CURRENT_TIMESTAMP() AS detected_at,
            'STATISTICAL_ZSCORE' AS anomaly_type,
            supplier_name,
            battery_type_name,
            severity,
            CONCAT(
                'DTC Count: ', dtc_count, 
                ' | Expected: ', ROUND(roll7_mean, 2),
                ' | Z-Score: ', ROUND(z_score, 2),
                ' | Deviation: ', ROUND(dtc_count - roll7_mean, 2)
            ) AS notes
        FROM HACKATHON_DB.ANALYTICS.ANOMALY_DETECTION_VIEW
        WHERE is_anomaly = TRUE
          AND NOT EXISTS (
              SELECT 1 FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
              WHERE alert_id = CONCAT('ANOM-', event_date, '-', supplier_id, '-', battery_type_id)
          )
        """
        
        snowpark_session.sql(insert_sql).collect()
        
        # Get count of anomalies (recent ones added in this run)
        count_result = snowpark_session.sql("""
            SELECT COUNT(*) as cnt 
            FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
            WHERE detected_at >= DATEADD(minute, -5, CURRENT_TIMESTAMP())
        """).collect()
        
        anomaly_count = count_result[0]['CNT']
        
        # Get severity breakdown (all anomalies)
        severity_result = snowpark_session.sql("""
            SELECT severity, COUNT(*) as cnt
            FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
            GROUP BY severity
            ORDER BY 
                CASE severity
                    WHEN 'CRITICAL' THEN 1
                    WHEN 'HIGH' THEN 2
                    WHEN 'MEDIUM' THEN 3
                    ELSE 4
                END
        """).collect()
        
        severity_summary = ', '.join([f"{row['SEVERITY']}: {row['CNT']}" for row in severity_result])
        
        return f"SUCCESS: Added {anomaly_count} new anomalies. Total breakdown: {severity_summary}"
        
    except Exception as e:
        return f"ERROR: Failed to detect anomalies - {str(e)}"
$$;

-- ============================================================================
-- Grant permissions
-- ============================================================================

GRANT USAGE ON PROCEDURE HACKATHON_DB.PROCEDURES.sp_detect_anomalies() TO ROLE ACCOUNTADMIN;

-- ============================================================================
-- Test the procedure
-- ============================================================================

CALL HACKATHON_DB.PROCEDURES.sp_detect_anomalies();
