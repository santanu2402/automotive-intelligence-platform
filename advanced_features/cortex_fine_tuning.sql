-- Cortex fine-tuning for domain expertise
-- Custom model training from agent logs
-- Created: Dec 2024

-- Use the correct database and schema
USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

-- Step 1: Collect agent interaction logs

SELECT 
    agent_name,
    COUNT(*) as total_queries,
    COUNT(DISTINCT user_question) as unique_questions,
    AVG(LENGTH(final_answer)) as avg_response_length
FROM AGENT_RESPONSE_LOG
GROUP BY agent_name
ORDER BY total_queries DESC;

-- View sample interactions
SELECT 
    timestamp,
    agent_name,
    user_question,
    interpreted_query,
    final_answer
FROM AGENT_RESPONSE_LOG
ORDER BY timestamp DESC
LIMIT 10;

-- Step 2: Prepare training dataset

CREATE OR REPLACE TABLE CORTEX_TRAINING_DATA AS
SELECT 
    -- Input: User question or scenario
    user_question as input_text,
    
    -- Output: Expected response with domain knowledge
    final_answer as output_text,
    
    -- Metadata
    agent_name as domain_category,
    timestamp as created_at
FROM AGENT_RESPONSE_LOG
WHERE 
    -- Filter for high-quality responses
    LENGTH(final_answer) > 50
    AND final_answer NOT LIKE '%error%'
    AND final_answer NOT LIKE '%unable%'
    
UNION ALL

-- Add domain-specific training examples for battery failures
SELECT 
    'What causes battery failures in cold weather?' as input_text,
    'Battery failures in cold weather are primarily caused by reduced chemical reaction rates in the battery cells. Low temperatures increase internal resistance, reducing available capacity. Lithium-ion batteries are particularly sensitive, showing 20-30% capacity loss below 0°C. Key factors include: 1) Electrolyte viscosity increases, 2) Lithium plating on anodes, 3) Reduced charge acceptance. Suppliers should focus on cold-weather battery chemistry and thermal management systems.' as output_text,
    'root_cause_analysis' as domain_category,
    CURRENT_TIMESTAMP() as created_at

UNION ALL

SELECT 
    'How do I identify a critical battery anomaly?' as input_text,
    'Critical battery anomalies are identified by: 1) DTC count exceeding 3 standard deviations from rolling 7-day mean, 2) Sudden spike in failure rate (>50% increase), 3) Multiple suppliers affected simultaneously, 4) Correlation with specific battery chemistry or component. The anomaly detection model flags these as CRITICAL severity. Immediate actions: Review affected VINs, contact supplier, analyze environmental factors, check for recalls.' as output_text,
    'quality_monitoring' as domain_category,
    CURRENT_TIMESTAMP() as created_at

UNION ALL

SELECT 
    'What battery types are most reliable?' as input_text,
    'Battery reliability varies by chemistry and application. Based on historical data: 1) Lithium Iron Phosphate (LFP) shows highest cycle life (2000-3000 cycles), 2) Nickel Manganese Cobalt (NMC) offers best energy density but moderate lifespan, 3) Lithium Titanate (LTO) excels in fast charging and cold weather. Failure rates: LFP 2-3%, NMC 4-6%, Lead-Acid 8-12%. Supplier quality and manufacturing processes significantly impact reliability.' as output_text,
    'predictive_maintenance' as domain_category,
    CURRENT_TIMESTAMP() as created_at

UNION ALL

SELECT 
    'Explain the relationship between temperature and battery degradation' as input_text,
    'Temperature is the primary environmental factor affecting battery degradation. High temperatures (>35°C) accelerate chemical reactions, causing: 1) Electrolyte decomposition, 2) SEI layer growth, 3) Active material dissolution. Each 10°C increase doubles degradation rate. Cold temperatures (<0°C) cause: 1) Lithium plating, 2) Reduced capacity, 3) Increased internal resistance. Optimal operating range: 15-25°C. Thermal management systems are critical for longevity.' as output_text,
    'root_cause_analysis' as domain_category,
    CURRENT_TIMESTAMP() as created_at

UNION ALL

