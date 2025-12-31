# AI Agent Usage Guide

How to get the most out of the three AI agents.

## The Three Agents

### Quality Monitor (Blue 🔵)
Watches for unusual failure patterns in real-time. Best for "what's happening right now" questions.

### RCA Investigator (Red 🔴)
Digs into why failures are occurring. Correlates suppliers, weather, components, and battery chemistry.

### Predictive Advisor (Green 🟢)
Forecasts failures 30 days out. Best for "what's coming" and "what should we do" questions.

## Quick Start

1. Open the Streamlit dashboard
2. Navigate to "AI Chat" page
3. Select an agent from the dropdown
4. Type your question
5. Hit Enter or click "Send"

Response time: Usually 3-8 seconds (first query might take 10 seconds)

## Example Questions

### Quality Monitor

**Good questions:**
- "Which suppliers show abnormal failure patterns?"
- "Show me anomalies from the last 7 days"
- "Are there any critical quality issues?"
- "Which battery types have unusual failure rates?"

**What you'll get:**
- Specific supplier names
- Anomaly counts
- Severity levels (CRITICAL, HIGH, MEDIUM, LOW)
- Time ranges

**Sample response:**
```
Based on recent anomaly detection, 123 Battery Manufacturers shows 
9 abnormal failure patterns, and ACME shows 5 anomalies. Most are 
classified as MEDIUM severity with 2 CRITICAL cases requiring 
immediate attention.
```

### RCA Investigator

**Good questions:**
- "Why are batteries failing?"
- "What's causing high failures for ACME?"
- "Why are failures higher in cold weather?"
- "Which components are failing most?"

**What you'll get:**
- Root cause analysis
- Correlation with weather/suppliers/components
- Specific failure counts
- Environmental factors

**Sample response:**
```
Analysis of 411,092 battery failures shows strong correlation with 
cold weather conditions. Failures occurred at temperatures between 
21.5°F and 29.1°F across 5 suppliers. Lead Acid batteries show 
highest failure rates in these conditions.
```

### Predictive Advisor

**Good questions:**
- "Which battery type will fail most next month?"
- "Which supplier needs proactive inspection?"
- "What's the forecast for Lead Acid batteries?"
- "Show me high-risk predictions"

**What you'll get:**
- 30-day predictions
- Confidence intervals
- Risk rankings
- Recommended actions

**Sample response:**
```
30-day forecast predicts Lead Acid batteries will have 43,500 failures 
(confidence: 39,200-47,800), followed by Cobalt Dioxide at 41,084 
failures. Recommend proactive inspection for 123 Battery Manufacturers 
and ACME within next 2 weeks.
```

## Tips for Better Results

### Be Specific
❌ "Tell me about failures"
✅ "Which suppliers show abnormal failure patterns?"

### Use Natural Language
You don't need to be formal. These work fine:
- "What's going on with ACME?"
- "Show me the bad stuff from last week"
- "Which batteries are gonna fail next month?"

### Ask Follow-Up Questions
The agents maintain context, so you can drill down:
1. "Which suppliers show abnormal patterns?"
2. "Why is ACME having issues?"
3. "What should we do about it?"

### Know What Each Agent Does Best

| Question Type | Best Agent |
|--------------|------------|
| Current anomalies | Quality Monitor |
| Why failures happen | RCA Investigator |
| Future predictions | Predictive Advisor |
| Supplier performance | Quality Monitor |
| Weather correlation | RCA Investigator |
| Risk assessment | Predictive Advisor |

## Common Patterns

### Investigating a Supplier Issue

```
1. Quality Monitor: "Show me anomalies for ACME"
2. RCA Investigator: "Why is ACME having failures?"
3. Predictive Advisor: "What's the forecast for ACME?"
```

### Weekly Quality Review

```
1. Quality Monitor: "Show me anomalies from last 7 days"
2. Quality Monitor: "Which suppliers need attention?"
3. Predictive Advisor: "What should we watch next week?"
```

