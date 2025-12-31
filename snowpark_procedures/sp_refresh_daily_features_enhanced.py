"""
Daily feature refresh procedure - enhanced version with proper rolling windows

This took way too long to get right. The original version had cumulative windows
instead of true rolling windows. Fixed in Dec 2024 after noticing weird patterns
in the anomaly detection.

TODO: Maybe add more weather features? humidity could be useful
TODO: Test with larger datasets (currently ~400k rows)
"""

from snowflake.snowpark import Session
from snowflake.snowpark.functions import (
    col, count, avg, stddev, sum as sum_, min as min_, max as max_,
    lag, dayofweek, month, quarter, when
)
from snowflake.snowpark.window import Window
import snowflake.snowpark.types as T


def sp_refresh_daily_features_enhanced(session: Session) -> str:
    """
    Refresh the DAILY_FEATURES_ENHANCED table with enhanced ML features.
    
    This procedure:
    1. Reads from BATTERY_EVENTS_VIEW
    2. Aggregates daily by supplier, battery type, and DTC code
    3. Computes CORRECTED 7-day and 30-day rolling statistics
    4. Adds lag features, rate of change, temporal features
    5. Calculates anomaly scores (z-scores)
    6. Truncates and reloads DAILY_FEATURES_ENHANCED table
    
    Args:
        session: Snowpark session object
        
    Returns:
        str: Success message with row count
    """
    try:
        # Read source data
        battery_events = session.table("HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW")
        
        # Daily aggregation - group by date, supplier, battery type, and error code
        daily_base = battery_events.group_by(
            col("EVENT_DATE"),
            col("SUPPLIER_ID"),
            col("SUPPLIER_NAME"),
            col("BATTERY_TYPE_ID"),
            col("BATTERY_TYPE_NAME"),
            col("DTC_ERROR_CODE_TEXT")
        ).agg(
            count("*").alias("DTC_COUNT"),
            avg(col("DIST_IN_M")).alias("AVG_DISTANCE_M"),
            sum_(col("DIST_IN_M")).alias("TOTAL_DISTANCE_M"),
            avg(col("AVG_TEMP_F")).alias("AVG_TEMP_F"),
            avg(col("AVG_WIND_SPEED_MPH")).alias("AVG_WIND_SPEED_MPH"),
            sum_(col("TOT_PRECIPITATION_IN")).alias("TOTAL_PRECIPITATION_IN"),
            sum_(col("TOT_SNOWFALL_IN")).alias("TOTAL_SNOWFALL_IN"),
            count(col("CAR_ID").distinct()).alias("UNIQUE_VEHICLES"),
            count(col("VEHICLE_STATE").distinct()).alias("UNIQUE_STATES")
        )
        
        # Define window specs for rolling calculations
        # Note: rows_between(6, CURRENT_ROW) gives us 7 days total (6 + current)
        # This was wrong before - was using unbounded preceding which gave cumulative stats
        window_7d = (
            Window.partition_by(
                col("SUPPLIER_ID"), 
                col("BATTERY_TYPE_ID"), 
                col("DTC_ERROR_CODE_TEXT")
            )
            .order_by(col("EVENT_DATE"))
            .rows_between(6, Window.CURRENT_ROW)
        )
        
        # 30-day rolling window
        window_30d = (
            Window.partition_by(
                col("SUPPLIER_ID"), 
                col("BATTERY_TYPE_ID"), 
                col("DTC_ERROR_CODE_TEXT")
            )
            .order_by(col("EVENT_DATE"))
            .rows_between(29, Window.CURRENT_ROW)  # 29 preceding + current = 30 days
        )
        
        # Window for lag features
        window_lag = (
            Window.partition_by(
                col("SUPPLIER_ID"), 
                col("BATTERY_TYPE_ID"), 
                col("DTC_ERROR_CODE_TEXT")
            )
            .order_by(col("EVENT_DATE"))
        )
        
        # Calculate rolling stats and lags
        # These are the main features for the ML models
        rolling_stats = daily_base.select(
            "*",
            # 7-day rolling stats
            avg(col("DTC_COUNT")).over(window_7d).alias("ROLL7_MEAN"),
            stddev(col("DTC_COUNT")).over(window_7d).alias("ROLL7_STD"),
            
            # 30-day rolling stats
            avg(col("DTC_COUNT")).over(window_30d).alias("ROLL30_MEAN"),
            stddev(col("DTC_COUNT")).over(window_30d).alias("ROLL30_STD"),
            
            # Lag features - useful for detecting sudden changes
            lag(col("DTC_COUNT"), 1).over(window_lag).alias("DTC_COUNT_LAG1"),
            lag(col("DTC_COUNT"), 7).over(window_lag).alias("DTC_COUNT_LAG7")
        )
        
        # Add derived features
        daily_features = rolling_stats.select(
            "*",
            # Rate of change - helps catch sudden spikes
            (col("DTC_COUNT") - col("DTC_COUNT_LAG1")).alias("DTC_COUNT_CHANGE_1D"),
            (col("DTC_COUNT") - col("DTC_COUNT_LAG7")).alias("DTC_COUNT_CHANGE_7D"),
            
            # Time-based features (day of week matters for some failure types)
            dayofweek(col("EVENT_DATE")).alias("DAY_OF_WEEK"),
            month(col("EVENT_DATE")).alias("MONTH"),
            quarter(col("EVENT_DATE")).alias("QUARTER"),
            when((dayofweek(col("EVENT_DATE")) == 0) | (dayofweek(col("EVENT_DATE")) == 6), 1)
                .otherwise(0).alias("IS_WEEKEND"),
            
            # Z-scores for anomaly detection
            # Avoid division by zero with the when() check
            when(col("ROLL7_STD") > 0, 
                 (col("DTC_COUNT") - col("ROLL7_MEAN")) / col("ROLL7_STD"))
                .otherwise(0).alias("Z_SCORE_7D"),
            
            when(col("ROLL30_STD") > 0,
                 (col("DTC_COUNT") - col("ROLL30_MEAN")) / col("ROLL30_STD"))
                .otherwise(0).alias("Z_SCORE_30D"),
            
            # Weather flags - extreme temps and heavy snow correlate with failures
            when((col("AVG_TEMP_F") < 32) | (col("AVG_TEMP_F") > 90), 1)
                .otherwise(0).alias("EXTREME_TEMPERATURE"),
            
            when(col("TOTAL_SNOWFALL_IN") > 5, 1)
                .otherwise(0).alias("HEAVY_SNOW")
        )
        
        # Truncate and reload - simpler than trying to do incremental updates
        session.sql("TRUNCATE TABLE IF EXISTS HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED").collect()
        
        # Write the data
        daily_features.write.mode("append").save_as_table(
            "HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED"
        )
        
        # Get final count
        row_count = session.table("HACKATHON_DB.ANALYTICS.DAILY_FEATURES_ENHANCED").count()
        
        return f"SUCCESS: Refreshed DAILY_FEATURES_ENHANCED with {row_count} rows"
        
    except Exception as e:
        return f"ERROR: Failed to refresh DAILY_FEATURES_ENHANCED - {str(e)}"


