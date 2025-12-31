# AI Chat Assistant Page
# Natural language interface to Cortex Agents
# AI Chat interface for Cortex Agents
# Natural language queries for quality analysis

import streamlit as st
from snowflake.snowpark.context import get_active_session
import sys
import os

# Add parent directory to path for backend imports
current_dir = os.path.dirname(os.path.abspath(__file__))
parent_dir = os.path.dirname(current_dir)
if parent_dir not in sys.path:
    sys.path.insert(0, parent_dir)

from pages.backend.agent_interface import AgentInterface
from utils.response_formatter import AgentResponseFormatter
from datetime import datetime

st.set_page_config(page_title="AI Chat", layout="wide")

st.title("AI Chat Assistant")
st.markdown("Ask questions in natural language - powered by Snowflake Cortex Agents")

session = get_active_session()
agent_interface = AgentInterface(session)
formatter = AgentResponseFormatter()

# Initialize session state for chat history
if 'messages' not in st.session_state:
    st.session_state.messages = []

# Check for next question from follow-up buttons
if 'next_question' in st.session_state and st.session_state.next_question:
    prompt = st.session_state.next_question
    st.session_state.next_question = None
    # Will be processed below

# Sidebar - Agent selection and info
with st.sidebar:
    st.markdown("### 🤖 Select AI Agent")
    
    agent_choice = st.radio(
        "Choose an agent:",
        ["quality", "rca", "predictive"],
        format_func=lambda x: {
            "quality": "🔵 Quality Monitor",
            "rca": "🔴 RCA Investigator",
            "predictive": "🟢 Predictive Advisor"
        }[x]
    )
    
    # Show agent info
    agent_info = agent_interface.get_agent_info(agent_choice)
    
    if agent_info:
        st.markdown(f"### {agent_info.get('color', '')} {agent_info.get('name', '')}")
        st.markdown(f"**{agent_info.get('description', '')}**")
        
        st.markdown("#### Capabilities:")
        for capability in agent_info.get('capabilities', []):
            st.markdown(f"- {capability}")
    
    st.divider()
    
    # Sample questions
    st.markdown("### 💡 Sample Questions")
    
    if agent_choice == "quality":
        st.markdown("""
        - Which suppliers show abnormal failure patterns?
        - Show me anomalies from the last 7 days
        - Is this spike critical or seasonal?
        - What is the average DTC count by supplier?
        """)
    elif agent_choice == "rca":
        st.markdown("""
        - Why are failures increasing for Supplier 1?
        - What's causing high P1794 errors?
        - Analyze failures for Lithium-Ion batteries
        - Which components are failing most?
        """)
    else:  # predictive
        st.markdown("""
        - Which battery type will fail most next month?
        - Which supplier needs proactive inspection?
        - Show me the 30-day failure forecast
        - Compare forecast vs historical data
        """)
    
    st.divider()
    
    # Clear chat button
    if st.button("Clear Chat History"):
        st.session_state.messages = []
        st.rerun()

# Main chat interface
st.markdown("### 💬 Chat")

# Display chat history
for message in st.session_state.messages:
    with st.chat_message(message["role"]):
        st.markdown(message["content"])
        if "timestamp" in message:
            st.caption(f"_{message['timestamp']}_")

# Chat input
if prompt := st.chat_input("Ask a question..."):
    # Add user message to chat
    st.session_state.messages.append({
        "role": "user",
        "content": prompt,
        "timestamp": datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    })
    
    # Display user message
    with st.chat_message("user"):
        st.markdown(prompt)
        st.caption(f"_{datetime.now().strftime('%Y-%m-%d %H:%M:%S')}_")
    
    # Get agent response
    with st.chat_message("assistant"):
        with st.spinner(f"Thinking..."):
            try:
                # Call appropriate agent
                if agent_choice == "quality":
                    response = agent_interface.query_quality_agent(prompt)
                elif agent_choice == "rca":
                    response = agent_interface.query_rca_agent(prompt)
                else:  # predictive
                    response = agent_interface.query_predictive_agent(prompt)
                
                if response.get('success'):
                    answer = response.get('response', 'No response received')
                    agent_name = response.get('agent', 'Agent')
                    
                    st.markdown(f"**{agent_name}:**")
                    
                    # Try to format response with enhanced UI
                    try:
                        if agent_choice == "predictive":
                            formatted = formatter.format_predictive_response(answer)
                            formatter.render_formatted_response(formatted, 'predictive')
                        elif agent_choice == "rca":
                            formatted = formatter.format_rca_response(answer)
                            formatter.render_formatted_response(formatted, 'rca')
                        elif agent_choice == "quality":
                            formatted = formatter.format_quality_response(answer)
                            formatter.render_formatted_response(formatted, 'quality')
                        
                        # Show original in expander for transparency
                        with st.expander("📄 View Original Response"):
                            st.markdown(answer)
                    
                    except Exception as format_error:
                        # Fallback to original display if formatting fails
                        st.warning("Using standard format")
                        st.markdown(answer)
                        st.caption(f"Format error: {str(format_error)}")
                    
                    st.caption(f"_{response.get('timestamp', '')}_")
                    
                    # Add assistant message to chat
                    st.session_state.messages.append({
                        "role": "assistant",
                        "content": f"**{agent_name}:**\n\n{answer}",
                        "timestamp": response.get('timestamp', ''),
                        "agent_type": agent_choice
                    })
                else:
                    error_msg = response.get('error', 'Unknown error occurred')
                    st.error(f"Error: {error_msg}")
                    
                    # Add error to chat
                    st.session_state.messages.append({
                        "role": "assistant",
                        "content": f"⚠ Error: {error_msg}",
                        "timestamp": response.get('timestamp', '')
                    })
            
            except Exception as e:
                st.error(f"Error communicating with agent: {str(e)}")
                st.session_state.messages.append({
                    "role": "assistant",
                    "content": f"⚠ Error: {str(e)}",
                    "timestamp": datetime.now().strftime("%Y-%m-%d %H:%M:%S")
                })

# Show chat history from database
st.divider()

with st.expander("📜 View Agent Interaction History"):
    try:
        history = agent_interface.get_agent_history(limit=10)
        
        if history:
            for interaction in history:
                st.markdown(f"**{interaction.get('agent', 'Unknown')}** - {interaction.get('timestamp', '')}")
                st.markdown(f"**Q:** {interaction.get('question', '')}")
                st.markdown(f"**A:** {interaction.get('response', '')}")
                st.divider()
        else:
            st.info("No interaction history available")
    except Exception as e:
        st.warning(f"Unable to load history: {str(e)}")

# Footer
st.divider()
st.caption("Tip: Be specific in your questions for better results")
st.caption("Powered by Snowflake Cortex Agents with mistral-large model")
