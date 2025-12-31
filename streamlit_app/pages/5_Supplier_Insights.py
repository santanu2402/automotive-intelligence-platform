# Supplier Insights Page
# Supplier quality report cards
# Supplier quality insights dashboard
# Compare suppliers and battery types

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
from datetime import datetime

st.set_page_config(page_title="Supplier Insights", layout="wide")

st.title("Supplier Quality Insights")
st.markdown("Comprehensive supplier performance analysis and report cards")

session = get_active_session()
data_access = DataAccess(session)
viz = Visualizations()

try:
    with st.spinner("Loading supplier data..."):
        supplier_data = data_access.get_supplier_insights()
        daily_features = data_access.get_daily_features()
        anomalies = data_access.get_anomaly_alerts()
        supplier_trend = data_access.get_supplier_quality_trend()
    
    if not supplier_data.empty:
        # Summary metrics
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            if 'SUPPLIER_ID' in supplier_data.columns:
                total_suppliers = supplier_data['SUPPLIER_ID'].nunique()
                st.metric("Total Suppliers", total_suppliers)
        
        with col2:
            if not daily_features.empty and 'DTC_COUNT' in daily_features.columns:
                avg_dtc = int(daily_features.groupby('SUPPLIER_ID')['DTC_COUNT'].sum().mean())
                st.metric("Avg DTC per Supplier", f"{avg_dtc:,}")
        
        with col3:
            if not anomalies.empty and 'SUPPLIER_NAME' in anomalies.columns:
                suppliers_with_anomalies = anomalies['SUPPLIER_NAME'].nunique()
                st.metric("Suppliers with Anomalies", suppliers_with_anomalies)
        
        with col4:
            if not daily_features.empty:
                best_supplier = daily_features.groupby('SUPPLIER_ID')['DTC_COUNT'].sum().idxmin()
                st.metric("Best Performer", f"Supplier {best_supplier}")
        
        st.divider()
        
        # Supplier report card
        st.markdown("### 📋 Supplier Report Card")
        
        # Calculate metrics per supplier
        if not daily_features.empty:
            supplier_metrics = daily_features.groupby('SUPPLIER_ID').agg({
                'DTC_COUNT': ['sum', 'mean', 'std']
            }).reset_index()
            supplier_metrics.columns = ['SUPPLIER_ID', 'TOTAL_DTC', 'AVG_DTC', 'STD_DTC']
            
            # Add anomaly count
            if not anomalies.empty and 'SUPPLIER_ID' in anomalies.columns:
                anomaly_counts = anomalies.groupby('SUPPLIER_ID').size().reset_index(name='ANOMALY_COUNT')
                supplier_metrics = supplier_metrics.merge(anomaly_counts, on='SUPPLIER_ID', how='left')
                supplier_metrics['ANOMALY_COUNT'] = supplier_metrics['ANOMALY_COUNT'].fillna(0)
            else:
                supplier_metrics['ANOMALY_COUNT'] = 0
            
            # Calculate defect rate (normalized)
            max_dtc = supplier_metrics['TOTAL_DTC'].max()
            supplier_metrics['DEFECT_RATE'] = (supplier_metrics['TOTAL_DTC'] / max_dtc * 100).round(1)
            
            # Calculate quality score (inverse of defect rate)
            supplier_metrics['QUALITY_SCORE'] = (100 - supplier_metrics['DEFECT_RATE']).round(1)
            
            supplier_metrics['SUPPLIER_ID'] = 'Supplier ' + supplier_metrics['SUPPLIER_ID'].astype(str)
            supplier_metrics = supplier_metrics.sort_values('QUALITY_SCORE', ascending=False)
            
            # Display report card
            st.dataframe(
                supplier_metrics[['SUPPLIER_ID', 'TOTAL_DTC', 'AVG_DTC', 'ANOMALY_COUNT', 'DEFECT_RATE', 'QUALITY_SCORE']],
                use_container_width=True,
                hide_index=True,
                column_config={
                    'SUPPLIER_ID': st.column_config.TextColumn('Supplier', width='medium'),
                    'TOTAL_DTC': st.column_config.NumberColumn('Total DTCs', format='%d'),
                    'AVG_DTC': st.column_config.NumberColumn('Avg DTC/Day', format='%.1f'),
                    'ANOMALY_COUNT': st.column_config.NumberColumn('Anomalies', format='%d'),
                    'DEFECT_RATE': st.column_config.NumberColumn('Defect Rate %', format='%.1f%%'),
                    'QUALITY_SCORE': st.column_config.ProgressColumn('Quality Score', format='%.1f', min_value=0, max_value=100)
                }
            )
        
        st.divider()
        
        # Visualizations
        col1, col2 = st.columns(2)
        
        with col1:
            st.markdown("### 📊 Supplier Performance Comparison")
            if not daily_features.empty:
                supplier_totals = daily_features.groupby('SUPPLIER_ID')['DTC_COUNT'].sum().reset_index()
                supplier_totals = supplier_totals.sort_values('DTC_COUNT', ascending=True)
                supplier_totals['SUPPLIER_ID'] = 'Supplier ' + supplier_totals['SUPPLIER_ID'].astype(str)
                
                fig = go.Figure(go.Bar(
                    x=supplier_totals['DTC_COUNT'],
                    y=supplier_totals['SUPPLIER_ID'],
                    orientation='h',
                    marker_color=viz.COLORS['primary']
                ))
                
                fig.update_layout(
                    title='Total DTC Events by Supplier',
                    xaxis_title='DTC Count',
                    yaxis_title='Supplier',
                    template='plotly_white',
                    height=400
                )
                st.plotly_chart(fig, use_container_width=True)
        
        with col2:
            st.markdown("### 🎯 Quality Score Distribution")
            if 'supplier_metrics' in locals():
                fig = viz.create_pie_chart(
                    df=supplier_metrics,
                    names='SUPPLIER_ID',
                    values='QUALITY_SCORE',
                    title='Quality Score Distribution'
                )
                st.plotly_chart(fig, use_container_width=True)
        
        st.divider()
        
        # Supplier drill-down
        st.markdown("### 🔍 Supplier Deep Dive")
        
        if not daily_features.empty:
            suppliers = sorted(daily_features['SUPPLIER_ID'].unique().tolist())
            selected_supplier = st.selectbox(
                "Select Supplier for Detailed Analysis",
                suppliers,
                format_func=lambda x: f"Supplier {x}"
            )
            
            if selected_supplier:
                supplier_detail = daily_features[daily_features['SUPPLIER_ID'] == selected_supplier]
                
                col1, col2, col3 = st.columns(3)
                
                with col1:
                    total = int(supplier_detail['DTC_COUNT'].sum())
                    st.metric(f"Supplier {selected_supplier} - Total DTCs", f"{total:,}")
                
                with col2:
                    avg = supplier_detail['DTC_COUNT'].mean()
                    st.metric("Average DTC/Day", f"{avg:.1f}")
                
                with col3:
                    if not anomalies.empty and 'SUPPLIER_ID' in anomalies.columns:
                        supplier_anomalies = len(anomalies[anomalies['SUPPLIER_ID'] == selected_supplier])
                        st.metric("Anomalies Detected", supplier_anomalies)
                
                # Time series trend
                if 'EVENT_DATE' in supplier_detail.columns:
                    st.markdown(f"#### Supplier {selected_supplier} - DTC Trend Over Time")
                    
                    daily_trend = supplier_detail.groupby('EVENT_DATE')['DTC_COUNT'].sum().reset_index()
                    daily_trend = daily_trend.sort_values('EVENT_DATE')
                    
                    fig = viz.create_line_chart(
                        df=daily_trend,
                        x='EVENT_DATE',
                        y='DTC_COUNT',
                        title=f'Daily DTC Trend - Supplier {selected_supplier}',
                        color=viz.COLORS['danger'],
                        show_markers=True
                    )
                    st.plotly_chart(fig, use_container_width=True)
                
                # Component breakdown
                if 'BATTERY_TYPE_ID' in supplier_detail.columns:
                    st.markdown(f"#### 🔋 Battery Type Breakdown - Supplier {selected_supplier}")
                    
                    battery_breakdown = supplier_detail.groupby('BATTERY_TYPE_ID')['DTC_COUNT'].sum().reset_index()
                    battery_breakdown = battery_breakdown.sort_values('DTC_COUNT', ascending=False)
                    battery_breakdown['BATTERY_TYPE_ID'] = 'Type ' + battery_breakdown['BATTERY_TYPE_ID'].astype(str)
                    
                    fig = viz.create_bar_chart(
                        df=battery_breakdown,
                        x='BATTERY_TYPE_ID',
                        y='DTC_COUNT',
                        title='DTC Count by Battery Type',
                        color=viz.COLORS['warning']
                    )
                    st.plotly_chart(fig, use_container_width=True)
        
        st.divider()
        
        # Supplier comparison over time
        if not supplier_trend.empty:
            st.markdown("### Supplier Quality Trend Comparison")
            
            fig = go.Figure()
            
            # Check which column exists - SUPPLIER_ID or SUPPLIER_NAME
            supplier_col = 'SUPPLIER_NAME' if 'SUPPLIER_NAME' in supplier_trend.columns else 'SUPPLIER_ID'
            
            for supplier_id in supplier_trend[supplier_col].unique():
                supplier_data_trend = supplier_trend[supplier_trend[supplier_col] == supplier_id]
                if 'EVENT_DATE' in supplier_data_trend.columns:
                    supplier_data_trend = supplier_data_trend.sort_values('EVENT_DATE')
                    
                    fig.add_trace(go.Scatter(
                        x=supplier_data_trend['EVENT_DATE'],
                        y=supplier_data_trend['DTC_COUNT'],
                        mode='lines+markers',
                        name=supplier_id
                    ))
            
            fig.update_layout(
                title='Supplier Performance Comparison Over Time',
                xaxis_title='Date',
                yaxis_title='DTC Count',
                template='plotly_white',
                height=500,
                hovermode='x unified'
            )
            
            st.plotly_chart(fig, use_container_width=True)
    
    else:
        st.warning("No supplier data available")
    
    st.divider()
    st.caption(f"Supplier insights last updated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")

except Exception as e:
    st.error(f"Error loading supplier insights: {str(e)}")
    st.info("Please ensure required views are available in HACKATHON_DB.ANALYTICS schema")
