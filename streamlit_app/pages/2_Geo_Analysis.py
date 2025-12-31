# Geo Analysis Page
# Interactive geographic failure analysis
# Geographic analysis of battery failures
# Heatmap and regional insights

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
import plotly.express as px
import plotly.graph_objects as go
from datetime import datetime, timedelta

st.set_page_config(page_title="Geo Analysis", layout="wide")

st.title("Geographic Analysis")
st.markdown("Interactive heatmap of DTC counts by state and zipcode")

# Get session
session = get_active_session()
data_access = DataAccess(session)
viz = Visualizations()

try:
    # Sidebar filters
    st.sidebar.markdown("### 🔍 Filters")
    
    # Date range filter
    st.sidebar.markdown("#### Date Range")
    
    # Get date range from data
    daily_features = data_access.get_daily_features()
    
    if not daily_features.empty and 'EVENT_DATE' in daily_features.columns:
        min_date = pd.to_datetime(daily_features['EVENT_DATE'].min()).date()
        max_date = pd.to_datetime(daily_features['EVENT_DATE'].max()).date()
        
        date_range = st.sidebar.date_input(
            "Select date range",
            value=(min_date, max_date),
            min_value=min_date,
            max_value=max_date
        )
        
        if isinstance(date_range, tuple) and len(date_range) == 2:
            start_date, end_date = date_range
        else:
            start_date = min_date
            end_date = max_date
    else:
        start_date = None
        end_date = None
        st.sidebar.info("No date data available")
    
    # Load geographic data
    with st.spinner("Loading geographic data..."):
        if start_date and end_date:
            heatmap_data = data_access.get_heatmap_data(
                start_date=str(start_date),
                end_date=str(end_date)
            )
        else:
            heatmap_data = data_access.get_heatmap_data()
    
    # Main content
    if not heatmap_data.empty:
        # Summary metrics
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            if 'STATE' in heatmap_data.columns:
                total_states = heatmap_data['STATE'].nunique()
                st.metric("States Affected", total_states)
            else:
                st.metric("States Affected", "N/A")
        
        with col2:
            if 'DTC_COUNT' in heatmap_data.columns:
                total_dtc = int(heatmap_data['DTC_COUNT'].sum())
                st.metric("Total DTC Events", f"{total_dtc:,}")
            else:
                st.metric("Total DTC Events", "N/A")
        
        with col3:
            if 'DTC_COUNT' in heatmap_data.columns:
                avg_dtc = int(heatmap_data['DTC_COUNT'].mean())
                st.metric("Avg DTC per State", f"{avg_dtc:,}")
            else:
                st.metric("Avg DTC per State", "N/A")
        
        with col4:
            if 'STATE' in heatmap_data.columns and 'DTC_COUNT' in heatmap_data.columns:
                top_state = heatmap_data.groupby('STATE')['DTC_COUNT'].sum().idxmax()
                st.metric("Top State", top_state)
            else:
                st.metric("Top State", "N/A")
        
        st.divider()
        
        # Geographic visualization
        st.markdown("### 🗺 DTC Events by State")
        
        # Aggregate by state
        if 'STATE' in heatmap_data.columns and 'DTC_COUNT' in heatmap_data.columns:
            state_summary = heatmap_data.groupby('STATE')['DTC_COUNT'].sum().reset_index()
            state_summary = state_summary.sort_values('DTC_COUNT', ascending=False)
            
            # Show data summary
            st.info(f"📊 Data loaded: {len(state_summary)} states with DTC counts ranging from {state_summary['DTC_COUNT'].min():,} to {state_summary['DTC_COUNT'].max():,}")
            
            # Create horizontal bar chart showing all states (more reliable than choropleth)
            fig = go.Figure()
            
            # Add horizontal bar trace
            fig.add_trace(go.Bar(
                y=state_summary['STATE'][::-1],  # Reverse to show highest at top
                x=state_summary['DTC_COUNT'][::-1],
                orientation='h',
                marker=dict(
                    color=state_summary['DTC_COUNT'][::-1],
                    colorscale='Reds',
                    showscale=True,
                    colorbar=dict(title="DTC Events")
                ),
                text=state_summary['DTC_COUNT'][::-1],
                texttemplate='%{text:,}',
                textposition='outside',
                hovertemplate='<b>%{y}</b><br>DTC Events: %{x:,}<extra></extra>'
            ))
            
            fig.update_layout(
                title='DTC Events Distribution Across All States',
                xaxis_title='DTC Event Count',
                yaxis_title='State',
                height=1200,  # Tall enough to show all 50 states
                template='plotly_white',
                showlegend=False,
                margin=dict(l=50, r=150, t=50, b=50)
            )
            
            st.plotly_chart(fig, use_container_width=True, key="state_bar_chart")
            st.success("✅ Geographic visualization loaded successfully")
            
        else:
            st.info("State data not available for visualization")
        
        st.divider()
        
        # Two column layout for detailed analysis
        col_left, col_right = st.columns(2)
        
        with col_left:
            st.markdown("### Top 10 States by DTC Count")
            if 'STATE' in heatmap_data.columns and 'DTC_COUNT' in heatmap_data.columns:
                top_10_states = state_summary.head(10)
                
                fig = viz.create_bar_chart(
                    df=top_10_states,
                    x='STATE',
                    y='DTC_COUNT',
                    title='Top 10 States with Most DTC Events',
                    color=viz.COLORS['danger']
                )
                st.plotly_chart(fig, use_container_width=True)
            else:
                st.info("State data not available")
        
        with col_right:
            st.markdown("### DTC Distribution")
            if 'STATE' in heatmap_data.columns and 'DTC_COUNT' in heatmap_data.columns:
                # Histogram of DTC counts
                fig = go.Figure()
                fig.add_trace(go.Histogram(
                    x=state_summary['DTC_COUNT'],
                    nbinsx=20,
                    marker_color=viz.COLORS['primary']
                ))
                
                fig.update_layout(
                    title='Distribution of DTC Events Across States',
                    xaxis_title='DTC Count',
                    yaxis_title='Number of States',
                    template='plotly_white'
                )
                st.plotly_chart(fig, use_container_width=True)
            else:
                st.info("Distribution data not available")
        
        st.divider()
        
        # Detailed state table
        st.markdown("### 📋 Detailed State Analysis")
        
        if 'STATE' in heatmap_data.columns:
            # Add search/filter
            search_state = st.text_input("Search for a state", "")
            
            if search_state:
                filtered_data = state_summary[
                    state_summary['STATE'].str.contains(search_state, case=False, na=False)
                ]
            else:
                filtered_data = state_summary
            
            # Display table
            st.dataframe(
                filtered_data,
                use_container_width=True,
                hide_index=True,
                column_config={
                    'STATE': st.column_config.TextColumn('State', width='medium'),
                    'DTC_COUNT': st.column_config.NumberColumn(
                        'DTC Events',
                        format='%d',
                        width='medium'
                    )
                }
            )
            
            st.caption(f"Showing {len(filtered_data)} of {len(state_summary)} states")
        else:
            st.info("Detailed state data not available")
        
        # Weather correlation (if available)
        st.divider()
        st.markdown("### Weather Correlation Analysis")
        
        # Check if weather data is available
        if 'AVG_TEMP_F' in heatmap_data.columns or 'TOT_SNOWFALL_IN' in heatmap_data.columns:
            col1, col2 = st.columns(2)
            
            with col1:
                if 'AVG_TEMP_F' in heatmap_data.columns and 'DTC_COUNT' in heatmap_data.columns:
                    st.markdown("#### Temperature vs DTC Events")
                    fig = viz.create_scatter_plot(
                        df=heatmap_data,
                        x='AVG_TEMP_F',
                        y='DTC_COUNT',
                        title='Temperature Impact on DTC Events'
                    )
                    st.plotly_chart(fig, use_container_width=True)
            
            with col2:
                if 'TOT_SNOWFALL_IN' in heatmap_data.columns and 'DTC_COUNT' in heatmap_data.columns:
                    st.markdown("#### Snowfall vs DTC Events")
                    fig = viz.create_scatter_plot(
                        df=heatmap_data,
                        x='TOT_SNOWFALL_IN',
                        y='DTC_COUNT',
                        title='Snowfall Impact on DTC Events'
                    )
                    st.plotly_chart(fig, use_container_width=True)
        else:
            st.info("Weather correlation data not available in current dataset")
        
    else:
        st.warning("No geographic data available for the selected date range")
        st.info("Try adjusting the date range filter in the sidebar")
    
    # Footer
    st.divider()
    st.caption(f"Geographic analysis last updated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    st.caption("Use the sidebar filters to adjust date range and view different time periods")

except Exception as e:
    st.error(f"Error loading geographic analysis: {str(e)}")
    st.info("Please ensure HEATMAP_DTC_BY_STATE view is available in HACKATHON_DB.ANALYTICS schema")
    
    # Show connection status
    try:
        current_db = session.sql("SELECT CURRENT_DATABASE()").collect()[0][0]
        current_schema = session.sql("SELECT CURRENT_SCHEMA()").collect()[0][0]
        st.success(f"Connected to {current_db}.{current_schema}")
    except:
        st.error("⚠ Unable to connect to Snowflake")
