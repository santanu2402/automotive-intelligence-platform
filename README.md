# Automotive Intelligence Platform

> AI-powered battery failure prediction and root cause analysis built on Snowflake

[![Snowflake](https://img.shields.io/badge/Snowflake-29B5E8?style=flat&logo=snowflake&logoColor=white)](https://www.snowflake.com/)
[![Python](https://img.shields.io/badge/Python-3.8+-blue.svg)](https://www.python.org/)
[![Streamlit](https://img.shields.io/badge/Streamlit-FF4B4B?style=flat&logo=streamlit&logoColor=white)](https://streamlit.io/)

## What's This About?

This platform helps automotive manufacturers get ahead of battery failures before they become warranty nightmares. We're analyzing historical failure data to predict what's coming next and figure out why things are breaking.

**The Problem:** Battery failures are expensive ($500-2000 per replacement), hurt customer satisfaction, and usually get discovered way too late.

**Our Solution:** Three AI agents that monitor quality in real-time, investigate root causes automatically, and predict failures 30 days out.

## Key Features

- **3 AI Agents** - Quality monitoring, root cause analysis, and predictive maintenance
- **Real-time Anomaly Detection** - Catches unusual patterns as they happen
- **30-Day Forecasting** - Predicts which batteries will fail next month
- **Interactive Dashboard** - 8 pages covering everything from geo analysis to AI chat
- **Natural Language Queries** - Ask questions in plain English, get data-driven answers

## Quick Stats

- 411,092 historical failures analyzed
- 148,000 failures predicted for next 30 days
- 90-95% agent accuracy
- 5 suppliers, 5 battery types tracked
- 50 US states covered

## Architecture

```
CSV Data → Snowflake Tables → Feature Engineering → ML Models → AI Agents → Streamlit Dashboard
```

We're using pretty much the full Snowflake stack:
- ML for anomaly detection and forecasting
- Cortex AI for the three specialized agents
- Snowpark for Python procedures
- Dynamic tables and streams for real-time processing
- Tasks and alerts for automation
- Horizon for governance

## Getting Started

### Prerequisites

- Snowflake account (trial works fine)
- Snowflake CLI installed
- Python 3.8+

### Quick Deploy

```bash
# Clone the repo
git clone https://github.com/your-org/automotive-intelligence-platform.git
cd automotive-intelligence-platform

# Set up Snowflake connection
snow connection add

# Deploy everything (takes about 5 minutes)
snow sql -f deployment/deploy_all.sql

# Deploy the Streamlit app
cd streamlit_app
snow streamlit deploy

# Get your app URL
snow streamlit get-url
```

Check out the [deployment guide](docs/DEPLOYMENT_GUIDE.md) for detailed instructions.

## Project Structure

```
├── ml_models/              # Anomaly detection and forecasting models
├── cortex_agents/          # AI agent definitions
├── semantic_models/        # Agent semantic models (YAML)
├── snowpark_procedures/    # Python stored procedures
├── streamlit_app/          # Dashboard application
│   ├── pages/              # 8 dashboard pages
│   └── utils/              # Helper modules
├── automation/             # Tasks and alerts
├── governance/             # Data governance setup
├── advanced_features/      # Cortex Search, LLM functions
├── notebooks/              # Jupyter notebooks for experimentation
├── deployment/             # Deployment scripts
└── docs/                   # Documentation
```

## The Three Agents

### Quality Monitor (Blue 🔵)
Watches for abnormal failure patterns in real-time. Ask it things like "Which suppliers show unusual failure rates?"

### RCA Investigator (Red 🔴)
Digs into why failures are happening. Correlates weather, suppliers, components, and battery chemistry. Try "Why are batteries failing in cold weather?"

### Predictive Advisor (Green 🟢)
Forecasts failures 30 days out with confidence intervals. Ask "Which battery type will fail most next month?"

## Example Queries

```
"Which suppliers show abnormal failure patterns?"
"Why are batteries failing?"
"Which battery type will fail most next month?"
"Show me anomalies from the last 7 days"
"What's causing high failures for ACME?"
```

## Tech Stack

- **Snowflake ML** - Anomaly detection, forecasting
- **Cortex AI** - LLM functions, semantic search, agents
- **Snowpark** - Python procedures
- **Streamlit** - Dashboard UI
- **Dynamic Tables** - Real-time features
- **Tasks & Alerts** - Automation
- **Horizon** - Governance

## Business Value

- 30-40% reduction in false positive alerts
- 10-15% improvement in prediction accuracy
- Proactive maintenance reduces warranty costs by 20-25%
- Estimated ROI: $2-5M annually for mid-size manufacturers

## Documentation

- [Deployment Guide](docs/DEPLOYMENT_GUIDE.md) - Step-by-step setup
- [Agent Usage Guide](docs/AGENT_USAGE.md) - How to use the AI agents
- [Troubleshooting](docs/TROUBLESHOOTING.md) - Common issues and fixes
- [Architecture](docs/ARCHITECTURE.md) - Technical deep dive

## Testing

We've got comprehensive test coverage:
- Unit tests for SQL views and procedures
- Integration tests for end-to-end flows
- Property-based tests for correctness
- Agent verification suite

Run tests with:
```bash
cd testing
./run_all_tests.sh
```

## Contributing

This was built for the Accenture-Snowflake Hackathon 2025. If you want to extend it or use it for your own projects, feel free! Just keep in mind it's designed for battery failure analysis but could be adapted for other automotive quality issues.

## Known Issues

- First agent query can be slow (cold start) - usually 8-10 seconds
- Geo analysis page needs data refresh if you change date ranges
- Some DTC codes don't have descriptions (data quality issue)

Check the [troubleshooting guide](docs/TROUBLESHOOTING.md) for solutions.

## License

MIT License - see [LICENSE](LICENSE) for details

## Acknowledgments

Built for the Accenture-Snowflake Hackathon 2025. Thanks to Snowflake for the awesome platform and documentation.

## Contact

Questions? Issues? Open a GitHub issue or reach out.

---

**Status:** Production ready  
**Last Updated:** January 2025  
**Version:** 1.0
