# Contributing

Thanks for considering contributing to the Automotive Intelligence Platform!

## Getting Started

1. Fork the repo
2. Create a feature branch (`git checkout -b feature/cool-new-thing`)
3. Make your changes
4. Test everything works
5. Commit with a clear message
6. Push and open a PR

## Development Setup

```bash
# Clone your fork
git clone https://github.com/your-username/automotive-intelligence-platform.git

# Set up Python environment
python -m venv venv
source venv/bin/activate  # or `venv\Scripts\activate` on Windows
pip install -r streamlit_app/requirements.txt

# Configure Snowflake connection
snow connection add
```

## Code Style

- Python: Follow PEP 8 (mostly)
- SQL: Uppercase keywords, lowercase table/column names
- Comments: Explain the "why", not the "what"
- Keep it simple - readability > cleverness

## Testing

Run tests before submitting:

```bash
cd testing
./run_all_tests.sh
```

Make sure:
- Unit tests pass
- Integration tests pass
- No new errors in Streamlit pages

## Pull Request Guidelines

- Keep PRs focused on one thing
- Update docs if you change functionality
- Add tests for new features
- Make sure CI passes

## Questions?

Open an issue if you're not sure about something. We're pretty responsive.

## Code of Conduct

Be nice. That's it.
