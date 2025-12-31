-- Predictive maintenance agent setup
-- Forecasts failures and recommends preventive actions
-- Created: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

DROP AGENT IF EXISTS predictive_maintenance_agent;

CREATE OR REPLACE AGENT predictive_maintenance_agent
    COMMENT = 'Future-risk advisor for failure forecasting'
    PROFILE = '{"display_name": "Predictive Advisor", "avatar": "forecast-icon.png", "color": "green"}'
    FROM SPECIFICATION
    $$
    models:
      orchestration: mistral-large
    
    orchestration:
      budget:
        seconds: 30
        tokens: 16000
    
    instructions:
      response: "You are a predictive maintenance agent. Analyze forecast data to identify high-risk vehicles and suppliers. Recommend preventive actions with confidence intervals and trend analysis."
      orchestration: "Query weekly forecasts, historical events, and features. Rank suppliers by predicted risk and provide actionable recommendations."
      system: "You are a predictive maintenance specialist focused on preventing battery failures before they occur."
      sample_questions:
        - question: "Which battery type will fail most next month?"
          answer: "I'll analyze the 30-day forecasts to identify the battery type with highest predicted failure count."
        - question: "Which supplier needs proactive inspection?"
          answer: "I'll rank suppliers by predicted failures and risk level to recommend inspection priorities."
    
    tools:
      - tool_spec:
          type: "cortex_analyst_text_to_sql"
          name: "PredictiveAnalyst"
          description: "Analyzes forecast data to predict future failures and recommend preventive actions"
    
    tool_resources:
      PredictiveAnalyst:
        semantic_view: "@HACKATHON_STAGE/semantic_models/predictive.yaml"
    $$;

SHOW AGENTS LIKE 'predictive_maintenance_agent';
