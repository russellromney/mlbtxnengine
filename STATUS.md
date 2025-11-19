# Project Status

## ✅ Completed

### Infrastructure Setup
1. **Directory Structure**: Created organized folder layout
   - `data/{raw,processed,reference}` for data storage
   - `scripts/{fetch,process,utils}` for code
   - `scenarios/` for transaction sets

2. **Python Environment**: Set up uv-based project
   - Dependencies: requests, beautifulsoup4, pandas, lxml
   - Development tools: jupyter, ipython
   - Clean pyproject.toml configuration

3. **Core Utilities**:
   - `scripts/utils/scraper.py`: Web scraping base class with rate limiting
   - `data/reference/team_codes.json`: Team abbreviation mappings
   - Generic CSV/JSON save/load functions

4. **Documentation**:
   - `FRAMEWORK.md`: Complete system architecture and design
   - `DATA_ACQUISITION_PLAN.md`: Detailed data collection strategy
   - `README.md`: Project overview

## 🚧 In Progress

### Data Acquisition
Currently working on fetching the first critical dataset: **2026 Player Projections**

**Challenge**: FanGraphs projections require manual export (no public API)

**Solution Paths**:
1. **Manual Export** (fastest for now):
   - Visit FanGraphs projections pages
   - Click "Export Data" button
   - Save CSVs to `data/raw/`

2. **Automated Scraping** (future):
   - Use Selenium for dynamic content
   - Or reverse-engineer FanGraphs internal API

3. **Alternative Sources**:
   - Baseball Savant
   - MLB Stats API
   - Baseball Prospectus (requires subscription)

## 📋 Next Steps (In Priority Order)

### Immediate: Get Core Datasets

#### 1. Player Projections (CRITICAL)
**What to do**:
- Go to: https://www.fangraphs.com/projections.aspx?pos=all&stats=bat&type=steamer
- Click "Export Data" at the bottom of the table
- Save as `data/raw/batting_projections_2026.csv`
- Repeat for pitching: https://www.fangraphs.com/projections.aspx?pos=all&stats=pit&type=steamer
- Save as `data/raw/pitching_projections_2026.csv`

**Then**: I'll build a processor to clean and merge this data

#### 2. Current Rosters (CRITICAL)
**Options**:
a) Manual from FanGraphs depth charts (30 teams × 3 min = 90 min work)
b) Scrape FanGraphs roster resource programmatically
c) Use MLB Stats API (most reliable for current rosters)

**Recommendation**: Try MLB Stats API first, fall back to scraping

#### 3. Salary/Contract Data (CRITICAL)
**Options**:
a) FanGraphs roster resource (has contract info)
b) Spotrac (more detailed but harder to scrape)
c) Cot's Baseball Contracts

**Recommendation**: FanGraphs for consistency

#### 4. Prospect Rankings (HIGH PRIORITY)
**Options**:
a) FanGraphs The Board (top 100 + searchable by team)
b) MLB Pipeline top 30s per team
c) Baseball America (paywall)

**Recommendation**: Combine FanGraphs + MLB Pipeline

#### 5. Free Agent Market (HIGH PRIORITY)
**Sources**:
- MLB Trade Rumors 2025-26 free agent list (already have URL)
- Contract predictions from FanGraphs
- Qualifying offer status

**Action**: Build scraper for MLB Trade Rumors FA list

### Short-Term: Data Processing

Once we have raw data, build processors:

1. **Name Standardization**: José vs Jose, Jr. vs Jr, etc.
2. **Team Code Normalization**: SEA vs Mariners vs Seattle
3. **Position Standardization**: OF vs RF/CF/LF
4. **Data Merging**: Combine projections + rosters + salaries into unified player objects
5. **Validation**: Check for missing data, outliers, duplicates

### Medium-Term: Transaction Engine

1. **Player Object Model**: Python classes for players, contracts, prospects
2. **Trade Validation Logic**: Check value balance, roster limits, needs
3. **Roster Management**: 40-man tracking, position coverage
4. **Payroll Calculator**: Luxury tax calculations, available budget

