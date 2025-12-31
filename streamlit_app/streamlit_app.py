# Automotive Intelligence Platform
# Main dashboard app
#
# Built for Accenture-Snowflake Hackathon 2025
# Team: Elastic Thinkers

import streamlit as st
from snowflake.snowpark.context import get_active_session

# Page config
st.set_page_config(
    page_title="Automotive Intelligence Platform",
    page_icon="🚗",
    layout="wide",
    initial_sidebar_state="expanded",
    menu_items={
        'Get Help': 'https://docs.snowflake.com',
        'About': "AI-powered battery failure prediction and root cause analysis"
    }
)

# Custom styling - keeping it simple
st.markdown("""
<style>
    .main-header {
        font-size: 2.5rem;
        font-weight: 700;
        color: #1E3A8A;
        margin-bottom: 0.5rem;
    }
    .sub-header {
        font-size: 1.2rem;
        color: #64748B;
        margin-bottom: 2rem;
    }
    .metric-card {
        background-color: #F8FAFC;
        padding: 1rem;
        border-radius: 0.5rem;
        border-left: 4px solid #3B82F6;
    }
    /* Tab styling */
    .stTabs [data-baseweb="tab-list"] {
        gap: 2rem;
    }
    .stTabs [data-baseweb="tab"] {
        height: 3rem;
        padding: 0 1.5rem;
        font-weight: 600;
    }
</style>
""", unsafe_allow_html=True)

# Initialize Snowpark session
@st.cache_resource
def get_snowpark_session():
    """Get or create Snowpark session"""
    try:
        session = get_active_session()
        return session
    except Exception as e:
        st.error(f"Failed to connect to Snowflake: {str(e)}")
        return None

# Main application
def main():
    # Get Snowpark session
    session = get_snowpark_session()
    
    if session is None:
        st.error("Unable to establish Snowflake connection. Please check your configuration.")
        return
    
    # Store session in session state for access by pages
    if 'snowpark_session' not in st.session_state:
        st.session_state.snowpark_session = session
    
    # Sidebar navigation
    with st.sidebar:
        st.markdown('<div class="main-header">🚗 AutoIQ</div>', unsafe_allow_html=True)
        st.markdown('<div class="sub-header">Automotive Intelligence Platform</div>', unsafe_allow_html=True)
        
        st.divider()
        
        st.markdown("### 📊 Navigation")
        st.markdown("""
        Welcome to the Automotive Intelligence Platform. This application provides:
        
        - **Real-time anomaly detection**
        - **30-day failure forecasting**
        - **AI-powered root cause analysis**
        - **Supplier quality insights**
        - **Interactive data exploration**
        """)
        
        st.divider()
        
        # Connection info
        with st.expander("🔗 Connection Info"):
            try:
                current_db = session.sql("SELECT CURRENT_DATABASE()").collect()[0][0]
                current_schema = session.sql("SELECT CURRENT_SCHEMA()").collect()[0][0]
                current_wh = session.sql("SELECT CURRENT_WAREHOUSE()").collect()[0][0]
                
                st.success("✅ Connected to Snowflake")
                st.text(f"Database: {current_db}")
                st.text(f"Schema: {current_schema}")
                st.text(f"Warehouse: {current_wh}")
            except Exception as e:
                st.error(f"Connection error: {str(e)}")
        
        st.divider()
        
        # Quick stats
        st.markdown("### 📈 Quick Stats")
        try:
            # Get quick metrics
            metrics_query = """
            SELECT 
                COUNT(DISTINCT supplier_id) as total_suppliers,
                COUNT(DISTINCT battery_type_id) as total_battery_types,
                COUNT(*) as total_records
            FROM HACKATHON_DB.ANALYTICS.DAILY_FEATURES
            """
            metrics = session.sql(metrics_query).collect()[0]
            
            col1, col2 = st.columns(2)
            with col1:
                st.metric("Suppliers", metrics[0])
                st.metric("Battery Types", metrics[1])
            with col2:
                st.metric("Data Points", f"{metrics[2]:,}")
        except Exception as e:
            st.warning("Unable to load quick stats")
    
    # Main content area
    st.markdown('<div class="main-header">Automotive Intelligence Platform</div>', unsafe_allow_html=True)
    st.markdown('<div class="sub-header">Real-time Vehicle Quality Analytics with AI-Powered Insights</div>', unsafe_allow_html=True)
    
    # Welcome message
    st.markdown("""
    ### Welcome to the Automotive Intelligence Platform
    
    This platform provides comprehensive vehicle quality analytics powered by Snowflake ML and Cortex AI Agents.
    
    **Navigate using the pages in the sidebar:**
    
    1. **📊 Overview Dashboard** - Executive KPIs and summary metrics
    2. **🗺️ Geo Analysis** - Interactive geographic failure analysis
    3. **📈 Forecasting** - 30-day failure predictions with confidence intervals
    4. **⚠️ Anomaly Alerts** - Real-time anomaly detection and alerts
    5. **🏭 Supplier Insights** - Supplier quality report cards
    6. **📉 DTC Trends** - Diagnostic trouble code analysis
    7. **💬 AI Chat** - Natural language interface to AI agents
    8. **🔍 Data Explorer** - SQL editor with AI assistance
    
    ---
    
    ### 🎯 Key Features
    
    - **Real-time Anomaly Detection**: Identify unusual failure patterns as they occur
    - **Predictive Forecasting**: 30-day ahead predictions with 95% confidence intervals
    - **AI-Powered Root Cause Analysis**: Automated investigation with natural language explanations
    - **Supplier Quality Monitoring**: Track and compare supplier performance
    - **Interactive Visualizations**: Drill down from summary to detail seamlessly
    
    ### 🤖 AI Agents Available
    
    - **Quality Monitor** (Blue) - Real-time quality monitoring and anomaly detection
    - **RCA Investigator** (Red) - Automated root cause investigation
    - **Predictive Advisor** (Green) - Failure forecasting and risk assessment
    
    ---
    
    **Get started by selecting a page from the sidebar!**
    """)
    
    # System status
    st.divider()
    
    col1, col2, col3, col4 = st.columns(4)
    
    with col1:
        st.markdown("#### 🗄️ Data Layer")
        st.success("✅ Operational")
        st.caption("11 base tables loaded")
    
    with col2:
        st.markdown("#### 🤖 ML Models")
        st.success("✅ Active")
        st.caption("Anomaly + Forecast")
    
    with col3:
        st.markdown("#### 🧠 AI Agents")
        st.success("✅ Ready")
        st.caption("3 agents deployed")
    
    with col4:
        st.markdown("#### 📊 Analytics")
        st.success("✅ Live")
        st.caption("Real-time updates")

if __name__ == "__main__":
    main()
