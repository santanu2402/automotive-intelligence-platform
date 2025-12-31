# Data Explorer Page
# SQL editor with AI assistance
# SQL query interface for data exploration

import streamlit as st
from snowflake.snowpark.context import get_active_session
import sys
import os

# Add parent directory to path for backend imports
current_dir = os.path.dirname(os.path.abspath(__file__))
parent_dir = os.path.dirname(current_dir)
if parent_dir not in sys.path:
    sys.path.insert(0, parent_dir)

from pages.backend.data_access import DataAccess
import pandas as pd
from datetime import datetime

st.set_page_config(page_title="Data Explorer", layout="wide")

st.title("Data Explorer")
st.markdown("Interactive SQL editor for custom data analysis")

session = get_active_session()
data_access = DataAccess(session)

# Initialize session state
if 'query_history' not in st.session_state:
    st.session_state.query_history = []

# Sidebar - Query templates
with st.sidebar:
    st.markdown("### 📝 Query Templates")
    
    templates = {
        "Recent Anomalies": """SELECT * 
FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
ORDER BY detected_at DESC 
LIMIT 10;""",
        
        "Supplier Metrics": """SELECT 
    supplier_id,
    COUNT(*) as total_events,
    AVG(dtc_count) as avg_dtc
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES
GROUP BY supplier_id
ORDER BY total_events DESC;""",
        
        "30-Day Forecasts": """SELECT * 
FROM HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE
ORDER BY forecast_date;""",
        
        "DTC Frequency": """SELECT 
    dtc_error_code_text,
    description,
    frequency
FROM HACKATHON_DB.ANALYTICS.DTC_ERROR_FREQUENCY_TABLE
ORDER BY frequency DESC
LIMIT 20;""",
        
        "Daily Trends": """SELECT 
    event_date,
    SUM(dtc_count) as total_dtc
FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES
GROUP BY event_date
ORDER BY event_date DESC
LIMIT 30;""",
        
        "Supplier Quality": """SELECT * 
FROM HACKATHON_DB.ANALYTICS.TOP_SUPPLIER_QUALITY_TREND
ORDER BY event_date DESC;"""
    }
    
    selected_template = st.selectbox("Select a template:", ["Custom Query"] + list(templates.keys()))
    
    if selected_template != "Custom Query":
        if st.button("📋 Load Template"):
            st.session_state.current_query = templates[selected_template]
            st.rerun()
    
    st.divider()
    
    st.markdown("### 📁 Available Views")
    st.markdown("""
    - BATTERY_EVENTS_VIEW
    - DAILY_FEATURES
    - WEEKLY_FEATURES
    - ANOMALY_ALERTS_LOG
    - WEEKLY_FORECAST_TABLE
    - SUPPLIER_COMPONENT_CORRELATION
    - DTC_ERROR_FREQUENCY_TABLE
    - TOP_SUPPLIER_QUALITY_TREND
    - HEATMAP_DTC_BY_STATE
    - SUMMARY_METRICS_VIEW
    """)

# Main content
col1, col2 = st.columns([3, 1])

with col1:
    st.markdown("### ✏️ SQL Editor")

with col2:
    st.markdown("### Actions")

# SQL Editor
if 'current_query' not in st.session_state:
    st.session_state.current_query = "-- Enter your SQL query here\nSELECT * FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES LIMIT 10;"

query = st.text_area(
    "SQL Query",
    value=st.session_state.current_query,
    height=200,
    help="Enter your SQL query. Use HACKATHON_DB.ANALYTICS schema."
)

# Action buttons
col_btn1, col_btn2, col_btn3, col_btn4 = st.columns(4)

with col_btn1:
    run_query = st.button("▶ Run Query", type="primary", use_container_width=True)

with col_btn2:
    if st.button("Clear", use_container_width=True):
        st.session_state.current_query = ""
        st.rerun()

