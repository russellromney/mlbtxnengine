# Data Export Guide

## What to Export (Start Simple, Add More Later)

### Phase 1: Minimum Viable Dataset

**ALREADY DONE:** ✓ Steamer 2026 batting and pitching

Export these **4 additional files** for historical comparison:

#### 1. Steamer 2025 Batting
- URL: https://www.fangraphs.com/projections.aspx?pos=all&stats=bat&type=steamer&season=2025
- Click "Export Data"
- Save as: `data/raw/projections/steamer_2025_bat.csv`

#### 2. Steamer 2025 Pitching
- URL: https://www.fangraphs.com/projections.aspx?pos=all&stats=pit&type=steamer&season=2025
- Click "Export Data"
- Save as: `data/raw/projections/steamer_2025_pit.csv`

#### 3. Steamer 2024 Batting (for accuracy analysis)
- URL: https://www.fangraphs.com/projections.aspx?pos=all&stats=bat&type=steamer&season=2024
- Click "Export Data"
- Save as: `data/raw/projections/steamer_2024_bat.csv`

#### 4. Steamer 2024 Pitching (for accuracy analysis)
- URL: https://www.fangraphs.com/projections.aspx?pos=all&stats=pit&type=steamer&season=2024
- Click "Export Data"
- Save as: `data/raw/projections/steamer_2024_pit.csv`

---

### Phase 2: Add ZiPS (when you have time)

#### If ZiPS 3-year is available:
- Export each year separately
- Save as: `zips_2025_3yr_bat.csv`, `zips_2025_3yr_bat_2026.csv`, etc.

#### If only ZiPS 1-year:
- Export like Steamer above
- Save as: `zips_2024_bat.csv`, `zips_2025_bat.csv`

---

### Phase 3: Actuals (for projection accuracy)

#### 2024 Actual Stats (Batting)
- URL: https://www.fangraphs.com/leaders.aspx?pos=all&stats=bat&lg=all&qual=y&type=8&season=2024
- Export
- Save as: `data/raw/actuals/batting_2024.csv`

#### 2024 Actual Stats (Pitching)
- URL: https://www.fangraphs.com/leaders.aspx?pos=all&stats=pit&lg=all&qual=y&type=8&season=2024
- Export
- Save as: `data/raw/actuals/pitching_2024.csv`

---

## After Export

Once you have the files saved, create this metadata file:

**File: `data/raw/projections/metadata.json`**

```json
{
  "projection_systems": [
    {
      "system_id": "steamer_2024",
      "system_name": "Steamer",
      "projection_year": 2024,
      "projection_horizon": 1,
      "vintage_date": "2024-03-01",
      "source": "fangraphs",
      "files": {
        "batting": "steamer_2024_bat.csv",
        "pitching": "steamer_2024_pit.csv"
      }
    },
    {
      "system_id": "steamer_2025",
      "system_name": "Steamer",
      "projection_year": 2025,
      "projection_horizon": 1,
      "vintage_date": "2025-03-01",
      "source": "fangraphs",
      "files": {
        "batting": "steamer_2025_bat.csv",
        "pitching": "steamer_2025_pit.csv"
      }
    }
  ]
}
```

Then tell me and I'll build the loading scripts!

---

## Quick Checklist

- [ ] Export Steamer 2025 batting
- [ ] Export Steamer 2025 pitching
- [ ] Export Steamer 2024 batting
- [ ] Export Steamer 2024 pitching
- [ ] Create metadata.json
- [ ] (Optional) Export ZiPS if available
- [ ] (Optional) Export 2024 actuals for accuracy analysis

**Estimated time: 10-15 minutes**
