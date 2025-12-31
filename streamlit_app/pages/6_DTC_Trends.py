# DTC Trends Page
# Diagnostic trouble code analysis
# DTC Trends Analysis page
# Shows temporal patterns in error codes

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
import plotly.express as px
from datetime import datetime

st.set_page_config(page_title="DTC Trends", layout="wide")

st.title("DTC Trends Analysis")
st.markdown("Comprehensive analysis of diagnostic trouble codes")

session = get_active_session()
data_access = DataAccess(session)
viz = Visualizations()

try:
    with st.spinner("Loading DTC data..."):
        dtc_trends = data_access.get_dtc_trends()
        daily_features = data_access.get_daily_features()
    
    if not dtc_trends.empty:
        # Summary metrics
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            if 'DTC_ERROR_CODE_TEXT' in dtc_trends.columns:
                unique_codes = dtc_trends['DTC_ERROR_CODE_TEXT'].nunique()
                st.metric("Unique DTC Codes", unique_codes)
        
        with col2:
            if 'FREQUENCY' in dtc_trends.columns:
                total_occurrences = int(dtc_trends['FREQUENCY'].sum())
                st.metric("Total Occurrences", f"{total_occurrences:,}")
        
        with col3:
            if 'DTC_ERROR_CODE_TEXT' in dtc_trends.columns and 'FREQUENCY' in dtc_trends.columns:
                top_code = dtc_trends.iloc[0]['DTC_ERROR_CODE_TEXT']
                st.metric("Most Frequent Code", top_code)
        
        with col4:
            if 'FREQUENCY' in dtc_trends.columns:
                avg_frequency = int(dtc_trends['FREQUENCY'].mean())
                st.metric("Avg Frequency", f"{avg_frequency:,}")
        
        st.divider()
        
        # Top DTC codes - determine actual count first
        if 'DTC_ERROR_CODE_TEXT' in dtc_trends.columns and 'FREQUENCY' in dtc_trends.columns:
            # Filter out null/empty values to get valid count
            valid_dtc = dtc_trends[dtc_trends['DTC_ERROR_CODE_TEXT'].notna()].copy()
            valid_dtc = valid_dtc[valid_dtc['DTC_ERROR_CODE_TEXT'] != '']
            valid_dtc = valid_dtc[valid_dtc['DTC_ERROR_CODE_TEXT'] != 'null']
            
            # Determine how many codes we actually have
            actual_count = min(len(valid_dtc), 10)
            pie_count = min(len(valid_dtc), 5)
            
            # Dynamic section header
            st.markdown(f"### 🔝 Top {actual_count} Most Frequent DTC Codes")
            
            col1, col2 = st.columns([2, 1])
            
            with col1:
                # Bar chart
                top_n = valid_dtc.head(actual_count)
                
                # Create bar chart with proper formatting
                fig = go.Figure()
                fig.add_trace(go.Bar(
                    x=top_n['DTC_ERROR_CODE_TEXT'],
                    y=top_n['FREQUENCY'],
                    marker_color=viz.COLORS['danger'],
                    text=top_n['FREQUENCY'],
                    texttemplate='%{text:,.0f}',
                    textposition='outside',
                    hovertemplate='<b>%{x}</b><br>Frequency: %{y:,.0f}<extra></extra>'
                ))
                
                fig.update_layout(
                    title=f'Top {actual_count} Most Frequent DTC Codes',
                    xaxis_title='DTC Code',
                    yaxis_title='Frequency',
                    template='plotly_white',
                    height=500,
                    yaxis=dict(
                        tickformat=',.0f',  # Format with commas
                        tickmode='auto'
                    ),
                    showlegend=False
                )
                
                st.plotly_chart(fig, use_container_width=True)
            
            with col2:
                # Pie chart
                pie_data = valid_dtc.head(pie_count)
                
                if not pie_data.empty:
                    fig = go.Figure(data=[go.Pie(
                        labels=pie_data['DTC_ERROR_CODE_TEXT'],
                        values=pie_data['FREQUENCY'],
                        hole=0.3,
                        texttemplate='%{label}<br>%{value:,.0f}<br>(%{percent})',
                        textposition='auto',
                        hovertemplate='<b>%{label}</b><br>Frequency: %{value:,.0f}<br>Percentage: %{percent}<extra></extra>'
                    )])
                    
                    fig.update_layout(
                        title=f'Top {pie_count} DTC Distribution',
                        template='plotly_white',
                        height=500
                    )
                    st.plotly_chart(fig, use_container_width=True)
                else:
                    st.info("No valid DTC codes for pie chart")
        
        st.divider()
        
        # DTC code details
        st.markdown("### 📋 DTC Code Reference")
        
        # Search functionality
        search_term = st.text_input("🔍 Search DTC codes or descriptions", "")
        
        display_dtc = dtc_trends.copy()
        if search_term:
            mask = display_dtc.apply(lambda row: row.astype(str).str.contains(search_term, case=False).any(), axis=1)
            display_dtc = display_dtc[mask]
        
        # Display table
        display_cols = []
        if 'DTC_ERROR_CODE_TEXT' in display_dtc.columns:
            display_cols.append('DTC_ERROR_CODE_TEXT')
        if 'DESCRIPTION' in display_dtc.columns:
            display_cols.append('DESCRIPTION')
        if 'FREQUENCY' in display_dtc.columns:
            display_cols.append('FREQUENCY')
        
        if display_cols:
            st.dataframe(
                display_dtc[display_cols].head(20),
                use_container_width=True,
                hide_index=True,
                column_config={
                    'DTC_ERROR_CODE_TEXT': st.column_config.TextColumn('DTC Code', width='small'),
                    'DESCRIPTION': st.column_config.TextColumn('Description', width='large'),
                    'FREQUENCY': st.column_config.NumberColumn('Frequency', format='%d', width='small')
                }
            )
            st.caption(f"Showing {min(20, len(display_dtc))} of {len(display_dtc)} codes")
        
        st.divider()
        
        # DTC Legend
        with st.expander("📖 DTC Code Legend"):
            st.markdown("""
            ### Common DTC Codes
            
            **P1794** - Battery Voltage Circuit Malfunction  
            Indicates an issue with the battery voltage monitoring circuit.
            
            **B1317** - Battery Voltage High  
            Battery voltage exceeds normal operating range.
            
            **B1318** - Battery Voltage Low  
            Battery voltage below minimum threshold.
            
            **B1671** - Battery Module Voltage Out Of Range  
            Individual battery module voltage outside acceptable limits.
            
            **B1676** - Battery Pack Voltage Out Of Range  
            Overall battery pack voltage outside specifications.
            
            **C2100** - Battery Voltage Low - Circuit Voltage Below Threshold  
            Circuit voltage has dropped below operational threshold.
            """)
        
        # Frequency distribution
        st.markdown("### 📊 Frequency Distribution")
        
        if 'FREQUENCY' in dtc_trends.columns:
            # Filter out extreme outliers for better visualization
            freq_data = dtc_trends['FREQUENCY'].copy()
            q99 = freq_data.quantile(0.99)
            freq_filtered = freq_data[freq_data <= q99]
            
            fig = go.Figure()
            fig.add_trace(go.Histogram(
                x=freq_filtered,
                nbinsx=50,
                marker_color=viz.COLORS['primary'],
                hovertemplate='Frequency Range: %{x:,.0f}<br>Count: %{y}<extra></extra>'
            ))
            
            fig.update_layout(
                title='Distribution of DTC Code Frequencies',
                xaxis_title='Frequency',
                yaxis_title='Number of DTC Codes',
                template='plotly_white',
                height=400,
                showlegend=False,
                xaxis=dict(
                    tickformat=',.0f',  # Format x-axis with commas
                    tickmode='auto',
                    nticks=10
                ),
                yaxis=dict(
                    tickformat='d',  # Integer format for y-axis
                    tickmode='auto'
                )
            )
            
            st.plotly_chart(fig, use_container_width=True)
            
            if len(freq_data) > len(freq_filtered):
                st.caption(f"Note: Showing 99% of data ({len(freq_filtered)} codes). {len(freq_data) - len(freq_filtered)} extreme outliers excluded for better visualization.")
            
            # Show statistics
            col1, col2, col3 = st.columns(3)
            with col1:
                st.metric("Min Frequency", f"{freq_filtered.min():,.0f}")
            with col2:
                st.metric("Median Frequency", f"{freq_filtered.median():,.0f}")
            with col3:
                st.metric("Max Frequency", f"{freq_filtered.max():,.0f}")
        
        st.divider()
        
        # Time series if we have daily data
        if not daily_features.empty and 'EVENT_DATE' in daily_features.columns:
            st.markdown("### DTC Trends Over Time")
            
            daily_totals = daily_features.groupby('EVENT_DATE')['DTC_COUNT'].sum().reset_index()
            daily_totals = daily_totals.sort_values('EVENT_DATE')
            
            fig = viz.create_line_chart(
                df=daily_totals,
                x='EVENT_DATE',
                y='DTC_COUNT',
                title='Daily DTC Event Trend',
                color=viz.COLORS['danger'],
                show_markers=True
            )
            st.plotly_chart(fig, use_container_width=True)
            
            # Moving average
            if len(daily_totals) >= 7:
                daily_totals['MA7'] = daily_totals['DTC_COUNT'].rolling(window=7).mean()
                
                fig = go.Figure()
                fig.add_trace(go.Scatter(
                    x=daily_totals['EVENT_DATE'],
                    y=daily_totals['DTC_COUNT'],
                    mode='lines',
                    name='Daily DTC',
                    line=dict(color=viz.COLORS['gray'], width=1),
                    opacity=0.5
                ))
                fig.add_trace(go.Scatter(
                    x=daily_totals['EVENT_DATE'],
                    y=daily_totals['MA7'],
                    mode='lines',
                    name='7-Day Moving Average',
                    line=dict(color=viz.COLORS['primary'], width=3)
                ))
                
                fig.update_layout(
                    title='DTC Trend with 7-Day Moving Average',
                    xaxis_title='Date',
                    yaxis_title='DTC Count',
                    template='plotly_white',
                    height=400
                )
                
                st.plotly_chart(fig, use_container_width=True)
    
    else:
        st.warning("No DTC trend data available")
    
    st.divider()
    st.caption(f"DTC trends last updated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")

except Exception as e:
    st.error(f"Error loading DTC trends: {str(e)}")
    st.info("Please ensure DTC_ERROR_FREQUENCY_TABLE is available in HACKATHON_DB.ANALYTICS schema")
