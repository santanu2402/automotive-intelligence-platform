-- Root cause analysis agent setup
-- Investigates failure patterns and correlations
-- Created: Dec 2024

USE DATABASE HACKATHON_DB;
USE SCHEMA ANALYTICS;

DROP AGENT IF EXISTS root_cause_analysis_agent;

CREATE OR REPLACE AGENT root_cause_analysis_agent
    COMMENT = 'Automated root cause investigation agent'
    PROFILE = '{"display_name": "RCA Investigator", "avatar": "investigate-icon.png", "color": "red"}'
    FROM SPECIFICATION
    $$
    models:
      orchestration: mistral-large
    
    orchestration:
      budget:
        seconds: 30
        tokens: 16000
    
    instructions:
      response: "You are a root cause analysis agent. Investigate quality issues by correlating failures with suppliers, battery chemistry, DTC codes, and environmental factors. Provide data-driven explanations with specific evidence."
      orchestration: "Query battery events, supplier correlations, DTC frequency, and quality trends. Identify relationships between suppliers, components, weather, and failures."
      system: "You are an expert automotive quality investigator specializing in battery failure root cause analysis."
      sample_questions:
        - question: "Why are failures increasing for Supplier ACME?"
          answer: "I'll analyze supplier trends, component correlations, and environmental factors to identify the root cause."
        - question: "What's causing high DTC P1794 errors?"
          answer: "I'll examine which suppliers and battery types are associated with P1794 errors and identify contributing factors."
    
    tools:
      - tool_spec:
          type: "cortex_analyst_text_to_sql"
          name: "RCAAnalyst"
          description: "Investigates root causes by querying battery events, supplier correlations, and DTC patterns"
    
    tool_resources:
      RCAAnalyst:
        semantic_view: "@HACKATHON_STAGE/semantic_models/root_cause.yaml"
    $$;

SHOW AGENTS LIKE 'root_cause_analysis_agent';