### Long-Term: Scenario Generation

1. **Manual Scenarios**: Create first 10 Mariners transaction sets by hand
2. **Pattern Extraction**: Identify what makes scenarios realistic/good
3. **Template System**: Build scenario generators for different philosophies
4. **Evaluation Scoring**: WAR impact, financial flexibility, risk assessment

## 🤔 Open Questions & Decisions Needed

### Data Quality vs Speed
- **Manual export** = Fast start, tedious for updates
- **Automated scraping** = Slow setup, easy updates
- **Decision**: Start manual, automate incrementally?

### Projection System
- Steamer (FanGraphs default)
- ZiPS (also on FanGraphs)
- PECOTA (Baseball Prospectus, paywall)
- **Decision**: Use Steamer for now, can add others later

### Trade Value Calculation
- FanGraphs surplus value formula
- Prospect value equivalents
- Positional adjustments
- **Decision**: Need to research FanGraphs methodology

### Scope for MVP
- All 30 teams vs Mariners-focused
- Full 40-man rosters vs projected 26-man
- Complete farm systems vs top 10 prospects per team
- **Decision**: Build for all teams but test with Mariners

## 🎯 Success Criteria

### Phase 1: Data Foundation (Current)
- [ ] Have all 30 team rosters with positions
- [ ] Have 2026 WAR projections for all rostered players
- [ ] Have salary data for all 40-man players
- [ ] Have top prospects ranked and valued

### Phase 2: Transaction Engine
- [ ] Can validate a trade (value, roster rules)
- [ ] Can sign a free agent (budget, roster space)
- [ ] Can track payroll and luxury tax
- [ ] Can calculate pre/post-transaction WAR

### Phase 3: Scenario Builder
- [ ] Have 10 realistic Mariners transaction sets
- [ ] Can compare scenarios side-by-side
- [ ] Can evaluate success probability
- [ ] Can export/share scenarios

### Phase 4: Web Tool
- [ ] User can select their team
- [ ] User can browse pre-generated scenarios
- [ ] User can build custom scenarios
- [ ] User can see real-time validation

## 📊 Current File Structure

```
baseball/
├── README.md
├── FRAMEWORK.md
├── DATA_ACQUISITION_PLAN.md
├── STATUS.md (this file)
├── mariners_analysis.md (preliminary research)
├── pyproject.toml
├── .venv/ (uv virtual environment)
│
├── data/
│   ├── raw/ (empty - needs manual downloads)
│   ├── processed/ (empty - waiting for raw data)
│   └── reference/
│       └── team_codes.json
│
├── scripts/
│   ├── fetch/
│   │   └── fetch_projections.py
│   ├── process/ (empty)
│   └── utils/
│       └── scraper.py
│
└── scenarios/ (empty)
```

## 🚀 Immediate Action Items

**For you:**
1. Decide: Manual export vs invest time in scraping automation?
2. If manual: Download batting/pitching projections CSVs
3. Let me know what data you want me to prioritize next

**For me (once you decide):**
1. Build MLB Stats API fetcher for rosters
2. Build FanGraphs salary scraper
3. Build data processing pipeline
4. Create unified player database

## 💡 Alternative Approaches to Consider

### Use Existing Tools/Data
- **pybaseball** Python package: Has some FanGraphs data access
- **baseballr** R package: Good for Savant data
- **Retrosheet parsers**: For historical transaction data

### Simplify MVP
- Start with **just the Mariners** roster manually
- Identify **5-10 realistic trade partners**
- Focus on **quality over quantity** for initial scenarios
- Expand to full league only if needed

### Partner with Data Providers
- Check if FanGraphs has academic/research API access
- Reach out to Baseball Prospectus about data licensing
- Use public MLB Stats API more heavily

---

**Current Blocker**: Need to decide on data acquisition approach and get first dataset loaded.