### Root Cause Analysis

```
1. RCA Investigator: "Why are failures increasing?"
2. RCA Investigator: "Is weather a factor?"
3. RCA Investigator: "Which components are failing?"
```

## Response Quality

### Good Responses Include:
- ✅ Specific names (suppliers, battery types)
- ✅ Exact numbers
- ✅ Time ranges
- ✅ Severity levels
- ✅ Actionable recommendations

### If You Get Generic Responses:
- Try rephrasing the question
- Be more specific
- Check that data exists for your query
- Try a different agent

## Advanced Usage

### Using SQL Context

You can reference specific data:
- "Analyze failures where temperature < 30°F"
- "Show me anomalies for supplier_id = 1"
- "What's happening in California?"

### Combining Insights

Use multiple agents for comprehensive analysis:
1. Quality Monitor identifies the problem
2. RCA Investigator explains why
3. Predictive Advisor forecasts impact

### Exporting Results

Responses are logged to `AGENT_RESPONSE_LOG` table:

```sql
SELECT * FROM HACKATHON_DB.ANALYTICS.AGENT_RESPONSE_LOG
ORDER BY created_at DESC
LIMIT 10;
```

## Troubleshooting

### Slow Responses
- First query is always slower (cold start)
- Subsequent queries: 3-8 seconds
- If >15 seconds, check warehouse is running

### Generic Answers
- Agent might not have enough data
- Try being more specific
- Check data exists: `SELECT COUNT(*) FROM ANOMALY_ALERTS_LOG;`

### Error Messages
- "Timeout" - Query took too long, try simpler question
- "No data" - Check date ranges and filters
- "Permission denied" - Verify role has access to procedures

### Agent Not Responding
- Refresh the page
- Check warehouse is running
- Verify procedures exist: `SHOW PROCEDURES LIKE 'sp_query_%';`

## Best Practices

1. **Start Broad, Then Narrow**
   - First: "Show me anomalies"
   - Then: "Why is ACME having issues?"

2. **Use the Right Agent**
   - Don't ask Quality Monitor for predictions
   - Don't ask Predictive Advisor about current anomalies

3. **Check the Data**
   - Agents can only work with available data
   - Verify data freshness before asking

4. **Save Good Questions**
   - Build a library of useful queries
   - Share with your team

5. **Review Logs**
   - Check `AGENT_RESPONSE_LOG` for patterns
   - Learn what questions work best

## Example Workflow

**Monday Morning Quality Review:**

```
1. Quality Monitor: "Show me anomalies from last 7 days"
   → Identifies 14 anomalies across 2 suppliers

2. RCA Investigator: "Why are these failures happening?"
   → Cold weather correlation identified

3. Predictive Advisor: "Which suppliers need attention this week?"
   → ACME and 123 Battery flagged as high risk

4. Action: Schedule proactive inspections
```

## Integration with Dashboard

The AI Chat page integrates with other dashboard pages:
- Anomaly Alerts page shows what Quality Monitor references
- Geo Analysis shows geographic patterns RCA Investigator mentions
- Forecasting page displays Predictive Advisor's predictions

## API Access

You can call agents programmatically:

```sql
-- Quality Monitor
CALL HACKATHON_DB.PROCEDURES.sp_query_quality_agent(
    'Which suppliers show abnormal failure patterns?'
);

-- RCA Investigator
CALL HACKATHON_DB.PROCEDURES.sp_query_rca_agent(
    'Why are batteries failing?'
);

-- Predictive Advisor
CALL HACKATHON_DB.PROCEDURES.sp_query_predictive_agent(
    'Which battery type will fail most next month?'
);
```

## Getting Help

- Check the [Troubleshooting Guide](TROUBLESHOOTING.md)
- Review [Architecture docs](ARCHITECTURE.md)
- Open an issue on GitHub

---

**Pro Tip:** The agents learn from the data. As you add more historical data, responses get better and more specific.
