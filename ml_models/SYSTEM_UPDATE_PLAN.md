# System Update Plan - Use Enhanced Feature Tables

## Current State Analysis

### ❌ Components Using OLD Tables

1. **Streamlit App** (`streamlit_app/pages/backend/data_access.py`)
   - Uses: `DAILY_FEATURES` (old)
   - Should use: `DAILY_FEATURES_ENHANCED` (new)

2. **ML Anomaly Detection Model** (`ml_models/create_anomaly_detection_model.sql`)
   - Uses: `DAILY_FEATURES` (old)
   - Should use: `DAILY_FEATURES_ENHANCED` (new)

3. **ML Forecast Model** (`ml_models/create_forecast_model.sql`)
   - Uses: `WEEKLY_FEATURES` (old)
   - Should use: `WEEKLY_FEATURES_ENHANCED` (new)

4. **DTC Severity Classification** (`ml_models/dtc_severity_classification.sql`)
   - Uses: `DAILY_FEATURES` (old)
   - Should use: `DAILY_FEATURES_ENHANCED` (new)

5. **Cortex Agents** (`cortex_agents/create_quality_monitoring_agent.sql`)
   - Uses: `DAILY_FEATURES` (old)
   - Should use: `DAILY_FEATURES_ENHANCED` (new)

6. **Anomaly Detection Logic** (`ml_models/create_anomaly_detection_logic.sql`)
   - Uses: `DAILY_FEATURES` (old)
   - Should use: `DAILY_FEATURES_ENHANCED` (new)

### ✅ Components Already Using NEW Tables

1. **Enhanced Procedures** - Already using enhanced tables
2. **Validation Scripts** - Comparing both versions
3. **Optimization Scripts** - Creating enhanced tables

## Update Strategy

### Option 1: Gradual Migration (Recommended)

Keep both old and new tables, update components one by one, validate each.

**Pros:**
- Safe, can rollback easily
- Test each component individually
- No downtime

**Cons:**
- Temporary duplication
- Need to track which components updated

### Option 2: Direct Replacement

Replace old tables with enhanced versions immediately.

**Pros:**
- Clean, no duplication
- All components use new tables immediately

**Cons:**
- Riskier
- Need to update all components at once
- Potential downtime

## Recommended Approach: Gradual Migration

### Phase 1: Update Streamlit App ✅
- Update `data_access.py` to use enhanced tables
- Test all dashboards
- Validate data display

### Phase 2: Update ML Models ✅
- Create v2 versions of ML models using enhanced tables
- Compare performance
- Keep old models as backup

### Phase 3: Update Cortex Agents ✅
- Update agent queries to use enhanced tables
- Test agent responses
- Validate accuracy

### Phase 4: Production Cutover ✅
- Once all components validated
- Replace old tables with enhanced versions
- Update scheduled tasks

## Implementation Files Created

1. `ml_models/update_streamlit_app.py` - Update Streamlit data access
2. `ml_models/update_ml_models.sql` - Create v2 ML models
3. `ml_models/update_cortex_agents.sql` - Update agent queries
4. `ml_models/production_cutover.sql` - Final replacement script
5. `ml_models/SYSTEM_UPDATE_COMPLETE.md` - Final status report

## Timeline

- Phase 1 (Streamlit): 15 minutes
- Phase 2 (ML Models): 30 minutes
- Phase 3 (Agents): 15 minutes
- Phase 4 (Cutover): 10 minutes
- **Total: ~70 minutes**

## Rollback Plan

If issues arise:

```sql
-- Revert Streamlit (change data_access.py back)
-- Revert ML models (use old model names)
-- Revert agents (use old queries)
-- Keep enhanced tables for future use
```

## Success Criteria

- [ ] Streamlit app displays data correctly
- [ ] ML models show improved accuracy
- [ ] Agents provide accurate responses
- [ ] No errors in logs
- [ ] Performance acceptable
- [ ] All tests passing
