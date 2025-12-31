-- Update agent response formats
-- Adds structured formatting to all agents
-- Updated: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA PROCEDURES;

-- ============================================================================
-- AGENT 1: QUALITY MONITORING EXPERT - WITH STRUCTURED RESPONSE FORMAT
-- ============================================================================

CREATE OR REPLACE PROCEDURE sp_query_quality_agent(question STRING)
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.10'
PACKAGES = ('snowflake-snowpark-python', 'snowflake-ml-python')
HANDLER = 'query_agent'
AS
$$
def query_agent(session, question):
    """
    Quality Monitoring Expert Agent with Structured Response Format
    """
    import json
    from datetime import datetime
    
    try:
        # Enhanced system prompt with formatting instructions
        system_prompt = """You are a Quality Monitoring Expert specializing in battery quality analysis.

RESPONSE FORMAT REQUIREMENTS:
You MUST structure your response with these exact sections:

1. EXECUTIVE SUMMARY: [Brief 1-2 sentence overview]

2. ANOMALY DETECTION RESULTS:
   - [Supplier Name] ([Battery Type]): [Count] anomalies - [SEVERITY] severity
   - [Continue for each supplier]

3. SEVERITY DISTRIBUTION:
   - High Severity: [count]
   - Medium Severity: [count]
   - Low Severity: [count]

4. RECOMMENDED ACTIONS:
   - [Action 1]
   - [Action 2]
   - [Action 3]

5. KEY INSIGHTS:
   - [Insight 1]
   - [Insight 2]

Use this exact format for all responses. Include specific numbers, supplier names, and battery types.
"""

        # Get quality monitoring data
        context_query = """
        SELECT 
            supplier_name,
            battery_type_name,
            anomaly_count,
            severity_level,
            anomaly_type,
            avg_dtc,
            volatility,
            detection_date
        FROM HACKATHON_DB.ANALYTICS.QUALITY_ANOMALY_DETECTION
        ORDER BY anomaly_count DESC, detection_date DESC
        LIMIT 20
        """
        
        context_df = session.sql(context_query).collect()
        
        # Format context data
        context_data = []
        for row in context_df:
            context_data.append({
                'supplier': row['SUPPLIER_NAME'],
                'battery_type': row['BATTERY_TYPE_NAME'],
                'anomaly_count': row['ANOMALY_COUNT'],
                'severity': row['SEVERITY_LEVEL'],
                'anomaly_type': row['ANOMALY_TYPE'],
                'avg_dtc': float(row['AVG_DTC']) if row['AVG_DTC'] else 0,
                'volatility': float(row['VOLATILITY']) if row['VOLATILITY'] else 0
            })
        
        # Build user message
        data_str = json.dumps(context_data)
        user_message = f"Data: {data_str}\\n\\nQuestion: {question}"
        
        # Call Cortex Complete
        system_repr = repr(system_prompt)
        user_repr = repr(user_message)
        
        response = session.sql(f"""
            SELECT SNOWFLAKE.CORTEX.COMPLETE(
                'mistral-large2',
                [{{'role': 'system', 'content': {system_repr}}},
                 {{'role': 'user', 'content': {user_repr}}}]
            ) as response
        """).collect()[0]['RESPONSE']
        
        return response
        
    except Exception as e:
        return f"Error: {str(e)}"
$$;

-- ============================================================================
-- AGENT 2: ROOT CAUSE ANALYSIS EXPERT - WITH STRUCTURED RESPONSE FORMAT
-- ============================================================================