SELECT 
    'How do I forecast battery failures for next month?' as input_text,
    'Battery failure forecasting uses ensemble methods combining: 1) Historical failure patterns (ARIMA), 2) Weather data (temperature, humidity), 3) Production volume trends, 4) Supplier quality metrics. The model generates 30-day predictions with 95% confidence intervals. Key inputs: weekly DTC totals, rolling statistics, exogenous weather features. Accuracy: MAPE ~15%, R² ~0.75. Review forecasts weekly and adjust for known events (recalls, seasonal patterns).' as output_text,
    'predictive_maintenance' as domain_category,
    CURRENT_TIMESTAMP() as created_at

UNION ALL

SELECT 
    'What are common DTC codes for battery issues?' as input_text,
    'Common battery-related DTC codes: P0560 (System Voltage Malfunction), P0562 (System Voltage Low), P0563 (System Voltage High), P1794 (Battery Temperature Sensor), P0A80 (Replace Hybrid Battery Pack), P3000-P3099 (Battery Management System). P0562 indicates charging system failure or weak battery. P0A80 suggests end-of-life. P1794 points to thermal management issues. Always check for multiple related codes and environmental conditions.' as output_text,
    'quality_monitoring' as domain_category,
    CURRENT_TIMESTAMP() as created_at

UNION ALL

SELECT 
    'How do supplier quality issues manifest in data?' as input_text,
    'Supplier quality issues show distinct patterns: 1) Elevated DTC counts for specific supplier-battery combinations, 2) Clustering of failures by production batch/date, 3) Geographic concentration if shipping/storage issues, 4) Specific component failures (cells, BMS, connectors). Statistical indicators: >2 std dev from supplier mean, increasing trend over 4+ weeks, correlation with specific components. Root cause often: manufacturing defects, material quality, process control issues.' as output_text,
    'root_cause_analysis' as domain_category,
    CURRENT_TIMESTAMP() as created_at

UNION ALL

SELECT 
    'What preventive actions reduce battery failures?' as input_text,
    'Effective preventive actions: 1) Thermal management - maintain 15-25°C operating range, 2) Charge management - avoid deep discharge (<20%) and overcharge (>90%), 3) Regular diagnostics - monthly capacity tests, 4) Environmental protection - moisture and vibration control, 5) Supplier audits - quarterly quality reviews. Predictive maintenance based on: age, cycle count, capacity fade rate, temperature exposure history. Replace when capacity <80% of nominal.' as output_text,
    'predictive_maintenance' as domain_category,
    CURRENT_TIMESTAMP() as created_at

UNION ALL

SELECT 
    'How do I interpret anomaly severity levels?' as input_text,
    'Anomaly severity classification: LOW (1-2 std dev) - monitor, no immediate action; MEDIUM (2-2.5 std dev) - investigate within 48 hours; HIGH (2.5-3 std dev) - investigate within 24 hours, notify stakeholders; CRITICAL (>3 std dev) - immediate action, email alerts, potential recall assessment. Severity considers: deviation magnitude, affected population, trend direction, supplier history. CRITICAL anomalies trigger automated notifications to quality team.' as output_text,
    'quality_monitoring' as domain_category,
    CURRENT_TIMESTAMP() as created_at

UNION ALL

SELECT 
    'What weather conditions impact battery performance most?' as input_text,
    'Weather impact ranking: 1) Temperature (highest impact) - affects all battery chemistries, 2) Humidity - causes corrosion and electrical issues, 3) Altitude - reduces cooling efficiency, 4) Precipitation - indirect via temperature. Cold weather (<0°C): 20-30% capacity loss, increased internal resistance. Hot weather (>35°C): accelerated degradation, thermal runaway risk. Wind affects cooling. Snowfall correlates with cold-weather failures. Model includes: avg_temp, wind_speed, snowfall as exogenous features.' as output_text,
    'root_cause_analysis' as domain_category,
    CURRENT_TIMESTAMP() as created_at;

-- Verify training data
SELECT 
    domain_category,
    COUNT(*) as example_count,
    AVG(LENGTH(input_text)) as avg_input_length,
    AVG(LENGTH(output_text)) as avg_output_length
FROM CORTEX_TRAINING_DATA
GROUP BY domain_category
ORDER BY example_count DESC;

-- ============================================================================
-- Step 3: Format Training Data for Cortex Fine-Tuning
-- ============================================================================
-- Cortex fine-tuning requires JSONL format with specific structure

