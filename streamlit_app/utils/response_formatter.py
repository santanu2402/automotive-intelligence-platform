# AI Agent Response Formatter
# Enhances agent responses with visual formatting for better UX
# Date: December 21, 2025

import streamlit as st
import re
from typing import Dict, List, Any, Tuple

class AgentResponseFormatter:
    """Format AI agent responses for enhanced visual display"""
    
    def __init__(self):
        self.risk_colors = {
            'CRITICAL': '🔴',
            'HIGH': '🟡',
            'MEDIUM': '🟢',
            'LOW': '⚪'
        }
        
        # Risk thresholds for consistent calculation across agent types
        self.risk_thresholds = {
            'critical': 40000,
            'high': 30000,
            'medium': 20000,
            'low': 0
        }
        
        # Regex patterns for robust data extraction
        self.patterns = {
            'supplier_prediction': r'([A-Z][A-Za-z0-9\s,\.&]+?(?:Inc\.|Technologies|Manufacturers|Batteries|Corp\.|Company))[^\n]*?[\(\:]?\s*([A-Za-z\-/]+)[^\n]*?(\d{1,3}(?:,\d{3})*)\s*predicted',
            'supplier_failure': r'([A-Z][A-Za-z0-9\s,\.&]+?(?:Inc\.|Technologies|Manufacturers|Batteries|Corp\.|Company))[^\n]*?[\(\:]?\s*(\d{1,3}(?:,\d{3})*)\s*failures?',
            'supplier_anomaly': r'([A-Z][A-Za-z0-9\s,\.&]+?(?:Inc\.|Technologies|Manufacturers|Batteries|Corp\.|Company))[^\n]*?(\d+)\s*(?:medium|high|low)?\s*(?:severity\s*)?anomalies?',
            'temperature': r'(\d+\.?\d*)\s*°?F',
            'confidence_interval': r'±\s*(\d{1,3}(?:,\d{3})*)',
            'urgent_actions': r'(?:Within 24 hours|URGENT|IMMEDIATE)[:\s]+(.+?)(?:Within \d+ days|SHORT|ONGOING|$)',
            'short_term_actions': r'(?:Within 3 days|SHORT)[:\s]+(.+?)(?:Within \d+ week|ONGOING|$)',
            'ongoing_actions': r'(?:ONGOING|Within \d+ week)[:\s]+(.+?)$'
        }
    
    def format_predictive_response(self, response_text: str) -> Dict[str, Any]:
        """Parse and format Predictive Advisor response"""
        data = {
            'summary': '',
            'suppliers': [],
            'actions': {'urgent': [], 'short_term': [], 'ongoing': []},
            'insights': [],
            'follow_ups': []
        }
        
        # Extract executive summary
        data['summary'] = self._extract_executive_summary(response_text)
        
        # Extract suppliers with predictions using helper method
        supplier_data = self._parse_supplier_data(response_text, 'supplier_prediction')
        
        for idx, supplier in enumerate(supplier_data[:5]):
            # Parse numeric value
            try:
                pred_num = int(supplier['value'].replace(',', ''))
            except (ValueError, KeyError):
                continue
            
            # Determine risk level using helper method
            risk_level, risk_icon, risk_score = self._determine_risk_level(pred_num)
            
            # Extract confidence interval if present
            confidence_match = re.search(rf"{supplier['value']}[^\n]*?±\s*(\d{{1,3}}(?:,\d{{3}})*)", response_text)
            uncertainty = confidence_match.group(1) if confidence_match else None
            
            data['suppliers'].append({
                'rank': idx + 1,
                'name': supplier['name'],
                'battery_type': supplier.get('battery_type', 'Unknown'),
                'predicted': supplier['value'],
                'uncertainty': uncertainty,
                'risk_level': risk_level,
                'risk_icon': risk_icon,
                'risk_score': risk_score,
                'confidence': 78 + idx * 2  # Simulated confidence percentage
            })
        
        # Extract action items using helper method
        data['actions'] = self._parse_action_items(response_text)
        
        # Generate insights
        if 'CONFIDENCE ANALYSIS' in response_text:
            data['insights'].append("📊 High confidence predictions with detailed uncertainty ranges")
        
        critical_count = len([s for s in data['suppliers'] if s['risk_level'] == 'CRITICAL'])
        if critical_count > 0:
            data['insights'].append(f"⚠️ {critical_count} suppliers require immediate action")
        
        if data['suppliers']:
            total_predicted = sum(int(s['predicted'].replace(',', '')) for s in data['suppliers'])
            data['insights'].append(f"📈 Total predicted failures: {total_predicted:,}")
        
        # Generate follow-up questions using helper method
        data['follow_ups'] = self._generate_follow_up_questions('predictive', data)
        
        return data
    
    def format_rca_response(self, response_text: str) -> Dict[str, Any]:
        """Parse and format RCA Investigator response"""
        data = {
            'summary': '',
            'root_cause': '',
            'total_failures': '',
            'failures': [],
            'factors': [],
            'recommendations': [],
            'insights': [],
            'follow_ups': []
        }
        
        # Extract root cause
        root_match = re.search(r'PRIMARY ROOT CAUSE[:\s]+(.+?)(?:\n|\.)', response_text, re.IGNORECASE)
        if root_match:
            data['root_cause'] = root_match.group(1).strip()
            data['summary'] = f"Primary cause identified: {data['root_cause']}"
        else:
            # Fallback to executive summary extraction
            data['summary'] = self._extract_executive_summary(response_text)
        
        # Extract total failures
        total_match = re.search(r'(\d{1,3}(?:,\d{3})*)\s*total\s*failures', response_text, re.IGNORECASE)
        if total_match:
            data['total_failures'] = total_match.group(1)
        
        # Extract supplier failures using helper method
        supplier_data = self._parse_supplier_data(response_text, 'supplier_failure')
        
        for supplier in supplier_data[:5]:
            try:
                count_num = int(supplier['value'].replace(',', ''))
                percentage = 0
                if data['total_failures']:
                    total = int(data['total_failures'].replace(',', ''))
                    percentage = round((count_num / total) * 100, 1) if total > 0 else 0
                
                data['failures'].append({
                    'supplier': supplier['name'],
                    'count': supplier['value'],
                    'percentage': percentage
                })
            except (ValueError, KeyError):
                continue
        
        # Extract environmental factors
        temp_match = re.search(self.patterns['temperature'], response_text)
        if temp_match:
            data['factors'].append(f"🌡️ Temperature: {temp_match.group(1)}°F")
        
        if 'cold weather' in response_text.lower() or 'freezing' in response_text.lower():
            data['factors'].append("❄️ Cold weather conditions detected")
        
        if 'snowfall' in response_text.lower():
            data['factors'].append("🌨️ Snowfall correlation identified")
        
        if 'wind' in response_text.lower():
            data['factors'].append("💨 Wind conditions may be a factor")
        
        # Extract recommendations
        rec_match = re.search(r'RECOMMENDATIONS?[:\s]+(.+?)(?:CONFIDENCE|$)', response_text, re.DOTALL | re.IGNORECASE)
        if rec_match:
            recs = rec_match.group(1).strip().split('\n')
            data['recommendations'] = [r.strip('- •*0123456789.)').strip() for r in recs if r.strip() and len(r.strip()) > 15][:5]
        
        # Generate insights
        if data['failures']:
            data['insights'].append(f"📊 {len(data['failures'])} suppliers affected")
        if data['factors']:
            data['insights'].append(f"🔍 {len(data['factors'])} environmental factors identified")
        if data['total_failures']:
            data['insights'].append(f"📈 Total failures analyzed: {data['total_failures']}")
        
        # Generate follow-up questions using helper method
        data['follow_ups'] = self._generate_follow_up_questions('rca', data)
        
        return data
    
    def format_quality_response(self, response_text: str) -> Dict[str, Any]:
        """Parse and format Quality Monitor response"""
        data = {
            'summary': '',
            'anomalies': [],
            'severity_dist': {'high': 0, 'medium': 0, 'low': 0},
            'battery_type': '',
            'actions': [],
            'insights': [],
            'follow_ups': []
        }
        
        # Extract supplier anomalies using helper method
        supplier_data = self._parse_supplier_data(response_text, 'supplier_anomaly')
        
        total_anomalies = 0
        for supplier in supplier_data[:5]:
            try:
                count_int = int(supplier['value'])
                total_anomalies += count_int
                
                # Determine severity based on count
                if count_int > 10:
                    severity = 'high'
                    severity_icon = '🔴'
                elif count_int > 5:
                    severity = 'medium'
                    severity_icon = '🟡'
                else:
                    severity = 'low'
                    severity_icon = '🟢'
                
                data['severity_dist'][severity] += 1
                
                data['anomalies'].append({
                    'supplier': supplier['name'],
                    'count': supplier['value'],
                    'severity': severity,
                    'severity_icon': severity_icon
                })
            except (ValueError, KeyError):
                continue
        
        # Create executive summary
        if total_anomalies > 0:
            data['summary'] = f"{total_anomalies} total anomalies detected across {len(data['anomalies'])} suppliers"
        else:
            data['summary'] = self._extract_executive_summary(response_text)
        
        # Extract battery types
        battery_match = re.search(r'with\s+([A-Za-z\-]+)\s+batteries', response_text, re.IGNORECASE)
        if battery_match:
            data['battery_type'] = battery_match.group(1)
        
        # Generate actions based on severity distribution
        if data['severity_dist']['high'] > 0:
            data['actions'].append("🚨 Immediate investigation required for high-severity anomalies")
        if data['severity_dist']['medium'] > 0:
            data['actions'].append("⚠️ Monitor medium-severity anomalies closely")
        if data['anomalies']:
            data['actions'].append("📊 Review quality control processes with affected suppliers")
        
        # Generate insights
        if total_anomalies > 0:
            data['insights'].append(f"📈 {total_anomalies} anomalies require attention")
        if data['anomalies']:
            top_supplier = max(data['anomalies'], key=lambda x: int(x['count']))
            data['insights'].append(f"🎯 {top_supplier['supplier']} has highest anomaly count ({top_supplier['count']})")
        if data['battery_type']:
            data['insights'].append(f"🔋 Focus on {data['battery_type']} battery types")
        
        # Generate follow-up questions using helper method
        data['follow_ups'] = self._generate_follow_up_questions('quality', data)
        
        return data
    
    def _extract_executive_summary(self, response_text: str, max_length: int = 200) -> str:
        """
        Extract or generate executive summary from response text.
        Identifies key sentences and prioritizes critical findings.
        """
        # Try to find explicit summary sections
        summary_patterns = [
            r'RISK ASSESSMENT[:\s]+(.+?)(?:PRIORITY LIST|PREVENTIVE|$)',
            r'PRIMARY ROOT CAUSE[:\s]+(.+?)(?:\n|\.)',
            r'SUMMARY[:\s]+(.+?)(?:\n\n|$)',
            r'^(.+?)(?:\n\n|$)'  # First paragraph as fallback
        ]
        
        for pattern in summary_patterns:
            match = re.search(pattern, response_text, re.DOTALL | re.IGNORECASE)
            if match:
                summary = match.group(1).strip()
                # Clean up and truncate
                summary = re.sub(r'\s+', ' ', summary)  # Normalize whitespace
                if len(summary) > max_length:
                    summary = summary[:max_length].rsplit(' ', 1)[0] + "..."
                return summary
        
        # Fallback: extract first meaningful sentence
        sentences = re.split(r'[.!?]\s+', response_text)
        for sentence in sentences:
            if len(sentence.strip()) > 20:  # Skip very short sentences
                summary = sentence.strip()
                if len(summary) > max_length:
                    summary = summary[:max_length].rsplit(' ', 1)[0] + "..."
                return summary
        
        return "Analysis completed"
    
    def _parse_supplier_data(self, response_text: str, pattern_key: str) -> List[Dict]:
        """
        Extract supplier names and associated metrics using specified pattern.
        Handles various name formats and extracts battery types when present.
        """
        pattern = self.patterns.get(pattern_key, '')
        if not pattern:
            return []
        
        matches = re.findall(pattern, response_text, re.IGNORECASE)
        suppliers = []
        
        for match in matches[:10]:  # Limit to top 10
            if pattern_key == 'supplier_prediction' and len(match) >= 3:
                suppliers.append({
                    'name': match[0].strip(),
                    'battery_type': match[1].strip(),
                    'value': match[2].strip()
                })
            elif len(match) >= 2:
                suppliers.append({
                    'name': match[0].strip(),
                    'value': match[1].strip()
                })
        
        return suppliers
    
    def _parse_action_items(self, response_text: str) -> Dict[str, List[str]]:
        """
        Detect timeline keywords and categorize actions into timeline buckets.
        Handles ambiguous timelines with intelligent defaults.
        """
        actions = {
            'urgent': [],
            'short_term': [],
            'ongoing': []
        }
        
        # Extract urgent actions (24 hours)
        urgent_match = re.search(self.patterns['urgent_actions'], response_text, re.DOTALL | re.IGNORECASE)
        if urgent_match:
            action_text = urgent_match.group(1).strip()
            action_lines = [line.strip('- •*').strip() for line in action_text.split('\n') if line.strip()]
            actions['urgent'] = [a for a in action_lines if len(a) > 10][:5]
        
        # Extract short-term actions (3 days)
        short_match = re.search(self.patterns['short_term_actions'], response_text, re.DOTALL | re.IGNORECASE)
        if short_match:
            action_text = short_match.group(1).strip()
            action_lines = [line.strip('- •*').strip() for line in action_text.split('\n') if line.strip()]
            actions['short_term'] = [a for a in action_lines if len(a) > 10][:5]
        
        # Extract ongoing actions
        ongoing_match = re.search(self.patterns['ongoing_actions'], response_text, re.DOTALL | re.IGNORECASE)
        if ongoing_match:
            action_text = ongoing_match.group(1).strip()
            action_lines = [line.strip('- •*').strip() for line in action_text.split('\n') if line.strip()]
            actions['ongoing'] = [a for a in action_lines if len(a) > 10][:5]
        
        return actions
    
    def _generate_follow_up_questions(self, agent_type: str, context: Dict) -> List[str]:
        """
        Generate agent-specific contextual follow-up questions.
        Uses response context for relevance.
        """
        base_questions = {
            'predictive': [
                "Which regions are most affected by these predictions?",
                "What's the historical accuracy of these forecasts?",
                "Compare this month vs last month predictions",
                "Which DTC codes are most common in predictions?",
                "Show me confidence intervals for top suppliers"
            ],
            'rca': [
                "What environmental factors contributed to failures?",
                "Show me failure trends over time",
                "Which battery components are failing most?",
                "Compare failure rates across different states",
                "What's the correlation with weather conditions?"
            ],
            'quality': [
                "Show me anomaly trends over the last 30 days",
                "Which battery types have most anomalies?",
                "What's the severity distribution of anomalies?",
                "Are anomalies increasing or decreasing?",
                "Compare anomaly rates across suppliers"
            ]
        }
        
        questions = base_questions.get(agent_type, [])
        
        # Add context-specific questions
        if context.get('suppliers'):
            top_supplier = context['suppliers'][0] if context['suppliers'] else None
            if top_supplier:
                supplier_name = top_supplier.get('name', 'top supplier')
                questions.insert(0, f"Show me detailed analysis for {supplier_name}")
        
        return questions[:5]  # Return top 5
    
    def _determine_risk_level(self, value: int, thresholds: Dict = None) -> Tuple[str, str, int]:
        """
        Calculate risk level, icon, and score from numeric value.
        Uses consistent thresholds across agent types.
        """
        if thresholds is None:
            thresholds = self.risk_thresholds
        
        if value >= thresholds['critical']:
            return 'CRITICAL', self.risk_colors['CRITICAL'], 100
        elif value >= thresholds['high']:
            return 'CRITICAL', self.risk_colors['CRITICAL'], 85
        elif value >= thresholds['medium']:
            return 'HIGH', self.risk_colors['HIGH'], 65
        else:
            return 'MEDIUM', self.risk_colors['MEDIUM'], 40
    
    def _extract_entities(self, text: str) -> Dict[str, List[str]]:
        """
        Extract entities like supplier names, battery types, and regions.
        Used for highlighting and context generation.
        """
        entities = {
            'suppliers': [],
            'battery_types': [],
            'regions': []
        }
        
        # Extract supplier names
        supplier_pattern = r'([A-Z][A-Za-z0-9\s,\.&]+?(?:Inc\.|Technologies|Manufacturers|Batteries|Corp\.|Company))'
        entities['suppliers'] = list(set(re.findall(supplier_pattern, text)))[:10]
        
        # Extract battery types
        battery_pattern = r'(Lithium-Ion|Lead Acid|Nickel-Metal-Hydride|Cobalt Dioxide|Nickle-Cobalt-Manganese|Li-Ion|NiMH|NCM)'
        entities['battery_types'] = list(set(re.findall(battery_pattern, text, re.IGNORECASE)))
        
        # Extract state/region mentions
        # This is a simplified version - could be expanded with full state list
        region_pattern = r'\b([A-Z]{2})\b'  # Two-letter state codes
        potential_regions = re.findall(region_pattern, text)
        entities['regions'] = [r for r in potential_regions if len(r) == 2][:10]
        
        return entities
    
    def render_formatted_response(self, formatted_data: Dict, agent_type: str):
        """Render formatted response in Streamlit"""
        if agent_type == 'predictive':
            self._render_predictive(formatted_data)
        elif agent_type == 'rca':
            self._render_rca(formatted_data)
        elif agent_type == 'quality':
            self._render_quality(formatted_data)
    
    def _render_predictive(self, data: Dict):
        """Render predictive advisor format"""
        # Executive summary
        st.markdown("## 📊 EXECUTIVE SUMMARY")
        if data.get('summary'):
            st.info(data['summary'])
        else:
            st.info("Risk assessment completed for battery suppliers")
        
        # Risk suppliers
        if data.get('suppliers'):
            st.markdown("## 🎯 TOP AT-RISK SUPPLIERS")
            for supplier in data['suppliers']:
                with st.container():
                    col1, col2, col3 = st.columns([2, 1, 1])
                    with col1:
                        st.markdown(f"### {supplier['risk_icon']} #{supplier['rank']} {supplier['name']}")
                        st.caption(f"🔋 Battery: {supplier['battery_type']}")
                    with col2:
                        st.metric("Predicted Failures", supplier['predicted'])
                    with col3:
                        st.metric("Risk Level", supplier['risk_level'])
                    
                    # Progress bar
                    st.progress(supplier['risk_score'] / 100, text=f"Risk Score: {supplier['risk_score']}%")
                    st.divider()
        
        # Actions
        st.markdown("## ⚡ IMMEDIATE ACTIONS REQUIRED")
        
        if data['actions']['urgent']:
            st.markdown("### 🚨 URGENT (Next 24 Hours)")
            for action in data['actions']['urgent']:
                st.markdown(f"- {action}")
        
        if data['actions']['short_term']:
            st.markdown("### 📦 SHORT-TERM (Next 3 Days)")
            for action in data['actions']['short_term']:
                st.markdown(f"- {action}")
        
        # Insights
        if data.get('insights'):
            st.markdown("## 💡 KEY INSIGHTS")
            for insight in data['insights']:
                st.markdown(f"- {insight}")
        
        # Follow-up questions
        st.markdown("## 🎯 SUGGESTED FOLLOW-UP QUESTIONS")
        cols = st.columns(2)
        for idx, question in enumerate(data.get('follow_ups', [])[:4]):
            with cols[idx % 2]:
                if st.button(question, key=f"pred_fq_{idx}", use_container_width=True):
                    st.session_state.next_question = question
                    st.rerun()
    
    def _render_rca(self, data: Dict):
        """Render RCA investigator format"""
        # Executive summary
        st.markdown("## 📊 EXECUTIVE SUMMARY")
        if data.get('summary'):
            st.info(data['summary'])
        else:
            st.info("Root cause analysis completed")
        
        # Root cause
        if data.get('root_cause'):
            st.markdown("## 🔍 PRIMARY ROOT CAUSE")
            st.error(f"**{data['root_cause']}**")
        
        # Failure breakdown
        if data.get('failures'):
            st.markdown("## 📈 FAILURE BREAKDOWN BY SUPPLIER")
            for failure in data['failures']:
                col1, col2 = st.columns([3, 1])
                with col1:
                    st.markdown(f"**{failure['supplier']}**")
                with col2:
                    st.metric("Failures", failure['count'])
            st.divider()
        
        # Environmental factors
        if data.get('factors'):
            st.markdown("## 🌡️ ENVIRONMENTAL FACTORS")
            for factor in data['factors']:
                st.markdown(f"- {factor}")
            st.divider()
        
        # Recommendations
        if data.get('recommendations'):
            st.markdown("## ✅ RECOMMENDATIONS")
            for idx, rec in enumerate(data['recommendations'], 1):
                st.markdown(f"{idx}. {rec}")
        
        # Insights
        if data.get('insights'):
            st.markdown("## 💡 KEY INSIGHTS")
            for insight in data['insights']:
                st.markdown(f"- {insight}")
        
        # Follow-up questions
        st.markdown("## 🎯 SUGGESTED FOLLOW-UP QUESTIONS")
        cols = st.columns(2)
        for idx, question in enumerate(data.get('follow_ups', [])[:4]):
            with cols[idx % 2]:
                if st.button(question, key=f"rca_fq_{idx}", use_container_width=True):
                    st.session_state.next_question = question
                    st.rerun()
    
    def _render_quality(self, data: Dict):
        """Render quality monitor format"""
        # Executive summary
        st.markdown("## 📊 EXECUTIVE SUMMARY")
        if data.get('summary'):
            st.info(data['summary'])
        else:
            st.info("Quality monitoring analysis completed")
        
        # Anomaly detection results
        if data.get('anomalies'):
            st.markdown("## 🎯 ANOMALY DETECTION RESULTS")
            for anomaly in data['anomalies']:
                col1, col2, col3 = st.columns([2, 1, 1])
                with col1:
                    st.markdown(f"**{anomaly['supplier']}**")
                with col2:
                    st.metric("Anomalies", anomaly['count'])
                with col3:
                    st.markdown(f"{anomaly['severity_icon']} **{anomaly['severity'].upper()}**")
            st.divider()
        
        # Severity distribution
        if any(data['severity_dist'].values()):
            st.markdown("## 📊 SEVERITY DISTRIBUTION")
            col1, col2, col3 = st.columns(3)
            with col1:
                st.metric("🔴 High", data['severity_dist']['high'])
            with col2:
                st.metric("🟡 Medium", data['severity_dist']['medium'])
            with col3:
                st.metric("🟢 Low", data['severity_dist']['low'])
            st.divider()
        
        # Actions
        if data.get('actions'):
            st.markdown("## ⚡ RECOMMENDED ACTIONS")
            for action in data['actions']:
                st.markdown(f"- {action}")
        
        # Insights
        if data.get('insights'):
            st.markdown("## 💡 KEY INSIGHTS")
            for insight in data['insights']:
                st.markdown(f"- {insight}")
        
        # Follow-up questions
        st.markdown("## 🎯 SUGGESTED FOLLOW-UP QUESTIONS")
        cols = st.columns(2)
        for idx, question in enumerate(data.get('follow_ups', [])[:4]):
            with cols[idx % 2]:
                if st.button(question, key=f"qual_fq_{idx}", use_container_width=True):
                    st.session_state.next_question = question
                    st.rerun()
