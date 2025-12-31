-- Forecasting stored procedures
-- Generates 30-day failure forecasts
-- Created: Dec 2024

USE SCHEMA HACKATHON_DB.PROCEDURES;

-- Procedure: sp_generate_forecasts
-- Generates 30-day forecasts and stores results

CREATE OR REPLACE PROCEDURE HACKATHON_DB.PROCEDURES.sp_generate_forecasts()
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.10'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'generate_forecasts'
AS
$$
def generate_forecasts(snowpark_session):
    """
    Generate 30-day forecasts using simple linear extrapolation.
    
    This procedure:
    1. Analyzes recent trends in WEEKLY_FEATURES
    2. Generates 4-week forecasts for each supplier/battery combination
    3. Stores results in WEEKLY_FORECAST_TABLE
    """
    try:
        # Recreate WEEKLY_FORECAST_TABLE
        snowpark_session.sql("""
            CREATE OR REPLACE TABLE HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE (
                forecast_date DATE,
                supplier_id NUMBER,
                battery_type_id NUMBER,
                predicted_dtc_count NUMBER,
                confidence_low NUMBER,
                confidence_high NUMBER,
                generated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
            )
        """).collect()
        
        # Generate simple forecasts based on recent trends
        forecast_sql = """
        INSERT INTO HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE (
            forecast_date,
            supplier_id,
            battery_type_id,
            predicted_dtc_count,
            confidence_low,
            confidence_high
        )
        WITH recent_data AS (
            SELECT
                supplier_id,
                battery_type_id,
                week_start,
                weekly_dtc_total,
                AVG(weekly_dtc_total) OVER (
                    PARTITION BY supplier_id, battery_type_id
                    ORDER BY week_start
                    ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
                ) as avg_recent,
                STDDEV(weekly_dtc_total) OVER (
                    PARTITION BY supplier_id, battery_type_id
                    ORDER BY week_start
                    ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
                ) as stddev_recent
            FROM HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES
        ),
        latest_week AS (
            SELECT
                supplier_id,
                battery_type_id,
                MAX(week_start) as last_week,
                AVG(avg_recent) as baseline,
                AVG(stddev_recent) as uncertainty
            FROM recent_data
            GROUP BY supplier_id, battery_type_id
        ),
        forecast_weeks AS (
            SELECT 1 as week_offset UNION ALL
            SELECT 2 UNION ALL
            SELECT 3 UNION ALL
            SELECT 4
        )
        SELECT
            DATEADD(week, fw.week_offset, lw.last_week) as forecast_date,
            lw.supplier_id,
            lw.battery_type_id,
            ROUND(lw.baseline) as predicted_dtc_count,
            ROUND(lw.baseline - (1.96 * COALESCE(lw.uncertainty, lw.baseline * 0.1))) as confidence_low,
            ROUND(lw.baseline + (1.96 * COALESCE(lw.uncertainty, lw.baseline * 0.1))) as confidence_high
        FROM latest_week lw
        CROSS JOIN forecast_weeks fw
        WHERE lw.baseline IS NOT NULL
        """
        
        snowpark_session.sql(forecast_sql).collect()
        
        # Get count of forecasts
        count_result = snowpark_session.sql("""
            SELECT COUNT(*) as cnt 
            FROM HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE
        """).collect()
        
        forecast_count = count_result[0]['CNT']
        
        # Get summary stats
        summary_result = snowpark_session.sql("""
            SELECT 
                COUNT(DISTINCT supplier_id) as suppliers,
                COUNT(DISTINCT forecast_date) as weeks,
                ROUND(AVG(predicted_dtc_count), 2) as avg_predicted
            FROM HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE
        """).collect()
        
        summary = summary_result[0]
        
        return f"SUCCESS: Generated {forecast_count} forecasts for {summary['SUPPLIERS']} suppliers over {summary['WEEKS']} weeks. Avg predicted: {summary['AVG_PREDICTED']}"
        
    except Exception as e:
        return f"ERROR: Failed to generate forecasts - {str(e)}"
$$;

-- ============================================================================
-- Grant permissions
-- ============================================================================

GRANT USAGE ON PROCEDURE HACKATHON_DB.PROCEDURES.sp_generate_forecasts() TO ROLE ACCOUNTADMIN;

-- ============================================================================
-- Test the procedure
-- ============================================================================

CALL HACKATHON_DB.PROCEDURES.sp_generate_forecasts();

-- ============================================================================
-- View forecast results
-- ============================================================================

SELECT 
    forecast_date,
    supplier_id,
    battery_type_id,
    predicted_dtc_count,
    confidence_low,
    confidence_high
FROM HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE
ORDER BY forecast_date, supplier_id
LIMIT 20;
