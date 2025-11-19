# MLB Offseason Transaction System - Framework Design

## Problem Statement

Build a system that allows fans to design realistic offseason scenarios for any MLB team, consisting of "sets" of 5-15 transactions (trades and free agent signings) that could improve their team's chances of winning the World Series.

## Core Requirements

### 1. Realism Constraints
- Salary cap/luxury tax compliance
- 40-man roster rules
- Trade logic (team needs matching)
- Prospect value equivalence
- Contract structures (years, options, NTC/NMC)
- Positional needs and depth

### 2. Data-Driven Evaluation
- Player performance projections (WAR, positional stats)
- Contract value assessment
- Prospect rankings and trade value
- Team payroll flexibility
- Competitive window alignment

### 3. User Experience
- Browse pre-generated transaction sets
- Build custom scenarios
- Real-time validation and feedback
- Compare multiple scenarios side-by-side
- Export/share scenarios

## System Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                        DATA LAYER                            │
│  - Rosters (current 40-man, minors)                         │
│  - Contracts (salary, years, options)                       │
│  - Projections (WAR, stats)                                 │
│  - Prospects (rankings, ETAs, trade value)                  │
│  - Historical transactions                                   │
│  - Free agent market                                        │
└─────────────────────────────────────────────────────────────┘
                           ▼
┌─────────────────────────────────────────────────────────────┐
│                   TRANSACTION ENGINE                         │
│  - Trade validation (matching needs, value)                 │
│  - Free agent signing logic                                 │
│  - Roster rule enforcement                                  │
│  - Salary/luxury tax calculation                            │
│  - 40-man roster management                                 │
└─────────────────────────────────────────────────────────────┘
                           ▼
┌─────────────────────────────────────────────────────────────┐
│                  EVALUATION ENGINE                           │
│  - Pre/post transaction WAR comparison                      │
│  - Positional depth analysis                                │
│  - Payroll impact                                           │
│  - Competitive window fit                                   │
│  - Risk assessment                                          │
└─────────────────────────────────────────────────────────────┘
                           ▼
┌─────────────────────────────────────────────────────────────┐
│                 SCENARIO GENERATOR                           │
│  - AI-generated transaction sets                            │
│  - Template-based scenarios                                 │
│  - User customization                                       │
└─────────────────────────────────────────────────────────────┘
                           ▼
