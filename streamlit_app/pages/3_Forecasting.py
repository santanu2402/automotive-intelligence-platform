# Forecasting Page
# 30-day failure predictions with confidence intervals
# Forecasting dashboard for predictive analytics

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

st.set_page_config(page_title="Forecasting", layout="wide")

st.title("Failure Forecasting")
st.markdown("30-day predictions with 95% confidence intervals powered by Snowflake ML")

# Get session
session = get_active_session()
data_access = DataAccess(session)
viz = Visualizations()

try:
    # Load forecast data
    with st.spinner("Loading forecast data..."):
        forecasts = data_access.get_weekly_forecasts()
        daily_features = data_access.get_daily_features()
    
    if not forecasts.empty:
        # Summary metrics
        col1, col2, col3, col4 = st.columns(4)
        
        with col1:
            if 'PREDICTED_DTC_COUNT' in forecasts.columns:
                total_predicted = int(forecasts['PREDICTED_DTC_COUNT'].sum())
                st.metric("Total Predicted DTCs", f"{total_predicted:,}")
            else:
                st.metric("Total Predicted DTCs", "N/A")
        
        with col2:
            if 'SUPPLIER_ID' in forecasts.columns:
                suppliers_forecasted = forecasts['SUPPLIER_ID'].nunique()
                st.metric("Suppliers Forecasted", suppliers_forecasted)
            else:
                st.metric("Suppliers Forecasted", "N/A")
        
        with col3:
            if 'FORECAST_DATE' in forecasts.columns:
                forecast_days = forecasts['FORECAST_DATE'].nunique()
                st.metric("Forecast Horizon", f"{forecast_days} days")
            else:
                st.metric("Forecast Horizon", "N/A")
        
        with col4:
            if 'CONFIDENCE_HIGH' in forecasts.columns and 'CONFIDENCE_LOW' in forecasts.columns:
                avg_confidence_width = (forecasts['CONFIDENCE_HIGH'] - forecasts['CONFIDENCE_LOW']).mean()
                st.metric("Avg Confidence Width", f"{avg_confidence_width:.1f}")
            else:
                st.metric("Avg Confidence Width", "N/A")
        
        st.divider()
        
        # Filters
        st.markdown("### 🔍 Forecast Filters")
        col_filter1, col_filter2 = st.columns(2)
        
        with col_filter1:
            if 'SUPPLIER_ID' in forecasts.columns:
                suppliers = ['All'] + sorted(forecasts['SUPPLIER_ID'].unique().tolist())
                selected_supplier = st.selectbox("Select Supplier", suppliers)
            else:
                selected_supplier = 'All'
        
        with col_filter2:
            if 'BATTERY_TYPE_ID' in forecasts.columns:
                battery_types = ['All'] + sorted(forecasts['BATTERY_TYPE_ID'].unique().tolist())
                selected_battery = st.selectbox("Select Battery Type", battery_types)
            else:
                selected_battery = 'All'
        
        # Filter data
        filtered_forecasts = forecasts.copy()
        if selected_supplier != 'All' and 'SUPPLIER_ID' in forecasts.columns:
            filtered_forecasts = filtered_forecasts[filtered_forecasts['SUPPLIER_ID'] == selected_supplier]
        if selected_battery != 'All' and 'BATTERY_TYPE_ID' in forecasts.columns:
            filtered_forecasts = filtered_forecasts[filtered_forecasts['BATTERY_TYPE_ID'] == selected_battery]
        
        st.divider()
        
        # Main forecast chart
        st.markdown("### 📈 30-Day Failure Forecast")
        
        if not filtered_forecasts.empty and all(col in filtered_forecasts.columns for col in ['FORECAST_DATE', 'PREDICTED_DTC_COUNT', 'CONFIDENCE_LOW', 'CONFIDENCE_HIGH']):
            # Aggregate by date
            daily_forecast = filtered_forecasts.groupby('FORECAST_DATE').agg({
                'PREDICTED_DTC_COUNT': 'sum',
                'CONFIDENCE_LOW': 'sum',
                'CONFIDENCE_HIGH': 'sum'
            }).reset_index()
            
            daily_forecast = daily_forecast.sort_values('FORECAST_DATE')
            
            # Create forecast chart with confidence bands
            fig = go.Figure()
            
            # Forecast line
            fig.add_trace(go.Scatter(
                x=daily_forecast['FORECAST_DATE'],
                y=daily_forecast['PREDICTED_DTC_COUNT'],
                mode='lines+markers',
                name='Predicted DTC Count',
                line=dict(color=viz.COLORS['warning'], width=3),
                marker=dict(size=8)
            ))
            
            # Upper confidence bound
            fig.add_trace(go.Scatter(
                x=daily_forecast['FORECAST_DATE'],
                y=daily_forecast['CONFIDENCE_HIGH'],
                mode='lines',
                name='Upper Bound (95%)',
                line=dict(width=0),
                showlegend=False,
                hoverinfo='skip'
            ))
            
            # Lower confidence bound with fill
            fig.add_trace(go.Scatter(
                x=daily_forecast['FORECAST_DATE'],
                y=daily_forecast['CONFIDENCE_LOW'],
                mode='lines',
                name='95% Confidence Interval',
                fill='tonexty',
                fillcolor='rgba(251, 146, 60, 0.2)',
                line=dict(width=0)
            ))
            
            fig.update_layout(
                title='30-Day DTC Failure Forecast with 95% Confidence Intervals',
                xaxis_title='Date',
                yaxis_title='Predicted DTC Count',
                template='plotly_white',
                hovermode='x unified',
                height=500,
                yaxis=dict(
                    tickformat=',.0f',  # Format with commas
                    tickmode='auto'
                )
            )
            
            st.plotly_chart(fig, use_container_width=True)
            
            st.caption("The shaded area represents the 95% confidence interval. Actual values are expected to fall within this range.")
        else:
            st.info("Insufficient data for forecast visualization")
        
        st.divider()
        
        # Supplier-level forecasts
        st.markdown("### Forecast by Supplier")
        
        if 'SUPPLIER_ID' in forecasts.columns and 'PREDICTED_DTC_COUNT' in forecasts.columns:
            col1, col2 = st.columns(2)
            
            with col1:
                # Bar chart of total predicted by supplier
                supplier_forecast = forecasts.groupby('SUPPLIER_ID')['PREDICTED_DTC_COUNT'].sum().reset_index()
                supplier_forecast = supplier_forecast.sort_values('PREDICTED_DTC_COUNT', ascending=False)
                supplier_forecast['SUPPLIER_ID'] = 'Supplier ' + supplier_forecast['SUPPLIER_ID'].astype(str)
                
                fig = viz.create_bar_chart(
                    df=supplier_forecast,
                    x='SUPPLIER_ID',
                    y='PREDICTED_DTC_COUNT',
                    title='Total Predicted DTCs by Supplier (30 days)',
                    color=viz.COLORS['danger']
                )
                st.plotly_chart(fig, use_container_width=True)
            
            with col2:
                # Pie chart of supplier distribution
                fig = viz.create_pie_chart(
                    df=supplier_forecast,
                    names='SUPPLIER_ID',
                    values='PREDICTED_DTC_COUNT',
                    title='Predicted DTC Distribution by Supplier'
                )
                st.plotly_chart(fig, use_container_width=True)
        
        st.divider()
        
        # Detailed forecast table
        st.markdown("### 📋 Detailed Forecast Data")
        
        # Prepare display data
        display_forecasts = filtered_forecasts.copy()
        
        # Format columns for display
        display_cols = []
        if 'FORECAST_DATE' in display_forecasts.columns:
            display_cols.append('FORECAST_DATE')
        if 'SUPPLIER_ID' in display_forecasts.columns:
            display_forecasts['SUPPLIER_ID'] = 'Supplier ' + display_forecasts['SUPPLIER_ID'].astype(str)
            display_cols.append('SUPPLIER_ID')
        if 'BATTERY_TYPE_ID' in display_forecasts.columns:
            display_forecasts['BATTERY_TYPE_ID'] = 'Type ' + display_forecasts['BATTERY_TYPE_ID'].astype(str)
            display_cols.append('BATTERY_TYPE_ID')
        if 'PREDICTED_DTC_COUNT' in display_forecasts.columns:
            display_cols.append('PREDICTED_DTC_COUNT')
        if 'CONFIDENCE_LOW' in display_forecasts.columns:
            display_cols.append('CONFIDENCE_LOW')
        if 'CONFIDENCE_HIGH' in display_forecasts.columns:
            display_cols.append('CONFIDENCE_HIGH')
        
        if display_cols:
            st.dataframe(
                display_forecasts[display_cols].head(50),
                use_container_width=True,
                hide_index=True,
                column_config={
                    'FORECAST_DATE': st.column_config.DateColumn('Forecast Date'),
                    'PREDICTED_DTC_COUNT': st.column_config.NumberColumn('Predicted', format='%.0f'),
                    'CONFIDENCE_LOW': st.column_config.NumberColumn('Lower Bound', format='%.0f'),
                    'CONFIDENCE_HIGH': st.column_config.NumberColumn('Upper Bound', format='%.0f')
                }
            )
            st.caption(f"Showing top 50 of {len(filtered_forecasts)} forecast records")
        else:
            st.dataframe(filtered_forecasts.head(50), use_container_width=True, hide_index=True)
        
        st.divider()
        
        # Forecast methodology
        with st.expander("📖 Forecast Methodology"):
            st.markdown("""
            ### How the Forecast Works
            
            **Model Type:** Snowflake ML Forecast (Ensemble)
            - Combines Prophet, ARIMA, and Gradient Boosting algorithms
            - Automatically selects best-performing model
            
            **Input Features:**
            - Historical DTC counts (weekly aggregation)
            - Average weekly temperature
            - Average weekly wind speed
            - Total weekly snowfall
            - Supplier and battery type identifiers
            
            **Forecast Horizon:** 30 days (4-5 weeks ahead)
            
            **Confidence Intervals:** 95% prediction intervals
            - Upper Bound: 97.5th percentile
            - Lower Bound: 2.5th percentile
            - Actual values expected to fall within this range 95% of the time
            
            **Model Retraining:** Weekly via Snowflake Tasks
            
            **Use Cases:**
            - Proactive maintenance scheduling
            - Inventory planning for replacement parts
            - Supplier performance monitoring
            - Warranty cost forecasting
            """)
        
    else:
        st.warning("No forecast data available")
        st.info("Forecasts are generated weekly. Please check back later or contact your administrator.")
    
    # Footer
    st.divider()
    st.caption(f"Forecasts last updated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
    st.caption("Forecasts are generated using Snowflake ML and updated weekly")

except Exception as e:
    st.error(f"Error loading forecasts: {str(e)}")
    st.info("Please ensure WEEKLY_FORECAST_TABLE is available in HACKATHON_DB.ANALYTICS schema")
    
    # Show connection status
    try:
        current_db = session.sql("SELECT CURRENT_DATABASE()").collect()[0][0]
        current_schema = session.sql("SELECT CURRENT_SCHEMA()").collect()[0][0]
        st.success(f"Connected to {current_db}.{current_schema}")
    except:
        st.error("⚠ Unable to connect to Snowflake")
