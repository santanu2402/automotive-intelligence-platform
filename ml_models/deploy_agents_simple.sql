-- Deploy enhanced agent procedures
-- Creates all three expert agents
-- Created: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA PROCEDURES;

-- Agent 1: Quality monitoring (enhanced)

SELECT '🔄 Creating Quality Monitoring Agent...' AS status;

CREATE OR REPLACE PROCEDURE sp_quality_monitoring_enhanced()
RETURNS STRING
LANGUAGE SQL
AS
$$
BEGIN
    CREATE OR REPLACE TEMP TABLE supplier_quality_metrics AS
    SELECT 
        supplier_id,
        supplier_name,
        COUNT(DISTINCT event_date) as days_active,
        SUM(dtc_count) as total_dtc_count,
        AVG(dtc_count) as avg_dtc_count,
        AVG(roll7_mean) as avg_rolling_mean,
        STDDEV(dtc_count) as volatility,
        AVG(z_score_7d) as avg_z_score,
        SUM(CASE WHEN ABS(z_score_7d) > 2 THEN 1 ELSE 0 END) as anomaly_days
    FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
    WHERE event_date >= CURRENT_DATE - 30
    GROUP BY supplier_id, supplier_name;
    
    RETURN 'Quality monitoring complete using enhanced features';
END;
$$;

SELECT '✅ Quality Monitoring Agent Created' AS status;

-- Agent 2: Root cause analysis (enhanced)

SELECT '🔄 Creating Root Cause Analysis Agent...' AS status;

CREATE OR REPLACE PROCEDURE sp_root_cause_analysis_enhanced(
    supplier_id_param INT,
    start_date_param DATE,
    end_date_param DATE
)
RETURNS STRING
LANGUAGE SQL
AS
$$
BEGIN
    CREATE OR REPLACE TEMP TABLE root_cause_analysis AS
    SELECT 
        event_date,
        supplier_name,
        battery_type_name,
        dtc_count,
        roll7_mean,
        z_score_7d,
        dtc_count_change_7d,
        CASE 
            WHEN ABS(z_score_7d) > 3 THEN 'SEVERE_ANOMALY'
            WHEN ABS(z_score_7d) > 2 THEN 'MODERATE_ANOMALY'
            WHEN dtc_count_change_7d > roll7_mean * 0.5 THEN 'RAPID_INCREASE'
            ELSE 'NORMAL'
        END AS root_cause_category
    FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
    WHERE supplier_id = supplier_id_param
        AND event_date BETWEEN start_date_param AND end_date_param;
    
    RETURN 'Root cause analysis complete using enhanced features';
END;
$$;

SELECT '✅ Root Cause Analysis Agent Created' AS status;

-- Agent 3: Predictive maintenance (enhanced)

SELECT '🔄 Creating Predictive Maintenance Agent...' AS status;

CREATE OR REPLACE PROCEDURE sp_predictive_maintenance_enhanced()
RETURNS STRING
LANGUAGE SQL
AS
$$
BEGIN
    CREATE OR REPLACE TEMP TABLE maintenance_predictions AS
    SELECT 
        supplier_id,
        supplier_name,
        battery_type_name,
        AVG(dtc_count) as current_avg_dtc,
        AVG(roll7_mean) as rolling_avg,
        AVG(z_score_7d) as avg_z_score,
        AVG(dtc_count_change_7d) as avg_weekly_change,
        CASE 
            WHEN AVG(z_score_7d) > 2 AND AVG(dtc_count_change_7d) > 0 THEN 'HIGH'
            WHEN AVG(z_score_7d) > 1 OR AVG(dtc_count_change_7d) > 100 THEN 'MEDIUM'
            ELSE 'LOW'
        END AS maintenance_priority
    FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
    WHERE event_date >= CURRENT_DATE - 30
    GROUP BY supplier_id, supplier_name, battery_type_name
    HAVING AVG(z_score_7d) > 0.5;
    
    RETURN 'Predictive maintenance analysis complete using enhanced features';
END;
$$;

SELECT '✅ Predictive Maintenance Agent Created' AS status;

-- Test all agents

SELECT '🧪 Testing All Agents...' AS status;

CALL sp_quality_monitoring_enhanced();
CALL sp_root_cause_analysis_enhanced(1, '2022-01-01', '2022-02-28');
CALL sp_predictive_maintenance_enhanced();

SELECT '✅ All Agents Tested Successfully' AS status;

-- Show all procedures
SHOW PROCEDURES LIKE '%enhanced%' IN SCHEMA HACKATHON_DB.PROCEDURES;

SELECT '🎉 All Enhanced Agents Deployed!' AS status;
