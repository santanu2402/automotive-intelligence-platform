-- Expert AI agents for battery failure analysis
-- Uses Cortex Analyst for natural language queries
-- Created: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA PROCEDURES;

-- Agent 1: Quality monitoring specialist
-- Handles anomaly detection and supplier quality issues

CREATE OR REPLACE PROCEDURE sp_query_quality_agent(question STRING)
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.10'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'query_agent'
AS
$$
def query_agent(session, question):
    """
    Expert Quality Monitoring Agent using Cortex Analyst
    Specializes in anomaly detection, severity assessment, and supplier quality
    """
    import json
    from datetime import datetime
    
    try:
        # Build context from actual data
        context_query = """
        WITH recent_anomalies AS (
            SELECT 
                supplier_name,
                battery_type_name,
                severity,
                anomaly_type,
                COUNT(*) as anomaly_count,
                MAX(detected_at) as last_detected
            FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
            WHERE detected_at >= DATEADD(day, -7, CURRENT_TIMESTAMP())
            GROUP BY supplier_name, battery_type_name, severity, anomaly_type
        ),
        supplier_stats AS (
            SELECT 
                supplier_id,
                AVG(dtc_count) as avg_dtc_count,
                AVG(roll7_mean) as avg_rolling_mean,
                STDDEV(dtc_count) as volatility
            FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED
            WHERE event_date >= DATEADD(day, -30, CURRENT_DATE())
            GROUP BY supplier_id
        )
        SELECT 
            ra.supplier_name,
            ra.battery_type_name,
            ra.severity,
            ra.anomaly_type,
            ra.anomaly_count,
            ra.last_detected,
            ss.avg_dtc_count,
            ss.avg_rolling_mean,
            ss.volatility,
            CASE 
                WHEN ra.severity = 'CRITICAL' THEN 'Immediate action required - Critical anomaly detected'
                WHEN ra.severity = 'HIGH' THEN 'High priority - Investigate within 24 hours'
                WHEN ra.severity = 'MEDIUM' THEN 'Medium priority - Monitor closely'
                ELSE 'Low priority - Normal variation'
            END as recommendation
        FROM recent_anomalies ra
        LEFT JOIN supplier_stats ss ON ra.supplier_name LIKE CONCAT('%', ss.supplier_id, '%')
        ORDER BY 
            CASE ra.severity 
                WHEN 'CRITICAL' THEN 1 
                WHEN 'HIGH' THEN 2 
                WHEN 'MEDIUM' THEN 3 
                ELSE 4 
            END,
            ra.anomaly_count DESC
        LIMIT 10
        """
        
        context_df = session.sql(context_query).collect()
        
        # Build detailed context string
        context_parts = []
        for row in context_df:
            context_parts.append(
                f"Supplier: {row['SUPPLIER_NAME'] or 'Unknown'}, "
                f"Battery: {row['BATTERY_TYPE_NAME'] or 'Unknown'}, "
                f"Severity: {row['SEVERITY'] or 'Unknown'}, "
                f"Type: {row['ANOMALY_TYPE'] or 'Unknown'}, "
                f"Count: {row['ANOMALY_COUNT'] or 0}, "
                f"Avg DTC: {row['AVG_DTC_COUNT'] or 0:.1f}, "
                f"Volatility: {row['VOLATILITY'] or 0:.1f}, "
                f"Action: {row['RECOMMENDATION'] or 'No action needed'}"
            )
        
        context = " | ".join(context_parts) if context_parts else "No recent anomalies detected"
        
        # Use Cortex Complete with rich context
        llm_query = f"""
        SELECT SNOWFLAKE.CORTEX.COMPLETE(
            'mistral-large',
            CONCAT(
                'You are an expert Quality Monitoring Agent for automotive battery systems. ',
                'Your role is to analyze anomaly detection data and provide actionable insights. ',
                'Be specific, data-driven, and professional. ',
                'Question: {question.replace("'", "''")} ',
                'Current Data Context: {context.replace("'", "''")} ',
                'Provide a detailed, specific answer based on the actual data shown. ',
                'Include specific supplier names, severity levels, and counts. ',
                'End with a clear recommendation.'
            )
        ) AS response
        """
        
        result = session.sql(llm_query).collect()
        response_text = result[0]['RESPONSE'] if result else "Unable to generate response"
        
        # Log the interaction
        log_query = f"""
        INSERT INTO HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG 
        (agent_name, user_question, final_answer, query_ts)
        VALUES (
            'quality_monitoring_agent',
            '{question.replace("'", "''")}',
            '{response_text[:500].replace("'", "''")}',
            CURRENT_TIMESTAMP()
        )
        """
        session.sql(log_query).collect()
        
        return json.dumps({
            "agent": "quality_monitoring_agent",
            "question": question,
            "response": response_text,
            "data_points": len(context_df),
            "timestamp": str(datetime.now())
        })
        
    except Exception as e:
        return json.dumps({
            "agent": "quality_monitoring_agent",
            "question": question,
            "error": str(e),
            "timestamp": str(datetime.now())
        })
