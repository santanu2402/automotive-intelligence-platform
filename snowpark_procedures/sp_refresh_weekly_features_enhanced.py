"""
Weekly feature refresh procedure - enhanced version with ML features

Aggregates weekly data and adds ML-ready features for model training.
"""

from snowflake.snowpark import Session
from snowflake.snowpark.functions import (
    col, count, avg, sum as sum_, min as min_, max as max_,
    date_trunc, lag, month, quarter, weekofyear, when, lit
)
from snowflake.snowpark.window import Window
import snowflake.snowpark.types as T


def sp_refresh_weekly_features_enhanced(session: Session) -> str:
    """
    Refresh the WEEKLY_FEATURES_ENHANCED table with enhanced ML features.
    
    This procedure:
    1. Reads from BATTERY_EVENTS_VIEW
    2. Aggregates by week, supplier, and battery type
    3. Includes comprehensive weather features
    4. Adds lag features and week-over-week changes
    5. Calculates 4-week rolling statistics
    6. Adds temporal and trend features
    7. Truncates and reloads WEEKLY_FEATURES_ENHANCED table
    
    Args:
        session: Snowpark session object
        
    Returns:
        str: Success message with row count
    """
    try:
        # Read source data
        battery_events = session.table("HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW")
        
        # Step 1: Weekly aggregation
        weekly_base = battery_events.group_by(
            date_trunc("WEEK", col("EVENT_DATE")).alias("WEEK_START"),
            col("SUPPLIER_ID"),
            col("SUPPLIER_NAME"),
            col("BATTERY_TYPE_ID"),
            col("BATTERY_TYPE_NAME")
        ).agg(
            # DTC counts
            count("*").alias("WEEKLY_DTC_TOTAL"),
            count(col("DTC_ERROR_CODE").distinct()).alias("UNIQUE_DTC_CODES"),
            count(col("CAR_ID").distinct()).alias("UNIQUE_VEHICLES"),
            count(col("VEHICLE_STATE").distinct()).alias("UNIQUE_STATES"),
            
            # Weather features
            avg(col("AVG_TEMP_F")).alias("AVG_WEEK_TEMP_F"),
            min_(col("AVG_TEMP_F")).alias("MIN_WEEK_TEMP_F"),
            max_(col("AVG_TEMP_F")).alias("MAX_WEEK_TEMP_F"),
            avg(col("AVG_WIND_SPEED_MPH")).alias("AVG_WEEK_WIND_MPH"),
            sum_(col("TOT_PRECIPITATION_IN")).alias("TOTAL_PRECIPITATION_IN"),
            sum_(col("TOT_SNOWFALL_IN")).alias("TOTAL_SNOWFALL_IN"),
            
            # Distance features
            avg(col("DIST_IN_M")).alias("AVG_DISTANCE_M"),
            sum_(col("DIST_IN_M")).alias("TOTAL_DISTANCE_M"),
            
            # Battery age proxy (model year)
            avg(lit(2024) - col("MODEL_YEAR")).alias("AVG_VEHICLE_AGE")
        )
        
        # Step 2: Define window specifications
        # Window for lag features and rolling statistics
        window_lag = (
            Window.partition_by(col("SUPPLIER_ID"), col("BATTERY_TYPE_ID"))
            .order_by(col("WEEK_START"))
        )
        
        # 4-week rolling window
        window_4w = (
            Window.partition_by(col("SUPPLIER_ID"), col("BATTERY_TYPE_ID"))
            .order_by(col("WEEK_START"))
            .rows_between(3, Window.CURRENT_ROW)  # 3 preceding + current = 4 weeks
        )
        
        # Step 3: Calculate lag features and rolling statistics
        weekly_with_lags = weekly_base.select(
            "*",
            # Lag features
            lag(col("WEEKLY_DTC_TOTAL"), 1).over(window_lag).alias("DTC_TOTAL_LAG1"),
            lag(col("WEEKLY_DTC_TOTAL"), 4).over(window_lag).alias("DTC_TOTAL_LAG4"),
            
            # 4-week rolling statistics
            avg(col("WEEKLY_DTC_TOTAL")).over(window_4w).alias("ROLL4_MEAN"),
            stddev(col("WEEKLY_DTC_TOTAL")).over(window_4w).alias("ROLL4_STD")
        )
        
        # Step 4: Calculate derived features
        weekly_features = weekly_with_lags.select(
            "*",
            # Week-over-week and month-over-month changes
            (col("WEEKLY_DTC_TOTAL") - col("DTC_TOTAL_LAG1")).alias("DTC_CHANGE_WOW"),
            (col("WEEKLY_DTC_TOTAL") - col("DTC_TOTAL_LAG4")).alias("DTC_CHANGE_MOM"),
            
            # Temporal features
            month(col("WEEK_START")).alias("MONTH"),
            quarter(col("WEEK_START")).alias("QUARTER"),
            weekofyear(col("WEEK_START")).alias("WEEK_OF_YEAR"),
            
            # Trend direction
            when(col("WEEKLY_DTC_TOTAL") - col("DTC_TOTAL_LAG1") > 0, 1)
                .when(col("WEEKLY_DTC_TOTAL") - col("DTC_TOTAL_LAG1") < 0, -1)
                .otherwise(0).alias("TREND_DIRECTION"),
            
            # Anomaly score (z-score)
            when(col("ROLL4_STD") > 0,
                 (col("WEEKLY_DTC_TOTAL") - col("ROLL4_MEAN")) / col("ROLL4_STD"))
                .otherwise(0).alias("Z_SCORE_4W"),
            
            # Weather severity indicators
            when((col("AVG_WEEK_TEMP_F") < 32) | (col("AVG_WEEK_TEMP_F") > 90), 1)
                .otherwise(0).alias("EXTREME_WEATHER_WEEK"),
            
            when(col("TOTAL_SNOWFALL_IN") > 10, 1)
                .otherwise(0).alias("HEAVY_SNOW_WEEK")
        ).order_by(col("WEEK_START").desc())
        
        # Step 5: Truncate existing table
        session.sql("TRUNCATE TABLE IF EXISTS HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES_ENHANCED").collect()
        
        # Step 6: Write to WEEKLY_FEATURES_ENHANCED table
        weekly_features.write.mode("append").save_as_table(
            "HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES_ENHANCED"
        )
        
        # Get row count
        row_count = session.table("HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES_ENHANCED").count()
        
        return f"SUCCESS: Refreshed WEEKLY_FEATURES_ENHANCED with {row_count} rows (enhanced ML features)"
        
    except Exception as e:
        return f"ERROR: Failed to refresh WEEKLY_FEATURES_ENHANCED - {str(e)}"


# Register the stored procedure
def register_procedure(session: Session):
    """Register the stored procedure in Snowflake"""
    session.sproc.register(
        func=sp_refresh_weekly_features_enhanced,
        name="sp_refresh_weekly_features_enhanced",
        packages=["snowflake-snowpark-python"],
        is_permanent=True,
        stage_location="@HACKATHON_DB.PROCEDURES.PROCEDURE_STAGE",
        replace=True
    )


# Main execution for testing
if __name__ == "__main__":
    import os
    from snowflake.snowpark import Session
    
    # Create session from environment variables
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
    
    # Test the procedure
    result = sp_refresh_weekly_features_enhanced(session)
    print(result)
    
    # Register the procedure
    register_procedure(session)
    print("Procedure registered successfully")
    
    session.close()
