# Quick Start

Get up and running in 5 minutes.

## Prerequisites

- Snowflake account
- Snowflake CLI: `pip install snowflake-cli-labs`
- Python 3.8+

## 5-Minute Setup

```bash
# 1. Clone
git clone https://github.com/your-org/automotive-intelligence-platform.git
cd automotive-intelligence-platform

# 2. Configure Snowflake
snow connection add

# 3. Deploy
snow sql -f deployment/deploy_all.sql

# 4. Deploy Streamlit
cd streamlit_app
snow streamlit deploy

# 5. Get URL
snow streamlit get-url
```

Open the URL and you're done!

## What You Get

- 3 AI agents for quality monitoring, root cause analysis, and predictions
- 8-page interactive dashboard
- Real-time anomaly detection
- 30-day failure forecasting
- Natural language queries

## First Steps

1. **Load Your Data**
   - You'll need battery failure data (CSV format)
   - See [DEPLOYMENT_GUIDE.md](docs/DEPLOYMENT_GUIDE.md) for schema

2. **Test the Agents**
   - Go to AI Chat page
   - Try: "Which suppliers show abnormal failure patterns?"

3. **Explore the Dashboard**
   - Overview: Executive KPIs
   - Geo Analysis: State-level heatmaps
   - Forecasting: 30-day predictions
   - And 5 more pages...

## Need Help?

- [Deployment Guide](docs/DEPLOYMENT_GUIDE.md) - Detailed setup
- [Agent Usage](docs/AGENT_USAGE.md) - How to use AI agents
- [Troubleshooting](docs/TROUBLESHOOTING.md) - Common issues
- [Architecture](docs/ARCHITECTURE.md) - How it works

## Example Queries

Try these with the AI agents:

**Quality Monitor:**
- "Which suppliers show abnormal failure patterns?"
- "Show me anomalies from the last 7 days"

**RCA Investigator:**
- "Why are batteries failing?"
- "What's causing high failures for ACME?"

**Predictive Advisor:**
- "Which battery type will fail most next month?"
- "Which supplier needs proactive inspection?"

## What's Next?

1. Load your data
2. Test all dashboard pages
3. Try the AI agents
4. Set up automation (tasks & alerts)
5. Customize for your needs

---

**Questions?** Check the [docs](docs/) or open an issue.
