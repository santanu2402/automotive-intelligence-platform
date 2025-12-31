"""
Deploy Enhanced Snowpark Procedures to Snowflake
"""

import os
import sys
from snowflake.snowpark import Session
from snowflake.snowpark.exceptions import SnowparkSQLException

# Import the procedures
from sp_refresh_daily_features_enhanced import sp_refresh_daily_features_enhanced, register_procedure as register_daily
from sp_refresh_weekly_features_enhanced import sp_refresh_weekly_features_enhanced, register_procedure as register_weekly


def create_session():
    """Create Snowflake session from environment variables or config"""
    
    # Try to get connection parameters from environment
    connection_parameters = {
        "account": os.getenv("SNOWFLAKE_ACCOUNT"),
        "user": os.getenv("SNOWFLAKE_USER"),
        "password": os.getenv("SNOWFLAKE_PASSWORD"),
        "role": os.getenv("SNOWFLAKE_ROLE", "ACCOUNTADMIN"),
        "warehouse": os.getenv("SNOWFLAKE_WAREHOUSE", "COMPUTE_WH"),
        "database": "HACKATHON_DB",
        "schema": "ANALYTICS"
    }
    
    # Check if required parameters are set
    if not all([connection_parameters["account"], 
                connection_parameters["user"], 
                connection_parameters["password"]]):
        print("❌ Error: Snowflake connection parameters not set")
        print("Please set environment variables:")
        print("  - SNOWFLAKE_ACCOUNT")
        print("  - SNOWFLAKE_USER")
        print("  - SNOWFLAKE_PASSWORD")
        print("  - SNOWFLAKE_ROLE (optional, default: ACCOUNTADMIN)")
        print("  - SNOWFLAKE_WAREHOUSE (optional, default: COMPUTE_WH)")
        sys.exit(1)
    
    try:
        session = Session.builder.configs(connection_parameters).create()
        print("✅ Connected to Snowflake")
        return session
    except Exception as e:
        print(f"❌ Error connecting to Snowflake: {str(e)}")
        sys.exit(1)


def create_procedure_stage(session):
    """Create stage for storing procedures if it doesn't exist"""
    try:
        session.sql("""
            CREATE SCHEMA IF NOT EXISTS HACKATHON_DB.PROCEDURES
        """).collect()
        
        session.sql("""
            CREATE STAGE IF NOT EXISTS HACKATHON_DB.PROCEDURES.PROCEDURE_STAGE
        """).collect()
        
        print("✅ Procedure stage ready")
        return True
    except Exception as e:
        print(f"⚠️  Warning: Could not create procedure stage: {str(e)}")
        return False


def test_procedure(session, procedure_name, procedure_func):
    """Test a procedure by executing it"""
    print(f"\n📊 Testing {procedure_name}...")
    try:
        result = procedure_func(session)
        print(f"✅ Test result: {result}")
        return True
    except Exception as e:
        print(f"❌ Test failed: {str(e)}")
        return False


def register_procedures(session):
    """Register all enhanced procedures"""
    print("\n" + "="*60)
    print("Registering Enhanced Snowpark Procedures")
    print("="*60)
    
    success_count = 0
    total_count = 2
    
    # Register daily features procedure
    print("\n1. Registering sp_refresh_daily_features_enhanced...")
    try:
        register_daily(session)
        print("✅ sp_refresh_daily_features_enhanced registered")
        success_count += 1
    except Exception as e:
        print(f"❌ Failed to register sp_refresh_daily_features_enhanced: {str(e)}")
    
    # Register weekly features procedure
    print("\n2. Registering sp_refresh_weekly_features_enhanced...")
    try:
        register_weekly(session)
        print("✅ sp_refresh_weekly_features_enhanced registered")
        success_count += 1
    except Exception as e:
        print(f"❌ Failed to register sp_refresh_weekly_features_enhanced: {str(e)}")
    
    return success_count, total_count


def main():
    """Main deployment function"""
    print("="*60)
    print("Enhanced Snowpark Procedures Deployment")
    print("="*60)
    
    # Create session
    session = create_session()
    
    # Create procedure stage
    create_procedure_stage(session)
    
    # Test procedures before registration
    print("\n" + "="*60)
    print("Testing Procedures")
    print("="*60)
    
    daily_test = test_procedure(
        session, 
        "sp_refresh_daily_features_enhanced",
        sp_refresh_daily_features_enhanced
    )
    
    weekly_test = test_procedure(
        session,
        "sp_refresh_weekly_features_enhanced", 
        sp_refresh_weekly_features_enhanced
    )
    
    if not (daily_test and weekly_test):
        print("\n⚠️  Warning: Some procedures failed testing")
        response = input("Continue with registration anyway? (y/n): ")
        if response.lower() != 'y':
            print("Deployment cancelled")
            session.close()
            sys.exit(1)
    
    # Register procedures
    success_count, total_count = register_procedures(session)
    
    # Summary
    print("\n" + "="*60)
    print("Deployment Summary")
    print("="*60)
    print(f"✅ Successfully registered: {success_count}/{total_count} procedures")
    
    if success_count == total_count:
        print("\n🎉 All procedures deployed successfully!")
        print("\nNext steps:")
        print("1. Verify procedures in Snowflake:")
        print("   SHOW PROCEDURES IN SCHEMA HACKATHON_DB.ANALYTICS;")
        print("2. Test procedures:")
        print("   CALL sp_refresh_daily_features_enhanced();")
        print("   CALL sp_refresh_weekly_features_enhanced();")
        print("3. Update scheduled tasks to use new procedures")
    else:
        print("\n⚠️  Some procedures failed to deploy")
        print("Please check the errors above and retry")
    
    # Close session
    session.close()
    print("\n✅ Session closed")


if __name__ == "__main__":
    main()
