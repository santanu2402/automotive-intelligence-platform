"""
Deployment script for Snowpark stored procedures
Deploys feature refresh procedures to Snowflake
"""

from snowflake.snowpark import Session
import json
import os


def create_snowpark_session():
    """Create Snowpark session using connection parameters"""
    connection_parameters = {
        "account": "HATPIJT-BBB11465",
        "user": "ELASTICTHINKERS",
        "password": os.getenv("SNOWFLAKE_PASSWORD"),  # Set via environment variable
        "role": "ACCOUNTADMIN",
        "warehouse": "COMPUTE_WH",
        "database": "HACKATHON_DB",
        "schema": "PROCEDURES"
    }
    
    return Session.builder.configs(connection_parameters).create()


def deploy_sp_refresh_daily_features(session: Session):
    """Deploy sp_refresh_daily_features stored procedure"""
    
    procedure_sql = """
CREATE OR REPLACE PROCEDURE HACKATHON_DB.PROCEDURES.sp_refresh_daily_features()
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.8'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'refresh_daily_features'
AS
$$
def refresh_daily_features(snowpark_session):
    try:
        # Execute SQL to refresh DAILY_FEATURES with rolling statistics
        refresh_sql = '''
        CREATE OR REPLACE TABLE HACKATHON_DB.ANALYTICS.DAILY_FEATURES AS
        SELECT
            event_date,
            supplier_id,
            battery_type_id,
            dtc_count,
            AVG(dtc_count) OVER (
                PARTITION BY supplier_id, battery_type_id
                ORDER BY event_date
                ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
            ) AS roll7_mean,
            STDDEV(dtc_count) OVER (
                PARTITION BY supplier_id, battery_type_id
                ORDER BY event_date
                ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
            ) AS roll7_std
        FROM HACKATHON_DB.ANALYTICS.DAILY_DTC_COUNTS
        ORDER BY event_date DESC
        '''
        
        snowpark_session.sql(refresh_sql).collect()
        
        # Get row count
        row_count = snowpark_session.sql(
            "SELECT COUNT(*) as cnt FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES"
        ).collect()[0]['CNT']
        
        return f"SUCCESS: Refreshed DAILY_FEATURES with {row_count} rows"
        
    except Exception as e:
        return f"ERROR: Failed to refresh DAILY_FEATURES - {str(e)}"
$$;
"""
    
    session.sql(procedure_sql).collect()
    print("✅ Deployed: sp_refresh_daily_features")


def deploy_sp_refresh_weekly_features(session: Session):
    """Deploy sp_refresh_weekly_features stored procedure"""
    
    procedure_sql = """
CREATE OR REPLACE PROCEDURE HACKATHON_DB.PROCEDURES.sp_refresh_weekly_features()
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.8'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'refresh_weekly_features'
AS
$$
def refresh_weekly_features(snowpark_session):
    try:
        # Execute SQL to refresh WEEKLY_FEATURES with weekly aggregations
        refresh_sql = '''
        CREATE OR REPLACE TABLE HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES AS
        SELECT
            DATE_TRUNC('WEEK', event_date) AS week_start,
            supplier_id,
            battery_type_id,
            COUNT(*) AS weekly_dtc_total,
            AVG(avg_temp_f) AS avg_week_temp_f,
            AVG(avg_wind_speed_mph) AS avg_week_wind_mph,
            SUM(tot_snowfall_in) AS total_snowfall_in
        FROM HACKATHON_DB.ANALYTICS.BATTERY_EVENTS_VIEW
        GROUP BY 1, 2, 3
        ORDER BY 1 DESC
        '''
        
        snowpark_session.sql(refresh_sql).collect()
        
        # Get row count
        row_count = snowpark_session.sql(
            "SELECT COUNT(*) as cnt FROM HACKATHON_DB.ANALYTICS.WEEKLY_FEATURES"
        ).collect()[0]['CNT']
        
        return f"SUCCESS: Refreshed WEEKLY_FEATURES with {row_count} rows"
        
    except Exception as e:
        return f"ERROR: Failed to refresh WEEKLY_FEATURES - {str(e)}"
$$;
"""
    
    session.sql(procedure_sql).collect()
    print("✅ Deployed: sp_refresh_weekly_features")


def create_procedure_stage(session: Session):
    """Create stage for storing procedure code"""
    try:
        session.sql(
            "CREATE STAGE IF NOT EXISTS HACKATHON_DB.PROCEDURES.PROCEDURE_STAGE"
        ).collect()
        print("✅ Created: PROCEDURE_STAGE")
    except Exception as e:
        print(f"⚠️  Stage creation: {e}")


def main():
    """Main deployment function"""
    print("🚀 Starting Snowpark Procedure Deployment...")
    print("=" * 60)
    
    # Create session
    print("\n📡 Connecting to Snowflake...")
    session = create_snowpark_session()
    print("✅ Connected successfully")
    
    # Create stage
    print("\n📦 Creating procedure stage...")
    create_procedure_stage(session)
    
    # Deploy procedures
    print("\n🔧 Deploying stored procedures...")
    deploy_sp_refresh_daily_features(session)
    deploy_sp_refresh_weekly_features(session)
    
    print("\n" + "=" * 60)
    print("✅ Deployment Complete!")
    print("\nDeployed Procedures:")
    print("  1. HACKATHON_DB.PROCEDURES.sp_refresh_daily_features()")
    print("  2. HACKATHON_DB.PROCEDURES.sp_refresh_weekly_features()")
    
    # Close session
    session.close()


if __name__ == "__main__":
    main()