with col_btn3:
    if st.button("💾 Save to History", use_container_width=True):
        if query.strip():
            st.session_state.query_history.append({
                'query': query,
                'timestamp': datetime.now().strftime("%Y-%m-%d %H:%M:%S")
            })
            st.success("Query saved to history!")

with col_btn4:
    format_query = st.button("✨ Format", use_container_width=True)

# Execute query
if run_query and query.strip():
    try:
        with st.spinner("Executing query..."):
            # Execute the query
            result_df = data_access.execute_custom_query(query)
            
            st.success(f"✓ Query executed successfully! ({len(result_df)} rows returned)")
            
            # Display results
            st.markdown("### 📊 Query Results")
            
            # Show metrics
            col1, col2, col3 = st.columns(3)
            with col1:
                st.metric("Rows", len(result_df))
            with col2:
                st.metric("Columns", len(result_df.columns))
            with col3:
                memory_mb = result_df.memory_usage(deep=True).sum() / 1024 / 1024
                st.metric("Memory", f"{memory_mb:.2f} MB")
            
            # Display dataframe
            st.dataframe(
                result_df,
                use_container_width=True,
                height=400
            )
            
            # Download button
            csv = result_df.to_csv(index=False)
            st.download_button(
                label="📥 Download as CSV",
                data=csv,
                file_name=f"query_results_{datetime.now().strftime('%Y%m%d_%H%M%S')}.csv",
                mime="text/csv"
            )
            
            # Add to history
            if query not in [h['query'] for h in st.session_state.query_history]:
                st.session_state.query_history.append({
                    'query': query,
                    'timestamp': datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
                    'rows': len(result_df)
                })
    
    except Exception as e:
        st.error(f"⚠ Query Error: {str(e)}")
        st.info("Tip: Check your SQL syntax and ensure the table/view exists in HACKATHON_DB.ANALYTICS schema")

# Query history
if st.session_state.query_history:
    st.divider()
    st.markdown("### 📜 Query History")
    
    for idx, item in enumerate(reversed(st.session_state.query_history[-10:])):
        with st.expander(f"Query {len(st.session_state.query_history) - idx} - {item['timestamp']}"):
            st.code(item['query'], language="sql")
            if 'rows' in item:
                st.caption(f"Returned {item['rows']} rows")
            if st.button(f"🔄 Rerun", key=f"rerun_{idx}"):
                st.session_state.current_query = item['query']
                st.rerun()

# Tips and help
st.divider()

with st.expander("💡 Tips & Help"):
    st.markdown("""
    ### SQL Editor Tips
    
    **Keyboard Shortcuts:**
    - Use templates from the sidebar for common queries
    - Save frequently used queries to history
    - Download results as CSV for further analysis
    
    **Query tips:**
    - Always use LIMIT clause for large tables
    - Use WHERE clauses to filter data
    - Aggregate data when possible to reduce result size
    - Check available views in the sidebar
    
    **Example Queries:**
    
    ```sql
    -- Get top suppliers by DTC count
    SELECT 
        supplier_id,
        SUM(dtc_count) as total_dtc
    FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES
    GROUP BY supplier_id
    ORDER BY total_dtc DESC
    LIMIT 10;
    ```
    
    ```sql
    -- Find anomalies by severity
    SELECT 
        severity,
        COUNT(*) as count
    FROM HACKATHON_DB.ANALYTICS.ANOMALY_ALERTS_LOG
    GROUP BY severity
    ORDER BY count DESC;
    ```
    
    ```sql
    -- Forecast accuracy analysis
    SELECT 
        forecast_date,
        predicted_dtc_count,
        confidence_low,
        confidence_high
    FROM HACKATHON_DB.ANALYTICS.WEEKLY_FORECAST_TABLE
    WHERE forecast_date >= CURRENT_DATE()
    ORDER BY forecast_date;
    ```
    """)

# Footer
st.divider()
st.caption("Data Explorer - Execute custom SQL queries against HACKATHON_DB.ANALYTICS")
st.caption("Note: Only SELECT queries are recommended. Modifications require appropriate permissions.")
