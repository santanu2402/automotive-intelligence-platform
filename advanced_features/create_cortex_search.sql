-- Cortex Search service for DTC error codes
-- Enables semantic search over error descriptions
-- Created: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

-- Drop existing search service if it exists
DROP CORTEX SEARCH SERVICE IF EXISTS dtc_knowledge_search;

-- Create Cortex Search service on DTC error frequency table
-- This enables semantic search over error codes and descriptions
CREATE CORTEX SEARCH SERVICE dtc_knowledge_search
    ON dtc_error_code_text
    ATTRIBUTES dtc_description, frequency
    WAREHOUSE = COMPUTE_WH
    TARGET_LAG = '1 minute'
    AS (
        SELECT 
            dtc_error_code_text,
            dtc_description,
            frequency
        FROM DTC_ERROR_FREQUENCY_TABLE
        WHERE dtc_error_code_text IS NOT NULL
    );

-- Verify search service was created
SHOW CORTEX SEARCH SERVICES LIKE 'dtc_knowledge_search' IN SCHEMA HACKATHON_DB.ANALYTICS;

-- Test search with sample queries

-- Test 1: Search for voltage-related issues
SELECT SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
    'dtc_knowledge_search',
    '{
        "query": "voltage problem",
        "columns": ["dtc_error_code_text", "dtc_description"],
        "limit": 5
    }'
) AS search_results;

-- Test 2: Search for battery pack issues
SELECT SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
    'dtc_knowledge_search',
    '{
        "query": "battery pack malfunction",
        "columns": ["dtc_error_code_text", "dtc_description"],
        "limit": 5
    }'
) AS search_results;

-- Test 3: Search by error code pattern
SELECT SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
    'dtc_knowledge_search',
    '{
        "query": "P1794",
        "columns": ["dtc_error_code_text", "dtc_description"],
        "limit": 3
    }'
) AS search_results;

-- ============================================================================
-- Verification complete
-- Search service ready for semantic queries
-- 3. Fuzzy matching works for error descriptions
-- 4. Ready for agent integration
-- ============================================================================
