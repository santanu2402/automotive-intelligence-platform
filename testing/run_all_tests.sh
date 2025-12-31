#!/bin/bash

# ============================================
# Automotive Intelligence Platform
# Test Suite Runner
# ============================================

set -e  # Exit on error

echo "=========================================="
echo "Running Automotive Intelligence Platform Tests"
echo "=========================================="
echo ""

# Check Snowflake connection
echo "Checking Snowflake connection..."
snow connection test || {
    echo "ERROR: Snowflake connection failed"
    echo "Run: snow connection add"
    exit 1
}
echo "✓ Connection OK"
echo ""

# Run unit tests
echo "=========================================="
echo "Running Unit Tests"
echo "=========================================="
cd unit_tests
./run_view_tests.sh
./run_procedure_tests.sh
cd ..
echo "✓ Unit tests passed"
echo ""

# Run integration tests
echo "=========================================="
echo "Running Integration Tests"
echo "=========================================="
cd integration_tests
./run_integration_tests.sh
cd ..
echo "✓ Integration tests passed"
echo ""

# Run property-based tests
echo "=========================================="
echo "Running Property-Based Tests"
echo "=========================================="
cd property_tests
./run_property_tests.sh
cd ..
echo "✓ Property tests passed"
echo ""

# Run agent verification
echo "=========================================="
echo "Running Agent Verification"
echo "=========================================="
./run_agent_verification.sh
echo "✓ Agent verification passed"
echo ""

echo "=========================================="
echo "All Tests Passed! ✓"
echo "=========================================="