┌─────────────────────────────────────────────────────────────┐
│                    WEB INTERFACE                             │
│  - Team selection                                           │
│  - Scenario browser/builder                                 │
│  - Transaction validation UI                                │
│  - Comparison tools                                         │
└─────────────────────────────────────────────────────────────┘
```

## Data Requirements

### Essential Data Sources

#### 1. Current Rosters
**Source**: FanGraphs Roster Resource, MLB.com
**Data Needed**:
- 40-man roster by team
- Minor league rosters (top prospects)
- Position eligibility
- Service time
- Option years remaining

#### 2. Contracts & Salaries
**Source**: FanGraphs, Spotrac, Cot's Baseball Contracts
**Data Needed**:
- Current year salary
- Future year commitments
- Contract options (club, player, vesting)
- No-trade clauses
- Signing bonuses / deferred money
- Team payroll totals
- Luxury tax calculations

#### 3. Player Projections
**Source**: FanGraphs (Steamer/ZiPS), Baseball Prospectus (PECOTA)
**Data Needed**:
- WAR projections (next 1-3 years)
- Positional stats (wRC+, defense, etc.)
- Aging curves
- Playing time estimates
- Injury risk

#### 4. Prospect Rankings
**Source**: FanGraphs, MLB Pipeline, Baseball America
**Data Needed**:
- Prospect rankings (top 100 overall, top 30 per team)
- Future Value (FV) grades
- ETA (estimated time of arrival)
- Position/role projection
- Risk level
- Scouting reports (brief)

#### 5. Trade Value
**Source**: FanGraphs Trade Value articles, custom calculation
**Data Needed**:
- Surplus value calculations (WAR vs. salary)
- Prospect trade value equivalents
- Historical trade comparisons
- Positional scarcity adjustments

#### 6. Free Agent Market
**Source**: MLB Trade Rumors, FanGraphs
**Data Needed**:
- Available free agents by position
- Contract predictions (years, AAV)
- Qualifying offer status
- Draft pick compensation
- Age and injury history

#### 7. Team Context
**Source**: FanGraphs, Baseball Reference, News articles
**Data Needed**:
- Team competitive windows
- Organizational philosophies (tanking, competing, rebuilding)
- Farm system strength
- Payroll flexibility
- Recent transaction history
- Division/league context

#### 8. Historical Transactions
**Source**: Retrosheet, Baseball Reference, MLB Trade Rumors
**Data Needed**:
- Past trades (players involved, dates)
- Free agent signings (terms, length)
- Extensions
- Patterns by GM/organization

## Data Acquisition Strategy

### Phase 1: Manual Data Collection
**Priority**: Get core datasets to validate concept
- Download FanGraphs depth charts (CSV export if available)
- Scrape/manually collect top 30 prospects per team
- Get 2026 Steamer projections
- Collect salary data for 40-man rosters

### Phase 2: API Integration
**Priority**: Automate updates
- Explore FanGraphs API (if available)
- Baseball Reference stathead queries
- MLB Stats API
- Build custom scrapers with rate limiting

### Phase 3: Data Warehouse
**Priority**: Scale to full system
- Structured database (SQLite/PostgreSQL)
- Regular update pipeline
- Data versioning
- Historical snapshots

## Core Data Structures

### Player Object
```python
{
    "id": "unique_player_id",
    "name": "Player Name",
    "team": "SEA",
    "position": ["SS", "2B"],  # can have multiple
    "age": 27,
    "contract": {
        "years_remaining": 2,
        "aav": 10000000,
        "total_remaining": 20000000,
        "options": ["club_2027"],
        "ntc": false
    },
    "projections": {
        "2026": {"war": 3.5, "wrc_plus": 115, "games": 145},
        "2027": {"war": 3.0, "wrc_plus": 110, "games": 140}
    },
    "prospect_info": {
        "fv": 50,
        "eta": 2026,
        "rank_overall": 45,
        "rank_team": 2
    }
}
```

### Transaction Object
```python
{
    "type": "trade",  # or "free_agent", "extension"
    "date": "2025-12-15",
    "teams": {
        "SEA": {
            "receives": ["player_id_1", "player_id_2"],
            "gives": ["player_id_3", "prospect_id_1"]
        },
        "NYY": {
            "receives": ["player_id_3", "prospect_id_1"],
            "gives": ["player_id_1", "player_id_2"]
        }
    },
    "cash_considerations": 0,
    "valid": true,
    "validation_notes": []
}
```

### Team Roster Object
```python
{
    "team": "SEA",
    "40_man": ["player_id_1", "player_id_2", ...],
    "projected_lineup": {
        "C": "player_id_x",
        "1B": "player_id_y",
        # ... etc
    },
    "rotation": ["sp1", "sp2", "sp3", "sp4", "sp5"],
    "bullpen": ["rp1", "rp2", ...],
    "payroll": {
        "current": 160000000,
        "projected": 165000000,
        "luxury_tax": 177900000,
        "available": 20000000
    },
    "war_projection": 45.2,
    "needs": ["RF", "LHP_bullpen"],
    "surplus": ["SP_depth"]
}
```

### Transaction Set (Offseason Scenario)
```python
{
    "id": "scenario_1",
    "name": "Win-Now Aggressive",
    "team": "SEA",
    "philosophy": "Trade prospects for established talent, sign premium free agents",
    "transactions": [
        # list of transaction objects
    ],
    "before": {
        "war": 45.2,
        "payroll": 160000000,
        "needs": ["RF", "LHP"],
        "surplus": ["SP"]
    },
    "after": {
        "war": 51.8,
        "payroll": 185000000,
        "needs": [],
        "surplus": []
    },
    "cost": {
        "dollars": 25000000,
        "prospects": ["top_prospect_1", "mid_prospect_2"],
        "draft_picks": []
    },
    "risk_level": "high",  # based on age, injury history, contract commitments
    "success_probability": 0.75  # subjective or model-based
}
```

## Transaction Validation Rules

### Trade Validation
1. **Value Balance**: Surplus value within reasonable range (±20%?)
2. **Need Matching**: Both teams fill a need or gain surplus asset
3. **Roster Compliance**: Both teams stay under 40-man limit (with DFA options)
4. **Salary Matching**: Only required for luxury tax teams in some cases
5. **No-Trade Clauses**: Check player permissions
6. **Realistic Assessment**: Would GMs actually do this?

### Free Agent Signing Validation
1. **Budget**: Team has payroll space
2. **Roster Space**: 40-man roster has room or clear DFA candidates
3. **Positional Need**: Signing addresses need or represents clear upgrade
4. **Contract Market**: AAV and years align with player's market
5. **Draft Pick Compensation**: Account for qualifying offer picks

### Roster Rules
1. **40-man limit**: Enforced strictly
2. **26-man active roster**: Informational only (assume flexibility)
3. **Positional requirements**: Must have minimum coverage at all positions
4. **Option years**: Track but don't strictly enforce (complex rules)

## Next Steps

### Immediate (Foundation)
1. Build Python data fetching scripts for core datasets
2. Create data storage structure (JSON files → SQLite)
3. Implement basic Player and Transaction classes
4. Build simple validation logic

### Short-term (Transaction Engine)
1. Implement trade value calculation
2. Build transaction validation
3. Create roster management logic
4. Develop payroll/luxury tax calculator

### Medium-term (Scenario Generation)
1. Generate first Mariners-specific scenarios manually
2. Extract patterns for template-based generation
3. Build evaluation scoring system
4. Create comparison tools

### Long-term (Web Tool)
1. Design UI/UX
2. Choose tech stack (Flask/FastAPI + React?)
3. Implement scenario builder
4. Add social sharing features

## Open Questions

1. **How do we calculate trade value objectively?**
   - Use FanGraphs surplus value as base
   - Adjust for positional scarcity, team context, contract structure
   - Reference historical comparable trades

2. **What makes a transaction set "good"?**
   - WAR improvement
   - Addresses specific weaknesses
   - Maintains financial flexibility
   - Aligns with competitive window
   - Realistic/achievable

3. **How do we handle uncertainty?**
   - Multiple projection systems (Steamer, ZiPS, PECOTA)
   - Monte Carlo simulation for ranges
   - Injury risk adjustments
   - Performance variance

4. **How prescriptive should validation be?**
   - Hard rules: roster limits, salary cap
   - Soft rules: trade value balance, positional needs
   - Warnings: age, injury risk, contract overlap
   - Let users override with justification

5. **What level of detail for web tool MVP?**
   - Start with pre-generated scenarios (curated)
   - Add simple customization (swap players)
   - Eventually full transaction builder
   - Focus on comparison/evaluation first