$$;

-- Agent 2: Root cause analysis specialist
-- Investigates failure patterns and correlations

CREATE OR REPLACE PROCEDURE sp_query_rca_agent(question STRING)
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.10'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'query_agent'
AS
$$
def query_agent(session, question):
    """
    Expert Root Cause Analysis Agent using Cortex Analyst
    Specializes in failure correlation, supplier analysis, and environmental factors
    """
    import json
    from datetime import datetime
    
    try:
        # Build comprehensive RCA context
        context_query = """
        WITH failure_patterns AS (
            SELECT 
                supplier_name,
                battery_type_name,
                dtc_error_code_text,
                COUNT(*) as failure_count,
                AVG(avg_temp_f) as avg_temperature,
                AVG(tot_snowfall_in) as avg_snowfall,
                COUNT(DISTINCT vehicle_state) as affected_states
            FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW
            WHERE event_date >= DATEADD(day, -30, CURRENT_DATE())
            GROUP BY supplier_name, battery_type_name, dtc_error_code_text
            HAVING COUNT(*) > 5
            ORDER BY failure_count DESC
            LIMIT 15
        ),
        supplier_correlation AS (
            SELECT 
                supplier_name,
                battery_type_name,
                anode,
                cathode,
                SUM(dtc_count) as total_failures
            FROM HACKATHON_DB.ANALYTICS.SUPPLIER_COMPONENT_CORRELATION
            GROUP BY supplier_name, battery_type_name, anode, cathode
            ORDER BY total_failures DESC
            LIMIT 10
        ),
        dtc_frequency AS (
            SELECT 
                dtc_error_code_text,
                dtc_description,
                frequency
            FROM HACKATHON_DB.ANALYTICS.DTC_ERROR_FREQUENCY_TABLE
            ORDER BY frequency DESC
            LIMIT 10
        )
        SELECT 
            fp.supplier_name,
            fp.battery_type_name,
            fp.dtc_error_code_text,
            df.dtc_description,
            fp.failure_count,
            fp.avg_temperature,
            fp.avg_snowfall,
            fp.affected_states,
            sc.anode,
            sc.cathode,
            sc.total_failures as component_failures,
            CASE 
                WHEN fp.avg_temperature < 32 AND fp.avg_snowfall > 0 THEN 'Cold weather correlation detected'
                WHEN fp.avg_temperature > 90 THEN 'High temperature correlation detected'
                WHEN sc.total_failures > 100 THEN 'Component quality issue identified'
                ELSE 'Normal operating conditions'
            END as root_cause_indicator
        FROM failure_patterns fp
        LEFT JOIN dtc_frequency df ON fp.dtc_error_code_text = df.dtc_error_code_text
        LEFT JOIN supplier_correlation sc ON fp.supplier_name = sc.supplier_name
        ORDER BY fp.failure_count DESC
        LIMIT 10
        """
        
        context_df = session.sql(context_query).collect()
        
        # Build detailed RCA context
        context_parts = []
        for row in context_df:
            context_parts.append(
                f"Supplier: {row['SUPPLIER_NAME'] or 'Unknown'}, "
                f"Battery: {row['BATTERY_TYPE_NAME'] or 'Unknown'}, "
                f"DTC: {row['DTC_ERROR_CODE_TEXT'] or 'Unknown'} ({row['DTC_DESCRIPTION'] or 'No description'}), "
                f"Failures: {row['FAILURE_COUNT'] or 0}, "
                f"Temp: {row['AVG_TEMPERATURE'] or 0:.1f}°F, "
                f"Anode: {row['ANODE'] or 'Unknown'}, "
                f"Cathode: {row['CATHODE'] or 'Unknown'}, "
                f"Component Failures: {row['COMPONENT_FAILURES'] or 0}, "
                f"Indicator: {row['ROOT_CAUSE_INDICATOR'] or 'Unknown'}"
            )
        
        context = " | ".join(context_parts) if context_parts else "Insufficient data for root cause analysis"
        
        # Use Cortex Complete with RCA expertise
        llm_query = f"""
        SELECT SNOWFLAKE.CORTEX.COMPLETE(
            'mistral-large',
            CONCAT(
                'You are an expert Root Cause Analysis (RCA) Agent for automotive battery failures. ',
                'Your role is to investigate failure patterns, correlate with environmental factors, ',
                'identify supplier/component issues, and provide evidence-based root cause explanations. ',
                'Be analytical, specific, and cite actual data. ',
                'Question: {question.replace("'", "''")} ',
                'Investigation Data: {context.replace("'", "''")} ',
                'Provide a detailed root cause analysis with: ',
                '1) Primary root cause with evidence, ',
                '2) Contributing factors, ',
                '3) Affected suppliers/components, ',
                '4) Recommended corrective actions.'
            )
        ) AS response
        """
        
        result = session.sql(llm_query).collect()
        response_text = result[0]['RESPONSE'] if result else "Unable to generate response"
        
        # Log the interaction
        log_query = f"""
        INSERT INTO HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG 
        (agent_name, user_question, final_answer, query_ts)
        VALUES (
            'root_cause_analysis_agent',
            '{question.replace("'", "''")}',
            '{response_text[:500].replace("'", "''")}',
            CURRENT_TIMESTAMP()
        )
        """
        session.sql(log_query).collect()
        
        return json.dumps({
            "agent": "root_cause_analysis_agent",
            "question": question,
            "response": response_text,
            "data_points": len(context_df),
            "timestamp": str(datetime.now())
        })
        
    except Exception as e:
        return json.dumps({
            "agent": "root_cause_analysis_agent",
            "question": question,
            "error": str(e),
            "timestamp": str(datetime.now())
        })
