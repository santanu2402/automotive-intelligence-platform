# Anomaly Alerts Page
# Real-time anomaly detection and alerts
# Anomaly detection alerts dashboard
# Real-time monitoring of quality issues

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

st.set_page_config(page_title="Anomaly Alerts", layout="wide")

st.title("Anomaly Alerts")
st.markdown("Real-time anomaly detection powered by Snowflake ML")

# Get session
session = get_active_session()
data_access = DataAccess(session)
viz = Visualizations()

# Severity color mapping
SEVERITY_COLORS = {
    'CRITICAL': '🔴',
    'HIGH': '🟠',
    'MEDIUM': '🟡',
    'LOW': '🟢'
}

try:
    # Load anomaly data
    with st.spinner("Loading anomaly alerts..."):
        anomalies = data_access.get_anomaly_alerts(limit=100)
        daily_features = data_access.get_daily_features()
    
    if not anomalies.empty:
        # Summary metrics
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            total_anomalies = len(anomalies)
            st.metric("Total Anomalies", total_anomalies)
        
        with col2:
            if 'SEVERITY' in anomalies.columns:
                critical_count = len(anomalies[anomalies['SEVERITY'] == 'CRITICAL'])
                st.metric("Critical Alerts", critical_count, delta_color="inverse")
            else:
                st.metric("Critical Alerts", "N/A")
        
        with col3:
            if 'SUPPLIER_NAME' in anomalies.columns:
                affected_suppliers = anomalies['SUPPLIER_NAME'].nunique()
                st.metric("Affected Suppliers", affected_suppliers)
            else:
                st.metric("Affected Suppliers", "N/A")
        
        with col4:
            if 'DETECTED_AT' in anomalies.columns:
                latest_anomaly = pd.to_datetime(anomalies['DETECTED_AT'].max())
                hours_ago = (datetime.now() - latest_anomaly).total_seconds() / 3600
                st.metric("Latest Alert", f"{hours_ago:.1f}h ago")
            else:
                st.metric("Latest Alert", "N/A")
        
        st.divider()
        
        # Severity distribution
        st.markdown("### 📊 Anomaly Distribution")
        
        col1, col2 = st.columns(2)
        
        with col1:
            if 'SEVERITY' in anomalies.columns:
                severity_counts = anomalies['SEVERITY'].value_counts().reset_index()
                severity_counts.columns = ['SEVERITY', 'COUNT']
                
                fig = viz.create_bar_chart(
                    df=severity_counts,
                    x='SEVERITY',
                    y='COUNT',
                    title='Anomalies by Severity Level',
                    color=viz.COLORS['danger']
                )
                st.plotly_chart(fig, use_container_width=True)
        
        with col2:
            if 'SUPPLIER_NAME' in anomalies.columns:
                supplier_counts = anomalies['SUPPLIER_NAME'].value_counts().head(10).reset_index()
                supplier_counts.columns = ['SUPPLIER', 'COUNT']
                
                fig = viz.create_bar_chart(
                    df=supplier_counts,
                    x='SUPPLIER',
                    y='COUNT',
                    title='Top 10 Suppliers with Anomalies',
                    color=viz.COLORS['warning']
                )
                st.plotly_chart(fig, use_container_width=True)
        
        st.divider()
        
        # Filters
        st.markdown("### 🔍 Filter Anomalies")
        col_filter1, col_filter2 = st.columns(2)
        
        with col_filter1:
            if 'SEVERITY' in anomalies.columns:
                severities = ['All'] + sorted(anomalies['SEVERITY'].unique().tolist())
                selected_severity = st.selectbox("Severity Level", severities)
            else:
                selected_severity = 'All'
        
        with col_filter2:
            if 'SUPPLIER_NAME' in anomalies.columns:
                suppliers = ['All'] + sorted(anomalies['SUPPLIER_NAME'].unique().tolist())
                selected_supplier = st.selectbox("Supplier", suppliers)
            else:
                selected_supplier = 'All'
        
        # Filter data
        filtered_anomalies = anomalies.copy()
        if selected_severity != 'All' and 'SEVERITY' in anomalies.columns:
            filtered_anomalies = filtered_anomalies[filtered_anomalies['SEVERITY'] == selected_severity]
        if selected_supplier != 'All' and 'SUPPLIER_NAME' in anomalies.columns:
            filtered_anomalies = filtered_anomalies[filtered_anomalies['SUPPLIER_NAME'] == selected_supplier]
        
        st.divider()
        
        # Anomaly list with expandable details
        st.markdown("### 🚨 Recent Anomaly Alerts")
        st.caption(f"Showing {len(filtered_anomalies)} anomalies")
        
        for idx, row in filtered_anomalies.iterrows():
            # Get severity emoji
            severity = row.get('SEVERITY', 'UNKNOWN')
            severity_emoji = SEVERITY_COLORS.get(severity, '⚪')
            
            # Create expander for each anomaly
            detected_at = row.get('DETECTED_AT', 'Unknown')
            supplier = row.get('SUPPLIER_NAME', 'Unknown')
            battery_type = row.get('BATTERY_TYPE_NAME', 'Unknown')
            anomaly_type = row.get('ANOMALY_TYPE', 'Unknown')
            
            with st.expander(f"{severity_emoji} **{severity}** - {supplier} | {battery_type} | {detected_at}"):
                col1, col2 = st.columns([2, 1])
                
                with col1:
                    st.markdown("#### Anomaly Details")
                    st.write(f"**Detected:** {detected_at}")
                    st.write(f"**Supplier:** {supplier}")
                    st.write(f"**Battery Type:** {battery_type}")
                    st.write(f"**Anomaly Type:** {anomaly_type}")
                    st.write(f"**Severity:** {severity}")
                    
                    if 'NOTES' in row and pd.notna(row['NOTES']):
                        st.write(f"**Notes:** {row['NOTES']}")
                
                with col2:
                    st.markdown("#### Severity Badge")
                    if severity == 'CRITICAL':
                        st.error(f"🔴 {severity}")
                        st.caption("Immediate action required")
                    elif severity == 'HIGH':
                        st.warning(f"🟠 {severity}")
                        st.caption("Urgent attention needed")
                    elif severity == 'MEDIUM':
                        st.info(f"🟡 {severity}")
                        st.caption("Monitor closely")
                    else:
                        st.success(f"🟢 {severity}")
                        st.caption("For awareness")
                
                # Show trend if we have daily features
                if not daily_features.empty and 'SUPPLIER_ID' in row:
                    st.markdown("#### Recent Trend")
                    
                    # Get supplier data
                    supplier_id = row.get('SUPPLIER_ID')
                    battery_type_id = row.get('BATTERY_TYPE_ID')
                    
                    if pd.notna(supplier_id):
                        supplier_data = daily_features[
                            daily_features['SUPPLIER_ID'] == supplier_id
                        ]
                        
                        if not supplier_data.empty and 'EVENT_DATE' in supplier_data.columns:
                            supplier_data = supplier_data.sort_values('EVENT_DATE').tail(30)
                            
                            fig = go.Figure()
                            fig.add_trace(go.Scatter(
                                x=supplier_data['EVENT_DATE'],
                                y=supplier_data['DTC_COUNT'],
                                mode='lines+markers',
                                name='DTC Count',
                                line=dict(color=viz.COLORS['danger'])
                            ))
                            
                            fig.update_layout(
                                title='Last 30 Days DTC Trend',
                                xaxis_title='Date',
                                yaxis_title='DTC Count',
                                template='plotly_white',
                                height=300
                            )
                            
                            st.plotly_chart(fig, use_container_width=True)
                
                st.divider()
        
        if len(filtered_anomalies) == 0:
            st.success("✓ No anomalies match the selected filters")
    
    else:
        st.success("✓ No anomalies detected!")
        st.info("The system is monitoring for unusual patterns. Anomalies will appear here when detected.")
    
    # Footer
    st.divider()
    st.caption(f"Anomaly detection last updated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    st.caption("Anomalies are detected in real-time using Snowflake ML")

except Exception as e:
    st.error(f"Error loading anomaly alerts: {str(e)}")
    st.info("Please ensure ANOMALY_ALERTS_LOG table is available in HACKATHON_DB.ANALYTICS schema")
    
    # Show connection status
    try:
        current_db = session.sql("SELECT CURRENT_DATABASE()").collect()[0][0]
        current_schema = session.sql("SELECT CURRENT_SCHEMA()").collect()[0][0]
        st.success(f"Connected to {current_db}.{current_schema}")
    except:
        st.error("⚠ Unable to connect to Snowflake")
