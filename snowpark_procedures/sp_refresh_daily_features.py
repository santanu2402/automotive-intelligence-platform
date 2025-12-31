"""
Daily feature refresh procedure with rolling statistics

Computes 7-day rolling windows for anomaly detection.
"""

from snowflake.snowpark import Session
from snowflake.snowpark.functions import col, count, avg, stddev
from snowflake.snowpark.window import Window
import snowflake.snowpark.types as T


def sp_refresh_daily_features(session: Session) -> str:
    """
    Refresh the DAILY_FEATURES table with rolling 7-day mean and stddev.
    
    This procedure:
    1. Reads from DAILY_DTC_COUNTS
    2. Computes 7-day rolling statistics partitioned by supplier and battery type
    3. Truncates and reloads DAILY_FEATURES table
    
    Args:
        session: Snowpark session object
        
    Returns:
        str: Success message with row count
    """
    try:
        # Read source data
        daily_counts = session.table("HACKATHON_DB.ANALYTICS.DAILY_DTC_COUNTS")
        
        # Define window for rolling statistics
        # Partition by supplier_id and battery_type_id
        # Order by event_date
        # 7-day window: 6 preceding rows + current row
        window_spec = (
            Window.partition_by(col("SUPPLIER_ID"), col("BATTERY_TYPE_ID"))
            .order_by(col("EVENT_DATE"))
            .rows_between(Window.ROWS_BETWEEN_UNBOUNDED_PRECEDING, Window.CURRENT_ROW)
        )
        
        # Calculate rolling statistics
        daily_features = daily_counts.select(
            col("EVENT_DATE"),
            col("SUPPLIER_ID"),
            col("BATTERY_TYPE_ID"),
            col("DTC_COUNT"),
            avg(col("DTC_COUNT")).over(window_spec).alias("ROLL7_MEAN"),
            stddev(col("DTC_COUNT")).over(window_spec).alias("ROLL7_STD")
        )
        
        # Truncate existing table
        session.sql("TRUNCATE TABLE IF EXISTS HACKATHON_DB.ANALYTICS.DAILY_FEATURES").collect()
        
        # Write to DAILY_FEATURES table
        daily_features.write.mode("append").save_as_table("HACKATHON_DB.ANALYTICS.DAILY_FEATURES")
        
        # Get row count
        row_count = session.table("HACKATHON_DB.ANALYTICS.DAILY_FEATURES").count()
        
        return f"SUCCESS: Refreshed DAILY_FEATURES with {row_count} rows"
        
    except Exception as e:
        return f"ERROR: Failed to refresh DAILY_FEATURES - {str(e)}"


# Register the stored procedure
def register_procedure(session: Session):
    """Register the stored procedure in Snowflake"""
    session.sproc.register(
        func=sp_refresh_daily_features,
        name="sp_refresh_daily_features",
        packages=["snowflake-snowpark-python"],
        is_permanent=True,
        stage_location="@HACKATHON_DB.PROCEDURES.PROCEDURE_STAGE",
        replace=True
    )
