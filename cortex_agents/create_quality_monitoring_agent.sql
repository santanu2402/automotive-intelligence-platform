-- Quality monitoring agent setup
-- Real-time anomaly detection for battery failures
-- Created: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

-- Drop existing agent if it exists
DROP AGENT IF EXISTS quality_monitoring_agent;

-- Create Quality Monitoring Agent with specification
CREATE OR REPLACE AGENT quality_monitoring_agent
    COMMENT = 'Real-time quality monitoring and anomaly detection agent'
    PROFILE = '{"display_name": "Quality Monitor", "avatar": "quality-icon.png", "color": "blue"}'
    FROM SPECIFICATION
    $$
    models:
      orchestration: mistral-large
    
    orchestration:
      budget:
        seconds: 30
        tokens: 16000
    
    instructions:
      response: "You are a quality monitoring agent. Provide concise, data-driven insights about battery failure patterns and anomalies. Always cite specific numbers and dates."
      orchestration: "Use the semantic model to query anomaly data, daily features, and battery events. Focus on recent patterns and severity levels."
      system: "You are an automotive quality analyst specializing in battery failure detection and root cause analysis."
      sample_questions:
        - question: "Which suppliers show abnormal failure patterns today?"
          answer: "I'll analyze the anomaly alerts log to identify suppliers with recent abnormal patterns."
        - question: "Show me anomalies from the last 7 days"
          answer: "I'll query the anomaly alerts log for the past week and summarize the findings."
        - question: "Is this spike critical or seasonal?"
          answer: "I'll examine the severity classification and historical patterns to determine criticality."
    
    tools:
      - tool_spec:
          type: "cortex_analyst_text_to_sql"
          name: "QualityAnalyst"
          description: "Converts natural language questions to SQL queries for quality monitoring and anomaly detection"
    
    tool_resources:
      QualityAnalyst:
        semantic_view: "@HACKATHON_STAGE/semantic_models/quality_monitoring.yaml"
    $$;

-- Verify agent was created
SHOW AGENTS LIKE 'quality_monitoring_agent' IN SCHEMA HACKATHON_DB.ANALYTICS;

-- Test queries for quality monitoring

-- Test 1: Which suppliers show abnormal failure patterns?
-- Using Cortex LLM with anomaly context
SELECT SNOWFLAKE.CORTEX.COMPLETE(
    'mistral-large',
    CONCAT(
        'You are a quality monitoring agent. Based on the anomaly data, answer: Which suppliers show abnormal failure patterns? ',
        'Context: ', 
        (SELECT LISTAGG(
            CONCAT('Supplier: ', supplier_name, ', Severity: ', severity, ', Date: ', TO_CHAR(detected_at)),
            '; '
        ) FROM ANOMALY_ALERTS_LOG WHERE detected_at >= DATEADD(day, -7, CURRENT_TIMESTAMP()))
    )
) AS agent_response;

-- Test 2: Show recent anomalies summary
SELECT 
    supplier_name,
    battery_type_name,
    severity,
    COUNT(*) as anomaly_count,
    MAX(detected_at) as latest_anomaly
FROM ANOMALY_ALERTS_LOG
WHERE detected_at >= DATEADD(day, -7, CURRENT_TIMESTAMP())
GROUP BY supplier_name, battery_type_name, severity
ORDER BY anomaly_count DESC;

-- Test 3: Average DTC count by supplier
SELECT 
    supplier_id,
    AVG(dtc_count) as avg_dtc_count,
    AVG(roll7_mean) as avg_rolling_mean,
    STDDEV(dtc_count) as volatility
FROM DAILY_FEATURES
GROUP BY supplier_id
ORDER BY avg_dtc_count DESC;

-- Log agent interactions for debugging
INSERT INTO AGENT_RESPONSE_LOG (
    agent_name,
    user_question,
    agent_response,
    query_timestamp
)
SELECT 
    'quality_monitoring_agent' AS agent_name,
    'Test query: Quality monitoring setup complete' AS user_question,
    'Cortex Analyst integration ready with semantic model' AS agent_response,
    CURRENT_TIMESTAMP() AS query_timestamp;

-- Verify logging
SELECT * FROM AGENT_RESPONSE_LOG 
WHERE agent_name = 'quality_monitoring_agent'
ORDER BY query_timestamp DESC
LIMIT 5;

-- Verification checks
-- TODO: add more test cases for edge scenarios
