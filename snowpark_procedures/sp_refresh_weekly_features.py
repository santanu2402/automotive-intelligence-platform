"""
Weekly feature refresh procedure with weather data integration

Aggregates weekly stats and joins with weather data for analysis.
"""

from snowflake.snowpark import Session
from snowflake.snowpark.functions import col, count, avg, sum as sum_, date_trunc
import snowflake.snowpark.types as T


def sp_refresh_weekly_features(session: Session) -> str:
    """
    Refresh the WEEKLY_FEATURES table with weekly aggregations.
    
    This procedure:
    1. Reads from BATTERY_EVENTS_VIEW
    2. Aggregates by week, supplier, and battery type
    3. Includes weather features (temp, wind, snowfall)
    4. Truncates and reloads WEEKLY_FEATURES table
    
    Args:
        session: Snowpark session object
        
    Returns:
        str: Success message with row count
    """
    try:
        # Read source data
        battery_events = session.table("HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW")
        
        # Aggregate by week
        weekly_features = battery_events.group_by(
            date_trunc("WEEK", col("EVENT_DATE")).alias("WEEK_START"),
            col("SUPPLIER_ID"),
            col("BATTERY_TYPE_ID")
        ).agg(
            count("*").alias("WEEKLY_DTC_TOTAL"),
            avg(col("AVG_TEMP_F")).alias("AVG_WEEK_TEMP_F"),
            avg(col("AVG_WIND_SPEED_MPH")).alias("AVG_WEEK_WIND_MPH"),
            sum_(col("TOT_SNOWFALL_IN")).alias("TOTAL_SNOWFALL_IN")
        ).select(
            col("WEEK_START"),
            col("SUPPLIER_ID"),
            col("BATTERY_TYPE_ID"),
            col("WEEKLY_DTC_TOTAL"),
            col("AVG_WEEK_TEMP_F"),
            col("AVG_WEEK_WIND_MPH"),
            col("TOTAL_SNOWFALL_IN")
        ).order_by(col("WEEK_START").desc())
        
        # Truncate existing table
        session.sql("TRUNCATE TABLE IF EXISTS HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES").collect()
        
        # Write to WEEKLY_FEATURES table
        weekly_features.write.mode("append").save_as_table("HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES")
        
        # Get row count
        row_count = session.table("HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES").count()
        
        return f"SUCCESS: Refreshed WEEKLY_FEATURES with {row_count} rows"
        
    except Exception as e:
        return f"ERROR: Failed to refresh WEEKLY_FEATURES - {str(e)}"


# Register the stored procedure
def register_procedure(session: Session):
    """Register the stored procedure in Snowflake"""
    session.sproc.register(
        func=sp_refresh_weekly_features,
        name="sp_refresh_weekly_features",
        packages=["snowflake-snowpark-python"],
        is_permanent=True,
        stage_location="@HACKATHON_DB.PROCEDURES.PROCEDURE_STAGE",
        replace=True
    )
