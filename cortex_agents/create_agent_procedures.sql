-- Agent integration procedures
-- Bridge between Streamlit and Cortex Agents
-- Created: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA PROCEDURES;

-- Procedure 1: Query quality monitoring agent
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
    Query the Quality Monitoring Agent and log the interaction
    """
    import json
    from datetime import datetime
    
    try:
        # Note: Actual agent invocation would use Snowflake's agent API
        # For now, we'll use LLM functions as a proxy
        query = f"""
        SELECT SNOWFLAKE.CORTEX.COMPLETE(
            'mistral-large',
            CONCAT(
                'You are a quality monitoring agent. Answer this question based on anomaly data: ',
                '{question}',
                ' Context: Recent anomalies - ',
                (SELECT LISTAGG(
                    CONCAT(supplier_name, ' (', severity, ')'),
                    ', '
                ) FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG 
                WHERE detected_at >= DATEADD(day, -7, CURRENT_TIMESTAMP())
                LIMIT 10)
            )
        ) AS response
        """
        
        result = session.sql(query).collect()
        response = result[0]['RESPONSE'] if result else "No response"
        
        # Log the interaction
        log_query = f"""
        INSERT INTO HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG 
        (agent_name, user_question, agent_response, query_timestamp)
        VALUES ('quality_monitoring_agent', '{question}', '{response[:500]}', CURRENT_TIMESTAMP())
        """
        session.sql(log_query).collect()
        
        return json.dumps({
            "agent": "quality_monitoring_agent",
            "question": question,
            "response": response,
            "timestamp": str(datetime.now())
        })
        
    except Exception as e:
        return json.dumps({"error": str(e)})
$$;

-- Test the procedure
CALL sp_query_quality_agent('Which suppliers have anomalies?');


-- ============================================================================
-- Procedure 2: Query Root Cause Analysis Agent
-- ============================================================================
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
    Query the Root Cause Analysis Agent and log the interaction
    """
    import json
    from datetime import datetime
    
    try:
        query = f"""
        SELECT generate_root_cause_explanation(
            CONCAT(
                'Question: {question}. ',
                'Recent failure data: ',
                (SELECT LISTAGG(
                    CONCAT(supplier_name, ' - ', battery_type_name, ': ', dtc_error_code_text),
                    '; '
                ) FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW 
                WHERE DATE(date_values) >= DATEADD(day, -7, CURRENT_DATE())
                LIMIT 20)
            )
        ) AS response
        """
        
        result = session.sql(query).collect()
        response = result[0]['RESPONSE'] if result else "No response"
        
        # Log the interaction
        log_query = f"""
        INSERT INTO HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG 
        (agent_name, user_question, agent_response, query_timestamp)
        VALUES ('root_cause_analysis_agent', '{question}', '{response[:500]}', CURRENT_TIMESTAMP())
        """
        session.sql(log_query).collect()
        
        return json.dumps({
            "agent": "root_cause_analysis_agent",
            "question": question,
            "response": response,
            "timestamp": str(datetime.now())
        })
        
    except Exception as e:
        return json.dumps({"error": str(e)})
$$;

-- Test the procedure
CALL sp_query_rca_agent('Why are failures increasing?');


-- ============================================================================
-- Procedure 3: Query Predictive Maintenance Agent
-- ============================================================================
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
    Query the Predictive Maintenance Agent and log the interaction
    """
    import json
    from datetime import datetime
    
    try:
        query = f"""
        SELECT generate_preventive_actions(
            CONCAT(
                'Question: {question}. ',
                'Forecast data: ',
                (SELECT LISTAGG(
                    CONCAT('Date: ', forecast_date, ', Predicted: ', predicted_dtc_count, 
                           ', Range: ', confidence_low, '-', confidence_high),
                    '; '
                ) FROM HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE 
                WHERE forecast_date >= CURRENT_DATE()
                LIMIT 10)
            ),
            'MEDIUM'
        ) AS response
        """
        
        result = session.sql(query).collect()
        response = result[0]['RESPONSE'] if result else "No response"
        
        # Log the interaction
        log_query = f"""
        INSERT INTO HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG 
        (agent_name, user_question, agent_response, query_timestamp)
        VALUES ('predictive_maintenance_agent', '{question}', '{response[:500]}', CURRENT_TIMESTAMP())
        """
        session.sql(log_query).collect()
        
        return json.dumps({
            "agent": "predictive_maintenance_agent",
            "question": question,
            "response": response,
            "timestamp": str(datetime.now())
        })
        
    except Exception as e:
        return json.dumps({"error": str(e)})
$$;

-- Test the procedure
CALL sp_query_predictive_agent('Which supplier needs inspection?');

-- ============================================================================
-- Verify all procedures created
-- ============================================================================
SHOW PROCEDURES LIKE '%agent%' IN SCHEMA HACKATHON_DB.PROCEDURES;

-- ============================================================================
-- Verification complete
-- All 3 agent procedures created and tested
-- 3. Interactions logged to AGENT_RESPONSE_LOG
-- 4. Ready for Streamlit integration
-- ============================================================================
