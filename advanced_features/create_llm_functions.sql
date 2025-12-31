-- LLM helper functions for agents
-- Wrappers for Cortex LLM operations
-- Created: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

-- Function 1: Generate root cause explanations
CREATE OR REPLACE FUNCTION generate_root_cause_explanation(
    failure_data VARCHAR
)
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
    SELECT SNOWFLAKE.CORTEX.COMPLETE(
        'mistral-large',
        CONCAT(
            'You are an automotive quality analyst. Analyze this battery failure pattern and provide a concise root cause explanation: ',
            failure_data,
            '. Focus on supplier, component, and environmental factors. Keep response under 200 words.'
        )
    )
$$;

-- Function 2: Summarize anomaly patterns
CREATE OR REPLACE FUNCTION summarize_anomaly_pattern(
    anomaly_details VARCHAR
)
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
    SELECT SNOWFLAKE.CORTEX.SUMMARIZE(anomaly_details)
$$;

-- Function 3: Generate executive summary
CREATE OR REPLACE FUNCTION generate_executive_summary(
    detailed_report VARCHAR
)
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
    SELECT SNOWFLAKE.CORTEX.COMPLETE(
        'mistral-large',
        CONCAT(
            'Create a brief executive summary (3-4 sentences) of this quality report: ',
            detailed_report
        )
    )
$$;

-- ============================================================================
-- Function 4: Explain DTC code in plain language
-- ============================================================================
CREATE OR REPLACE FUNCTION explain_dtc_code(
    dtc_code VARCHAR,
    dtc_description VARCHAR
)
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
    SELECT SNOWFLAKE.CORTEX.COMPLETE(
        'mistral-large',
        CONCAT(
            'Explain this diagnostic trouble code in simple terms for a non-technical audience: ',
            'Code: ', dtc_code, ', Description: ', dtc_description,
            '. Keep it under 100 words.'
        )
    )
$$;

-- ============================================================================
-- Function 5: Generate preventive action recommendations
-- ============================================================================
CREATE OR REPLACE FUNCTION generate_preventive_actions(
    forecast_data VARCHAR,
    risk_level VARCHAR
)
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
    SELECT SNOWFLAKE.CORTEX.COMPLETE(
        'mistral-large',
        CONCAT(
            'Based on this failure forecast: ', forecast_data,
            ' with risk level: ', risk_level,
            ', recommend 3-5 specific preventive maintenance actions. Be concise and actionable.'
        )
    )
$$;

-- Verify functions were created
SHOW USER FUNCTIONS LIKE '%root_cause%' IN SCHEMA HACKATHON_DB.ANALYTICS;
SHOW USER FUNCTIONS LIKE '%anomaly%' IN SCHEMA HACKATHON_DB.ANALYTICS;
SHOW USER FUNCTIONS LIKE '%executive%' IN SCHEMA HACKATHON_DB.ANALYTICS;
SHOW USER FUNCTIONS LIKE '%dtc%' IN SCHEMA HACKATHON_DB.ANALYTICS;
SHOW USER FUNCTIONS LIKE '%preventive%' IN SCHEMA HACKATHON_DB.ANALYTICS;

-- ============================================================================
-- Test LLM functions with sample data
-- ============================================================================

-- Test 1: Generate root cause explanation
SELECT generate_root_cause_explanation(
    'Supplier: ACME Battery, Battery Type: Lithium-Ion, DTC Count: 1429 (expected: 252), Weather: Cold temperatures (-5°F), Date: 2022-02-13'
) AS root_cause_explanation;

-- Test 2: Explain DTC code
SELECT explain_dtc_code(
    'P1794',
    'Battery Voltage Circuit Malfunction'
) AS plain_language_explanation;

-- Test 3: Generate preventive actions
SELECT generate_preventive_actions(
    'Predicted 10,875 failures next week for Supplier 1, confidence interval: 6,017-15,733',
    'HIGH'
) AS recommended_actions;

-- ============================================================================
-- Verification complete
-- LLM functions ready for use
-- 3. Ready for agent and Streamlit integration
-- ============================================================================
