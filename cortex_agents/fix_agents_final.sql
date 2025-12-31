-- Final fix for expert agents
-- Uses complete historical dataset (no date filters)
-- Updated: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA PROCEDURES;

-- ============================================================================
-- AGENT 2: ROOT CAUSE ANALYSIS EXPERT (FIXED)
-- Uses ALL available data, not just recent data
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
    Expert Root Cause Analysis Agent - Uses ALL available historical data
    """
    import json
    from datetime import datetime
    
    try:
        # Build comprehensive RCA context using ALL data
        context_query = """
        WITH failure_patterns AS (
            SELECT 
                supplier_name,
                battery_type_name,
                dtc_error_code_text,
                COUNT(*) as failure_count,
                AVG(avg_temp_f) as avg_temperature,
                AVG(tot_snowfall_in) as avg_snowfall,
                COUNT(DISTINCT vehicle_state) as affected_states,
                MIN(event_date) as first_failure,
                MAX(event_date) as last_failure
            FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW
            GROUP BY supplier_name, battery_type_name, dtc_error_code_text
            HAVING COUNT(*) > 10
            ORDER BY failure_count DESC
            LIMIT 20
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
            LIMIT 15
        ),
        dtc_frequency AS (
            SELECT 
                dtc_error_code_text,
                dtc_description,
                frequency
            FROM HACKATHON_DB.ANALYTICS.DTC_ERROR_FREQUENCY_TABLE
            ORDER BY frequency DESC
            LIMIT 15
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
            fp.first_failure,
            fp.last_failure,
            sc.anode,
            sc.cathode,
            sc.total_failures as component_failures,
            CASE 
                WHEN fp.avg_temperature < 32 AND fp.avg_snowfall > 0 THEN 'Cold weather correlation - Batteries failing in freezing conditions'
                WHEN fp.avg_temperature > 90 THEN 'High temperature correlation - Heat-related degradation'
                WHEN sc.total_failures > 100 THEN 'Component quality issue - High failure rate for this battery chemistry'
                WHEN fp.failure_count > 50 THEN 'Systemic issue - Widespread failures across multiple states'
                ELSE 'Normal operating conditions'
            END as root_cause_indicator
        FROM failure_patterns fp
        LEFT JOIN dtc_frequency df ON fp.dtc_error_code_text = df.dtc_error_code_text
        LEFT JOIN supplier_correlation sc ON fp.supplier_name = sc.supplier_name 
            AND fp.battery_type_name = sc.battery_type_name
        ORDER BY fp.failure_count DESC
        LIMIT 15
        """
        
        context_df = session.sql(context_query).collect()
        
        if not context_df or len(context_df) == 0:
            return json.dumps({
                "agent": "root_cause_analysis_agent",
                "question": question,
                "response": "No failure data available in the system. Please ensure BATTERY_EVENTS_VIEW contains data.",
                "data_points": 0,
                "timestamp": str(datetime.now())
            })
        
        # Build detailed RCA context
        context_parts = []
        for row in context_df:
            context_parts.append(
                f"Supplier: {row['SUPPLIER_NAME'] or 'Unknown'}, "
                f"Battery: {row['BATTERY_TYPE_NAME'] or 'Unknown'}, "
                f"DTC: {row['DTC_ERROR_CODE_TEXT'] or 'Unknown'} ({row['DTC_DESCRIPTION'] or 'No description'}), "
                f"Total Failures: {row['FAILURE_COUNT'] or 0}, "
                f"Period: {row['FIRST_FAILURE']} to {row['LAST_FAILURE']}, "
                f"Avg Temp: {row['AVG_TEMPERATURE'] or 0:.1f}°F, "
                f"Snowfall: {row['AVG_SNOWFALL'] or 0:.1f}in, "
                f"States Affected: {row['AFFECTED_STATES'] or 0}, "
                f"Anode: {row['ANODE'] or 'Unknown'}, "
                f"Cathode: {row['CATHODE'] or 'Unknown'}, "
                f"Root Cause: {row['ROOT_CAUSE_INDICATOR'] or 'Unknown'}"
            )
        
        context = " | ".join(context_parts)
        
        # Use Cortex Complete with RCA expertise
        llm_query = f"""
        SELECT SNOWFLAKE.CORTEX.COMPLETE(
            'mistral-large',
            CONCAT(
                'You are an expert Root Cause Analysis (RCA) Agent for automotive battery failures. ',
                'Analyze the following REAL failure data and provide specific, data-driven insights. ',
                'Question: {question.replace("'", "''")} ',
                'ACTUAL FAILURE DATA: {context.replace("'", "''")} ',
                'Provide a detailed analysis with: ',
                '1) PRIMARY ROOT CAUSE: Identify the main cause with specific numbers from the data, ',
                '2) CONTRIBUTING FACTORS: List environmental and component factors, ',
                '3) AFFECTED SUPPLIERS: Name specific suppliers and their failure counts, ',
                '4) RECOMMENDATIONS: Provide 3-5 specific corrective actions. ',
                'Use ONLY the data provided. Be specific with supplier names, failure counts, and DTC codes.'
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

-- ============================================================================
-- AGENT 3: PREDICTIVE MAINTENANCE EXPERT (FIXED)
-- Uses ALL available forecast data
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
    Expert Predictive Maintenance Agent - Uses ALL available forecast data
    """
    import json
    from datetime import datetime
    
    try:
        # Build comprehensive forecast context using ALL data
        context_query = """
        WITH forecast_summary AS (
            SELECT 
                f.supplier_id,
                f.battery_type_id,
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
        ),
        supplier_names AS (
            SELECT DISTINCT 
                supplier_id, 
                FIRST_VALUE(supplier_name) OVER (PARTITION BY supplier_id ORDER BY event_date DESC) as supplier_name
            FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW
        ),
        battery_names AS (
            SELECT DISTINCT 
                battery_type_id,
                FIRST_VALUE(battery_type_name) OVER (PARTITION BY battery_type_id ORDER BY event_date DESC) as battery_type_name
            FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW
        ),
        risk_ranking AS (
            SELECT 
                fs.supplier_id,
                sn.supplier_name,
                fs.battery_type_id,
                bn.battery_type_name,
                SUM(fs.predicted_dtc_count) as total_predicted_failures,
                AVG(fs.uncertainty) as avg_uncertainty,
                MAX(fs.risk_level) as max_risk_level,
                MIN(fs.forecast_date) as next_forecast_date,
                MAX(fs.forecast_date) as last_forecast_date,
                COUNT(*) as forecast_periods
            FROM forecast_summary fs
            LEFT JOIN supplier_names sn ON fs.supplier_id = sn.supplier_id
            LEFT JOIN battery_names bn ON fs.battery_type_id = bn.battery_type_id
            GROUP BY fs.supplier_id, sn.supplier_name, fs.battery_type_id, bn.battery_type_name
            ORDER BY total_predicted_failures DESC
            LIMIT 15
        )
        SELECT 
            supplier_name,
            battery_type_name,
            total_predicted_failures,
            avg_uncertainty,
            max_risk_level,
            next_forecast_date,
            last_forecast_date,
            forecast_periods,
            CASE max_risk_level
                WHEN 'CRITICAL' THEN 'URGENT: Immediate inspection required - Schedule within 24 hours'
                WHEN 'HIGH' THEN 'HIGH PRIORITY: Urgent inspection needed - Schedule within 3 days'
                WHEN 'MEDIUM' THEN 'MEDIUM PRIORITY: Proactive inspection recommended - Schedule within 1 week'
                ELSE 'LOW PRIORITY: Normal monitoring - Continue regular maintenance schedule'
            END as recommended_action,
            CASE 
                WHEN total_predicted_failures > 1000 THEN 'CRITICAL ACTION: Increase inventory of replacement parts, alert all service centers'
                WHEN total_predicted_failures > 500 THEN 'HIGH ACTION: Alert service centers in affected regions, prepare additional capacity'
                WHEN total_predicted_failures > 200 THEN 'MEDIUM ACTION: Monitor closely and prepare service capacity'
                ELSE 'LOW ACTION: Standard monitoring and regular maintenance'
            END as preventive_measure
        FROM risk_ranking
        ORDER BY total_predicted_failures DESC
        """
        
        context_df = session.sql(context_query).collect()
        
        if not context_df or len(context_df) == 0:
            return json.dumps({
                "agent": "predictive_maintenance_agent",
                "question": question,
                "response": "No forecast data available. Please ensure WEEKLY_FORECAST_TABLE contains predictions.",
                "data_points": 0,
                "timestamp": str(datetime.now())
            })
        
        # Build detailed forecast context
        context_parts = []
        for row in context_df:
            supplier_name = row['SUPPLIER_NAME'] or 'Supplier ' + str(row.get('SUPPLIER_ID', 'Unknown'))
            context_parts.append(
                f"Supplier: {supplier_name}, "
                f"Battery: {row['BATTERY_TYPE_NAME'] or 'Unknown'}, "
                f"Predicted Failures: {row['TOTAL_PREDICTED_FAILURES'] or 0:.0f}, "
                f"Risk Level: {row['MAX_RISK_LEVEL'] or 'Unknown'}, "
                f"Uncertainty: ±{row['AVG_UNCERTAINTY'] or 0:.0f}, "
                f"Forecast Period: {row['NEXT_FORECAST_DATE']} to {row['LAST_FORECAST_DATE']} ({row['FORECAST_PERIODS']} periods), "
                f"Action: {row['RECOMMENDED_ACTION'] or 'No action needed'}, "
                f"Prevention: {row['PREVENTIVE_MEASURE'] or 'Standard monitoring'}"
            )
        
        context = " | ".join(context_parts)
        
        # Use Cortex Complete with predictive expertise
        llm_query = f"""
        SELECT SNOWFLAKE.CORTEX.COMPLETE(
            'mistral-large',
            CONCAT(
                'You are an expert Predictive Maintenance Agent for automotive battery systems. ',
                'Analyze the following REAL forecast data and provide specific, actionable recommendations. ',
                'Question: {question.replace("'", "''")} ',
                'ACTUAL FORECAST DATA: {context.replace("'", "''")} ',
                'Provide a detailed predictive analysis with: ',
                '1) RISK ASSESSMENT: Rank suppliers by predicted failure count with specific numbers, ',
                '2) PRIORITY LIST: List top 5 suppliers/batteries needing attention with risk levels, ',
                '3) PREVENTIVE ACTIONS: Provide specific actions with timelines (24 hours, 3 days, 1 week), ',
                '4) CONFIDENCE ANALYSIS: Discuss uncertainty ranges and confidence levels. ',
                'Use ONLY the data provided. Be specific with supplier names, predicted failure counts, and timelines.'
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

-- ============================================================================
-- TEST THE FIXED AGENTS
-- ============================================================================

SELECT '=== Testing RCA Agent with ALL data ===' as status;
CALL sp_query_rca_agent('What are the top failure patterns?');

SELECT '=== Testing Predictive Agent with ALL data ===' as status;
CALL sp_query_predictive_agent('Which suppliers have highest predicted failures?');

SELECT '✅ Agents fixed to use ALL available data!' as status;
