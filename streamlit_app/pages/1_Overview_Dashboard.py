# Overview Dashboard Page
# Displays executive KPIs and summary metrics
# Main dashboard overview
# High-level metrics and KPIs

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
from pages.backend.visualizations import Visualizations
import pandas as pd
import plotly.graph_objects as go
from datetime import datetime, timedelta

st.set_page_config(page_title="Overview Dashboard", layout="wide")

# Custom CSS
st.markdown("""
<style>
    .metric-card {
        background-color: #F8FAFC;
        padding: 1.5rem;
        border-radius: 0.5rem;
        border-left: 4px solid #3B82F6;
        margin-bottom: 1rem;
    }
    .big-metric {
        font-size: 2.5rem;
        font-weight: 700;
        color: #1E3A8A;
    }
    .metric-label {
        font-size: 0.875rem;
        color: #64748B;
        text-transform: uppercase;
        letter-spacing: 0.05em;
    }
</style>
""", unsafe_allow_html=True)

st.title("Overview Dashboard")
st.markdown("Executive KPIs and summary metrics for vehicle quality analytics")

# Get session
session = get_active_session()
data_access = DataAccess(session)
viz = Visualizations()

try:
    # Load data
    with st.spinner("Loading dashboard data..."):
        # Get daily features for metrics
        daily_features = data_access.get_daily_features()
        
        # Get anomaly alerts
        anomalies = data_access.get_anomaly_alerts(limit=10)
        
        # Get supplier insights
        supplier_data = data_access.get_supplier_insights()
        
        # Get DTC trends
        dtc_trends = data_access.get_dtc_trends()
    
    # Calculate KPIs
    total_dtc_events = int(daily_features['DTC_COUNT'].sum()) if not daily_features.empty else 0
    total_suppliers = int(daily_features['SUPPLIER_ID'].nunique()) if not daily_features.empty else 0
    total_battery_types = int(daily_features['BATTERY_TYPE_ID'].nunique()) if not daily_features.empty else 0
    total_anomalies = len(anomalies) if not anomalies.empty else 0
    
    # Top supplier (most DTC events)
    if not daily_features.empty:
        top_supplier_id = daily_features.groupby('SUPPLIER_ID')['DTC_COUNT'].sum().idxmax()
        top_supplier_count = int(daily_features.groupby('SUPPLIER_ID')['DTC_COUNT'].sum().max())
    else:
        top_supplier_id = "N/A"
        top_supplier_count = 0
    
    # Top DTC code
    if not dtc_trends.empty and 'DTC_ERROR_CODE_TEXT' in dtc_trends.columns:
        top_dtc = dtc_trends.iloc[0]['DTC_ERROR_CODE_TEXT'] if len(dtc_trends) > 0 else "N/A"
        top_dtc_count = int(dtc_trends.iloc[0]['FREQUENCY']) if len(dtc_trends) > 0 else 0
    else:
        top_dtc = "N/A"
        top_dtc_count = 0
    
    # Display KPIs
    st.markdown("### 📊 Key Performance Indicators")
    
    col1, col2, col3, col4, col5 = st.columns(5)
    
    with col1:
        st.metric(
            label="Total DTC Events",
            value=f"{total_dtc_events:,}",
            delta=None
        )
    
    with col2:
        st.metric(
            label="Active Suppliers",
            value=f"{total_suppliers}",
            delta=None
        )
    
    with col3:
        st.metric(
            label="Battery Types",
            value=f"{total_battery_types}",
            delta=None
        )
    
    with col4:
        st.metric(
            label="Recent Anomalies",
            value=f"{total_anomalies}",
            delta=None,
            delta_color="inverse"
        )
    
    with col5:
        st.metric(
            label="Top Supplier",
            value=f"Supplier {top_supplier_id}",
            delta=f"{top_supplier_count:,} events"
        )
    
    st.divider()
    
    # Two column layout for charts
    col_left, col_right = st.columns(2)
    
    with col_left:
        st.markdown("### DTC Events by Supplier")
        if not daily_features.empty:
            # Aggregate by supplier
            supplier_summary = daily_features.groupby('SUPPLIER_ID')['DTC_COUNT'].sum().reset_index()
            supplier_summary = supplier_summary.sort_values('DTC_COUNT', ascending=False)
            supplier_summary['SUPPLIER_ID'] = 'Supplier ' + supplier_summary['SUPPLIER_ID'].astype(str)
            
            fig = viz.create_bar_chart(
                df=supplier_summary,
                x='SUPPLIER_ID',
                y='DTC_COUNT',
                title='Total DTC Events by Supplier',
                color=viz.COLORS['primary']
            )
            st.plotly_chart(fig, use_container_width=True)
        else:
            st.info("No supplier data available")
    
    with col_right:
        st.markdown("### DTC Events Over Time")
        if not daily_features.empty and 'EVENT_DATE' in daily_features.columns:
            # Aggregate by date
            daily_summary = daily_features.groupby('EVENT_DATE')['DTC_COUNT'].sum().reset_index()
            daily_summary = daily_summary.sort_values('EVENT_DATE')
            
            fig = viz.create_line_chart(
                df=daily_summary,
                x='EVENT_DATE',
                y='DTC_COUNT',
                title='Daily DTC Event Trend',
                color=viz.COLORS['primary'],
                show_markers=True
            )
            st.plotly_chart(fig, use_container_width=True)
        else:
            st.info("No time series data available")
    
    st.divider()
    
    # Recent Anomalies Section
    st.markdown("### 🔔 Recent Anomaly Alerts")
    if not anomalies.empty:
        # Display top 5 anomalies
        display_cols = []
        if 'DETECTED_AT' in anomalies.columns:
            display_cols.append('DETECTED_AT')
        if 'SUPPLIER_NAME' in anomalies.columns:
            display_cols.append('SUPPLIER_NAME')
        if 'BATTERY_TYPE_NAME' in anomalies.columns:
            display_cols.append('BATTERY_TYPE_NAME')
        if 'SEVERITY' in anomalies.columns:
            display_cols.append('SEVERITY')
        if 'ANOMALY_TYPE' in anomalies.columns:
            display_cols.append('ANOMALY_TYPE')
        
        if display_cols:
            st.dataframe(
                anomalies[display_cols].head(5),
                use_container_width=True,
                hide_index=True
            )
        else:
            st.dataframe(anomalies.head(5), use_container_width=True, hide_index=True)
        
        st.caption(f"Showing 5 of {len(anomalies)} recent anomalies. Visit Anomaly Alerts page for details.")
    else:
        st.success("✓ No recent anomalies detected")
    
    st.divider()
    
    # Top DTC Codes Section
    st.markdown("### Top DTC Error Codes")
    if not dtc_trends.empty:
        col1, col2 = st.columns([2, 1])
        
        with col1:
            # Display top 10 DTC codes
            display_cols = []
            if 'DTC_ERROR_CODE_TEXT' in dtc_trends.columns:
                display_cols.append('DTC_ERROR_CODE_TEXT')
            if 'DESCRIPTION' in dtc_trends.columns:
                display_cols.append('DESCRIPTION')
            if 'FREQUENCY' in dtc_trends.columns:
                display_cols.append('FREQUENCY')
            
            if display_cols:
                st.dataframe(
                    dtc_trends[display_cols].head(10),
                    use_container_width=True,
                    hide_index=True
                )
            else:
                st.dataframe(dtc_trends.head(10), use_container_width=True, hide_index=True)
        
        with col2:
            # Pie chart of top 5 DTC codes - filter out nulls first
            if 'DTC_ERROR_CODE_TEXT' in dtc_trends.columns and 'FREQUENCY' in dtc_trends.columns:
                # Filter out null/empty values before taking top 5
                valid_dtc = dtc_trends[dtc_trends['DTC_ERROR_CODE_TEXT'].notna()].copy()
                valid_dtc = valid_dtc[valid_dtc['DTC_ERROR_CODE_TEXT'] != '']
                valid_dtc = valid_dtc[valid_dtc['DTC_ERROR_CODE_TEXT'] != 'null']
                top_5_dtc = valid_dtc.head(5)
                
                if not top_5_dtc.empty:
                    fig = viz.create_pie_chart(
                        df=top_5_dtc,
                        names='DTC_ERROR_CODE_TEXT',
                        values='FREQUENCY',
                        title='Top 5 DTC Distribution'
                    )
                    st.plotly_chart(fig, use_container_width=True)
                else:
                    st.info("No valid DTC codes for pie chart")
    else:
        st.info("No DTC trend data available")
    
    # Footer with last update time
    st.divider()
    st.caption(f"Dashboard last updated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    st.caption("Data refreshes every 5 minutes. Visit individual pages for detailed analysis.")

except Exception as e:
    st.error(f"Error loading dashboard: {str(e)}")
    st.info("Please ensure all required views are available in HACKATHON_DB.ANALYTICS schema")
    
    # Show connection status
    try:
        current_db = session.sql("SELECT CURRENT_DATABASE()").collect()[0][0]
        current_schema = session.sql("SELECT CURRENT_SCHEMA()").collect()[0][0]
        st.success(f"Connected to {current_db}.{current_schema}")
    except:
        st.error("⚠ Unable to connect to Snowflake")