CREATE OR REPLACE PROCEDURE sp_query_rca_agent(question STRING)
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.10'
PACKAGES = ('snowflake-snowpark-python', 'snowflake-ml-python')
HANDLER = 'query_agent'
AS
$$
def query_agent(session, question):
    """
    Root Cause Analysis Expert Agent with Structured Response Format
    """
    import json
    from datetime import datetime
    
    try:
        # Enhanced system prompt with formatting instructions
        system_prompt = """You are a Root Cause Analysis Expert specializing in battery failure investigation.

RESPONSE FORMAT REQUIREMENTS:
You MUST structure your response with these exact sections:

1. PRIMARY ROOT CAUSE: [Main cause identified in one clear sentence]

2. TOTAL FAILURES: [Total count of failures analyzed]

3. FAILURE BREAKDOWN BY SUPPLIER:
   - [Supplier Name]: [Count] failures ([Battery Type])
   - [Continue for each supplier]

4. ENVIRONMENTAL FACTORS:
   - 🌡️ Temperature: [value]°F
   - ❄️ [Weather condition if applicable]
   - [Other environmental factors]

5. CONTRIBUTING FACTORS:
   - [Factor 1]
   - [Factor 2]

6. RECOMMENDATIONS:
   1. [Recommendation 1]
   2. [Recommendation 2]
   3. [Recommendation 3]

Use this exact format for all responses. Include specific numbers, temperatures, and supplier names.
"""

        # Get RCA data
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
            GROUP BY supplier_name, battery_type_name, dtc_error_code_text
            HAVING COUNT(*) > 10
            ORDER BY failure_count DESC
            LIMIT 15
        )
        SELECT 
            supplier_name,
            battery_type_name,
            dtc_error_code_text,
            failure_count,
            ROUND(avg_temperature, 1) as avg_temperature,
            ROUND(avg_snowfall, 1) as avg_snowfall,
            affected_states
        FROM failure_patterns
        """
        
        context_df = session.sql(context_query).collect()
        
        # Format context data
        context_data = []
        total_failures = 0
        for row in context_df:
            failures = int(row['FAILURE_COUNT'])
            total_failures += failures
            context_data.append({
                'supplier': row['SUPPLIER_NAME'],
                'battery_type': row['BATTERY_TYPE_NAME'],
                'dtc_code': row['DTC_ERROR_CODE_TEXT'],
                'failure_count': failures,
                'avg_temperature': float(row['AVG_TEMPERATURE']) if row['AVG_TEMPERATURE'] else 0,
                'avg_snowfall': float(row['AVG_SNOWFALL']) if row['AVG_SNOWFALL'] else 0,
                'affected_states': int(row['AFFECTED_STATES'])
            })
        
        # Build user message
        data_str = json.dumps(context_data)
        user_message = f"Total Failures: {total_failures}\\nData: {data_str}\\n\\nQuestion: {question}"
        
        # Call Cortex Complete
        system_repr = repr(system_prompt)
        user_repr = repr(user_message)
        
        response = session.sql(f"""
            SELECT SNOWFLAKE.CORTEX.COMPLETE(
                'mistral-large2',
                [{{'role': 'system', 'content': {system_repr}}},
                 {{'role': 'user', 'content': {user_repr}}}]
            ) as response
        """).collect()[0]['RESPONSE']
        
        return response
        
    except Exception as e:
        return f"Error: {str(e)}"
$$;

-- ============================================================================
-- AGENT 3: PREDICTIVE ADVISOR EXPERT - WITH STRUCTURED RESPONSE FORMAT
-- ============================================================================

CREATE OR REPLACE PROCEDURE sp_query_predictive_agent(question STRING)
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.10'
PACKAGES = ('snowflake-snowpark-python', 'snowflake-ml-python')
HANDLER = 'query_agent'
AS
$$
def query_agent(session, question):
    """
    Predictive Advisor Expert Agent with Structured Response Format
    """
    import json
    from datetime import datetime
    
    try:
        # Enhanced system prompt with formatting instructions
        system_prompt = """You are a Predictive Advisor Expert specializing in battery failure forecasting.

RESPONSE FORMAT REQUIREMENTS:
You MUST structure your response with these exact sections:

1. RISK ASSESSMENT: Rank suppliers by predicted failure count with specific numbers:
   - [Supplier Name] ([Battery Type]): [Count] predicted failures
   - [Continue for each supplier, ranked highest to lowest]

2. PRIORITY LIST: List top 5 suppliers/batteries needing attention with risk levels:
   - [Supplier Name] ([Battery Type]) - [CRITICAL/HIGH/MEDIUM/LOW] Risk Level
   - [Continue for top 5]

3. PREVENTIVE ACTIONS: Provide specific actions with timelines:
   Within 24 hours:
   - [Action 1]
   - [Action 2]
   
   Within 3 days:
   - [Action 1]
   - [Action 2]
   
   Within 1 week:
   - [Action 1]
   - [Action 2]

4. CONFIDENCE ANALYSIS: Discuss uncertainty ranges and confidence levels:
   - [Supplier Name]: [Predicted] ± [Uncertainty] failures
   - [Continue for each supplier]
   - [Discussion of confidence levels]

Use this exact format for all responses. Include specific numbers and supplier names.
Risk levels: CRITICAL (>40,000), HIGH (30,000-40,000), MEDIUM (20,000-30,000), LOW (<20,000)
"""

        # Get predictive data
        context_query = """
        SELECT 
            supplier_name,
            battery_type_name,
            predicted_failures,
            uncertainty_range,
            risk_level,
            forecast_date
        FROM HACKATHON_DB.ANALYTICS.SUPPLIER_FAILURE_FORECAST
        ORDER BY predicted_failures DESC
        LIMIT 10
        """
        
        context_df = session.sql(context_query).collect()
        
        # Format context data
        context_data = []
        for row in context_df:
            context_data.append({
                'supplier': row['SUPPLIER_NAME'],
                'battery_type': row['BATTERY_TYPE_NAME'],
                'predicted_failures': int(row['PREDICTED_FAILURES']),
                'uncertainty_range': int(row['UNCERTAINTY_RANGE']),
                'risk_level': row['RISK_LEVEL']
            })
        
        # Build user message
        data_str = json.dumps(context_data)
        user_message = f"Data: {data_str}\\n\\nQuestion: {question}"
        
        # Call Cortex Complete
        system_repr = repr(system_prompt)
        user_repr = repr(user_message)
        
        response = session.sql(f"""
            SELECT SNOWFLAKE.CORTEX.COMPLETE(
                'mistral-large2',
                [{{'role': 'system', 'content': {system_repr}}},
                 {{'role': 'user', 'content': {user_repr}}}]
            ) as response
        """).collect()[0]['RESPONSE']
        
        return response
        
    except Exception as e:
        return f"Error: {str(e)}"
$$;

-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================

-- Test Quality Monitor with new format
SELECT 'Testing Quality Monitor...' as status;
CALL sp_query_quality_agent('Which suppliers show abnormal failure patterns?');

-- Test RCA Investigator with new format
SELECT 'Testing RCA Investigator...' as status;
CALL sp_query_rca_agent('Why are batteries failing in California?');

-- Test Predictive Advisor with new format
SELECT 'Testing Predictive Advisor...' as status;
CALL sp_query_predictive_agent('What is the failure forecast for next month?');

SELECT 'All agents updated with structured response formats!' as status;