CREATE OR REPLACE TABLE CORTEX_TRAINING_JSONL AS
SELECT 
    OBJECT_CONSTRUCT(
        'messages', ARRAY_CONSTRUCT(
            OBJECT_CONSTRUCT(
                'role', 'user',
                'content', input_text
            ),
            OBJECT_CONSTRUCT(
                'role', 'assistant',
                'content', output_text
            )
        ),
        'metadata', OBJECT_CONSTRUCT(
            'domain', domain_category,
            'created_at', created_at
        )
    ) as training_example
FROM CORTEX_TRAINING_DATA;

-- Export to stage for fine-tuning
CREATE STAGE IF NOT EXISTS CORTEX_TRAINING_STAGE;

COPY INTO @CORTEX_TRAINING_STAGE/battery_domain_training.jsonl
FROM (
    SELECT TO_JSON(training_example) as json_line
    FROM CORTEX_TRAINING_JSONL
)
FILE_FORMAT = (TYPE = 'JSON')
SINGLE = TRUE
OVERWRITE = TRUE;

-- ============================================================================
-- Step 4: Create fine-tuning job (conceptual - requires Snowflake UI)
-- Note: Cortex fine-tuning is typically done through Snowflake UI or API
-- This section documents the process

/*
Fine-tuning process:
- Collect 100+ high-quality examples from agent logs
- Format as question-answer pairs
- Use Snowflake UI or API to create fine-tuning job
- Test and validate the custom model
*/

1. Navigate to Snowflake UI → AI & ML → Cortex Fine-Tuning

2. Create New Fine-Tuning Job:
   - Base Model: mistral-large or llama2-70b-chat
   - Training Data: @CORTEX_TRAINING_STAGE/battery_domain_training.jsonl
   - Validation Split: 10%
   - Epochs: 3-5
   - Learning Rate: 2e-5
   - Batch Size: 4

3. Configure Job:
   - Job Name: battery_domain_expert_v1
   - Description: Fine-tuned model for automotive battery failure analysis
   - Tags: automotive, battery, quality, predictive

4. Monitor Training:
   - Track loss curves
   - Validate on held-out examples
   - Check for overfitting

5. Deploy Fine-Tuned Model:
   - Model Name: BATTERY_DOMAIN_EXPERT
   - Endpoint: Available via SNOWFLAKE.CORTEX.COMPLETE()
   - Integration: Update agent configurations

6. Evaluate Performance:
   - Compare responses to base model
   - Measure domain accuracy
   - Collect user feedback
*/

-- ============================================================================
-- Step 5: Test Fine-Tuned Model (After Deployment)
-- ============================================================================
-- Test the fine-tuned model with domain-specific queries

-- Example test queries
CREATE OR REPLACE TABLE FINE_TUNING_TEST_QUERIES AS
SELECT * FROM (VALUES
    ('What causes sudden battery capacity loss?'),
    ('How do I identify a failing battery supplier?'),
    ('What are the best practices for battery thermal management?'),
    ('Explain the impact of fast charging on battery lifespan'),
    ('How do I interpret confidence intervals in failure forecasts?')
) AS t(test_question);

-- Function to test fine-tuned model (after deployment)
CREATE OR REPLACE FUNCTION test_fine_tuned_model(question STRING)
RETURNS STRING
LANGUAGE SQL
AS
$$
    SELECT SNOWFLAKE.CORTEX.COMPLETE(
        'battery_domain_expert_v1',  -- Fine-tuned model name
        CONCAT('You are an expert in automotive battery quality and failure analysis. ', question)
    )
$$;

-- Compare base model vs fine-tuned model
SELECT 
    test_question,
    -- Base model response
    SNOWFLAKE.CORTEX.COMPLETE('mistral-large', test_question) as base_model_response,
    -- Fine-tuned model response (after deployment)
    test_fine_tuned_model(test_question) as fine_tuned_response
FROM FINE_TUNING_TEST_QUERIES
LIMIT 3;

-- ============================================================================
-- Step 6: Update Agent Configurations
-- ============================================================================
-- Update Cortex Agents to use fine-tuned model

-- Update Quality Monitoring Agent
ALTER AGENT quality_monitoring_agent
SET LLM_MODEL = 'battery_domain_expert_v1';