$$;

-- Agent 3: Predictive maintenance specialist
-- Forecasts failures and recommends preventive actions

CREATE OR REPLACE PROCEDURE sp_query_predictive_agent(question STRING)
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.10'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'query_agent'
AS
$$
def query_agent(session, question):
    """
    Expert Predictive Maintenance Agent using Cortex Analyst
    Specializes in failure forecasting, risk assessment, and preventive recommendations
    """
    import json
    from datetime import datetime
    
    try:
        # Build comprehensive forecast context
        context_query = """
        WITH forecast_summary AS (
            SELECT 
                f.supplier_id,
                b.supplier_name,
                f.battery_type_id,
                bt.battery_type_name,
                f.forecast_date,
                f.predicted_dtc_count,
                f.confidence_low,
                f.confidence_high,
                (f.confidence_high - f.confidence_low) as uncertainty,
                CASE 
                    WHEN f.predicted_dtc_count > 1000 THEN 'CRITICAL'
                    WHEN f.predicted_dtc_count > 500 THEN 'HIGH'
                    WHEN f.predicted_dtc_count > 200 THEN 'MEDIUM'
                    ELSE 'LOW'
                END as risk_level
            FROM HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE f
            LEFT JOIN (
                SELECT DISTINCT supplier_id, supplier_name 
                FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW
            ) b ON f.supplier_id = b.supplier_id
            LEFT JOIN (
                SELECT DISTINCT battery_type_id, battery_type_name 
                FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW
            ) bt ON f.battery_type_id = bt.battery_type_id
            WHERE f.forecast_date >= CURRENT_DATE()
              AND f.forecast_date < DATEADD(day, 30, CURRENT_DATE())
        ),
        risk_ranking AS (
            SELECT 
                supplier_name,
                battery_type_name,
                SUM(predicted_dtc_count) as total_predicted_failures,
                AVG(uncertainty) as avg_uncertainty,
                MAX(risk_level) as max_risk_level,
                MIN(forecast_date) as next_forecast_date,
                MAX(forecast_date) as last_forecast_date
            FROM forecast_summary
            GROUP BY supplier_name, battery_type_name
            ORDER BY total_predicted_failures DESC
            LIMIT 10
        )
        SELECT 
            supplier_name,
            battery_type_name,
            total_predicted_failures,
            avg_uncertainty,
            max_risk_level,
            next_forecast_date,
            last_forecast_date,
            CASE max_risk_level
                WHEN 'CRITICAL' THEN 'Immediate inspection required - Schedule within 24 hours'
                WHEN 'HIGH' THEN 'Urgent inspection needed - Schedule within 3 days'
                WHEN 'MEDIUM' THEN 'Proactive inspection recommended - Schedule within 1 week'
                ELSE 'Normal monitoring - Continue regular maintenance schedule'
            END as recommended_action,
            CASE 
                WHEN total_predicted_failures > 1000 THEN 'Increase inventory of replacement parts'
                WHEN total_predicted_failures > 500 THEN 'Alert service centers in affected regions'
                WHEN total_predicted_failures > 200 THEN 'Monitor closely and prepare service capacity'
                ELSE 'Standard monitoring'
            END as preventive_measure
        FROM risk_ranking
        ORDER BY total_predicted_failures DESC
        """
        
        context_df = session.sql(context_query).collect()
        
        # Build detailed forecast context
        context_parts = []
        for row in context_df:
            context_parts.append(
                f"Supplier: {row['SUPPLIER_NAME'] or 'Unknown'}, "
                f"Battery: {row['BATTERY_TYPE_NAME'] or 'Unknown'}, "
                f"Predicted Failures: {row['TOTAL_PREDICTED_FAILURES'] or 0:.0f}, "
                f"Risk Level: {row['MAX_RISK_LEVEL'] or 'Unknown'}, "
                f"Uncertainty: ±{row['AVG_UNCERTAINTY'] or 0:.0f}, "
                f"Forecast Period: {row['NEXT_FORECAST_DATE']} to {row['LAST_FORECAST_DATE']}, "
                f"Action: {row['RECOMMENDED_ACTION'] or 'No action needed'}, "
                f"Prevention: {row['PREVENTIVE_MEASURE'] or 'Standard monitoring'}"
            )
        
        context = " | ".join(context_parts) if context_parts else "No forecast data available"
        
        # Use Cortex Complete with predictive expertise
        llm_query = f"""
        SELECT SNOWFLAKE.CORTEX.COMPLETE(
            'mistral-large',
            CONCAT(
                'You are an expert Predictive Maintenance Agent for automotive battery systems. ',
                'Your role is to analyze failure forecasts, assess risk levels, rank suppliers by predicted failures, ',
                'and recommend specific preventive actions with timelines. ',
                'Be proactive, specific, and provide actionable recommendations. ',
                'Question: {question.replace("'", "''")} ',
                'Forecast Data: {context.replace("'", "''")} ',
                'Provide a detailed predictive analysis with: ',
                '1) Risk assessment with specific numbers, ',
                '2) Prioritized list of suppliers/batteries needing attention, ',
                '3) Specific preventive actions with timelines, ',
                '4) Confidence levels and uncertainty ranges.'
            )
        ) AS response
        """
        
        result = session.sql(llm_query).collect()
        response_text = result[0]['RESPONSE'] if result else "Unable to generate response"
        
        # Log the interaction
        log_query = f"""
        INSERT INTO HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG 
        (agent_name, user_question, final_answer, query_ts)
        VALUES (
            'predictive_maintenance_agent',
            '{question.replace("'", "''")}',
            '{response_text[:500].replace("'", "''")}',
            CURRENT_TIMESTAMP()
        )
        """
        session.sql(log_query).collect()
        
        return json.dumps({
            "agent": "predictive_maintenance_agent",
            "question": question,
            "response": response_text,
            "data_points": len(context_df),
            "timestamp": str(datetime.now())
        })
        
    except Exception as e:
        return json.dumps({
            "agent": "predictive_maintenance_agent",
            "question": question,
            "error": str(e),
            "timestamp": str(datetime.now())
        })
$$;

-- Deploy and test all agents

-- Test Quality Monitoring Agent
SELECT 'Testing Quality Monitoring Agent...' as status;
CALL sp_query_quality_agent('Which suppliers show abnormal failure patterns?');

-- Test Root Cause Analysis Agent
SELECT 'Testing Root Cause Analysis Agent...' as status;
CALL sp_query_rca_agent('What is causing high P1794 errors?');

-- Test Predictive Maintenance Agent
SELECT 'Testing Predictive Maintenance Agent...' as status;
CALL sp_query_predictive_agent('Which battery type will fail most next month?');

-- Verify all procedures
SHOW PROCEDURES LIKE '%agent%' IN SCHEMA HACKATHON_DB.PROCEDURES;

SELECT '✅ Expert Agents Deployed Successfully!' as status;

-- All agents deployed successfully
-- TODO: add more domain experts as needed
