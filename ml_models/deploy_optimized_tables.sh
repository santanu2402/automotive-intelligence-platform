#!/bin/bash
# ============================================================================
# Deploy Optimized Feature Tables to Snowflake
# ============================================================================

set -e  # Exit on error

echo "=========================================="
echo "ML Feature Table Optimization Deployment"
echo "=========================================="
echo ""

# Check if Snowflake CLI is available
if ! command -v snow &> /dev/null; then
    echo "❌ Error: Snowflake CLI (snow) not found"
    echo "Please install: pip install snowflake-cli-labs"
    exit 1
fi

echo "✅ Snowflake CLI found"
echo ""

# Check connection
echo "Testing Snowflake connection..."
if ! snow connection test &> /dev/null; then
    echo "❌ Error: Cannot connect to Snowflake"
    echo "Please configure connection: snow connection add"
    exit 1
fi

echo "✅ Snowflake connection successful"
echo ""

# Phase 1: Create Enhanced Tables
echo "=========================================="
echo "Phase 1: Creating Enhanced Feature Tables"
echo "=========================================="
echo ""

echo "Executing optimized_feature_tables.sql..."
snow sql -f ml_models/optimized_feature_tables.sql

if [ $? -eq 0 ]; then
    echo "✅ Enhanced tables created successfully"
else
    echo "❌ Error creating enhanced tables"
    exit 1
fi

echo ""
echo "=========================================="
echo "Phase 1 Complete!"
echo "=========================================="
echo ""
echo "Next steps:"
echo "1. Review the created tables in Snowflake"
echo "2. Run validation queries"
echo "3. Deploy Snowpark procedures (Phase 2)"
echo ""