-- Update Root Cause Analysis Agent
ALTER AGENT root_cause_analysis_agent
SET LLM_MODEL = 'battery_domain_expert_v1';

-- Update Predictive Maintenance Agent
ALTER AGENT predictive_maintenance_agent
SET LLM_MODEL = 'battery_domain_expert_v1';

-- Verify agent configurations
SHOW AGENTS;

-- ============================================================================
-- Step 7: Monitor Fine-Tuned Model Performance
-- ============================================================================
-- Track performance metrics for fine-tuned model

CREATE OR REPLACE TABLE FINE_TUNED_MODEL_METRICS AS
SELECT 
    agent_name,
    COUNT(*) as total_queries,
    AVG(LENGTH(final_answer)) as avg_response_length,
    AVG(CASE 
        WHEN final_answer LIKE '%battery%' OR final_answer LIKE '%failure%' 
        THEN 1 ELSE 0 
    END) as domain_relevance_score,
    COUNT(DISTINCT user_question) as unique_questions,
    MIN(timestamp) as first_query,
    MAX(timestamp) as last_query
FROM AGENT_RESPONSE_LOG
WHERE timestamp > CURRENT_TIMESTAMP() - INTERVAL '7 days'
GROUP BY agent_name;

-- View metrics
SELECT * FROM FINE_TUNED_MODEL_METRICS;

-- ============================================================================
-- Step 8: Continuous Improvement
-- ============================================================================
-- Collect feedback and prepare for next fine-tuning iteration

CREATE OR REPLACE TABLE FINE_TUNING_FEEDBACK AS
SELECT 
    timestamp,
    agent_name,
    user_question,
    final_answer,
    -- Placeholder for user feedback (to be collected via UI)
    NULL as user_rating,
    NULL as feedback_comments,
    NULL as is_accurate
FROM AGENT_RESPONSE_LOG
WHERE timestamp > CURRENT_TIMESTAMP() - INTERVAL '30 days';

-- Query for improvement opportunities
SELECT 
    agent_name,
    user_question,
    final_answer,
    LENGTH(final_answer) as response_length
FROM FINE_TUNING_FEEDBACK
WHERE 
    -- Short responses might indicate poor understanding
    LENGTH(final_answer) < 100
    OR final_answer LIKE '%I don''t know%'
    OR final_answer LIKE '%unable to%'
ORDER BY timestamp DESC
LIMIT 20;

-- ============================================================================
-- Step 9: A/B Testing Framework
-- ============================================================================
-- Compare fine-tuned model vs base model performance

CREATE OR REPLACE TABLE AB_TEST_RESULTS AS
SELECT 
    test_question,
    'base_model' as model_type,
    SNOWFLAKE.CORTEX.COMPLETE('mistral-large', test_question) as response,
    CURRENT_TIMESTAMP() as test_timestamp
FROM FINE_TUNING_TEST_QUERIES

UNION ALL

SELECT 
    test_question,
    'fine_tuned_model' as model_type,
    test_fine_tuned_model(test_question) as response,
    CURRENT_TIMESTAMP() as test_timestamp
FROM FINE_TUNING_TEST_QUERIES;

-- Analyze A/B test results
SELECT 
    model_type,
    COUNT(*) as total_responses,
    AVG(LENGTH(response)) as avg_response_length,
    AVG(CASE 
        WHEN response LIKE '%battery%' THEN 1 ELSE 0 
    END) * 100 as domain_keyword_percentage
FROM AB_TEST_RESULTS
GROUP BY model_type;

-- Note: retrain quarterly with new data, monitor for overfitting
-- TODO: implement A/B testing framework for gradual rollout

-- ============================================================================
-- Summary
-- ============================================================================
SELECT 
    'Training Data Prepared' as step,
    (SELECT COUNT(*) FROM CORTEX_TRAINING_DATA) as record_count,
    'Ready for fine-tuning' as status
UNION ALL
SELECT 
    'JSONL Format Created' as step,
    (SELECT COUNT(*) FROM CORTEX_TRAINING_JSONL) as record_count,
    'Exported to stage' as status
UNION ALL
SELECT 
    'Test Queries Prepared' as step,
    (SELECT COUNT(*) FROM FINE_TUNING_TEST_QUERIES) as record_count,
    'Ready for evaluation' as status;