# Register the stored procedure
def register_procedure(session: Session):
    """Register the stored procedure in Snowflake"""
    session.sproc.register(
        func=sp_refresh_daily_features_enhanced,
        name="sp_refresh_daily_features_enhanced",
        packages=["snowflake-snowpark-python"],
        is_permanent=True,
        stage_location="@HACKATHON_DB.PROCEDURES.PROCEDURE_STAGE",
        replace=True
    )


# For local testing
if __name__ == "__main__":
    import os
    from snowflake.snowpark import Session
    
    # Load connection params from env vars
    # Set these before running: export SNOWFLAKE_ACCOUNT=abc123...
    connection_parameters = {
        "account": os.getenv("SNOWFLAKE_ACCOUNT"),
        "user": os.getenv("SNOWFLAKE_USER"),
        "password": os.getenv("SNOWFLAKE_PASSWORD"),
        "role": os.getenv("SNOWFLAKE_ROLE", "ACCOUNTADMIN"),
        "warehouse": os.getenv("SNOWFLAKE_WAREHOUSE", "COMPUTE_WH"),
        "database": "HACKATHON_DB",
        "schema": "ANALYTICS"
    }
    
    session = Session.builder.configs(connection_parameters).create()
    
    # Run it
    result = sp_refresh_daily_features_enhanced(session)
    print(result)
    
    # Register in Snowflake
    register_procedure(session)
    print("Procedure registered")
    
    session.close()
