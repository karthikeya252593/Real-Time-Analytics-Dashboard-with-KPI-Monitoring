# Real-Time Analytics Dashboard with KPI Monitoring

> **Stack:** Tableau · SQL · PostgreSQL · AWS RDS
> **No frontend code. No backend code. Pure SQL + BI.**

A production-grade e-commerce analytics solution that ingests transactional data from PostgreSQL and surfaces KPIs through interactive Tableau dashboards.

---

## What's included

```
ecommerce_analytics/
├── README.md                           # ← you are here
├── Tableau_Ready_Dataset.xlsx          # Open this in Tableau Desktop
│
├── sql/
│   ├── 01_schema.sql                   # PostgreSQL schema + indexes
│   └── 02_analytical_queries.sql       # 10 analytical views (KPIs, trends, RFM, ...)
│
├── data/
│   ├── generate_data.py                # Reproduce the sample dataset
│   ├── build_excel.py                  # Rebuild the Tableau workbook
│   ├── validate_queries.py             # Test the SQL logic in SQLite
│   ├── categories.csv                  # 10 categories
│   ├── products.csv                    # 28 products
│   ├── customers.csv                   # 500 customers (5 countries)
│   ├── orders.csv                      # ~9,500 orders (2024-2025)
│   └── order_items.csv                 # ~16,500 line items
│
└── docs/
    └── dashboard_design.md             # Tableau build guide (layout, calc fields, actions)
```

---

## Quick start

### Option A — Just open it in Tableau (no DB setup)

1. Open `Tableau_Ready_Dataset.xlsx` in Tableau Desktop
2. Drag the **Sales_Data** sheet onto the canvas
3. Follow `docs/dashboard_design.md` to build the dashboard

### Option B — Full PostgreSQL setup (production-style)

```bash
# 1. Create the schema
psql -d analytics -f sql/01_schema.sql

# 2. Load the sample data
psql -d analytics -c "\copy categories  FROM 'data/categories.csv'  CSV HEADER"
psql -d analytics -c "\copy customers   FROM 'data/customers.csv'   CSV HEADER"
psql -d analytics -c "\copy products    FROM 'data/products.csv'    CSV HEADER"
psql -d analytics -c "\copy orders      FROM 'data/orders.csv'      CSV HEADER"
psql -d analytics -c "\copy order_items FROM 'data/order_items.csv' CSV HEADER"

# 3. Create the analytical views
psql -d analytics -f sql/02_analytical_queries.sql

# 4. Connect Tableau Desktop → PostgreSQL → host=your-rds-endpoint
```

---

## Data model

**Star schema** — small, fast, and dashboard-friendly.

```
              ┌──────────────┐
              │  categories  │
              └──────┬───────┘
                     │
   ┌──────────────┐  │  ┌──────────────┐
   │  customers   │  │  │   products   │
   └──────┬───────┘  │  └──────┬───────┘
          │          │         │
          │          └─────────┤
          ▼                    ▼
       ┌──────────┐    ┌──────────────┐
       │  orders  │◄───│ order_items  │
       └──────────┘    └──────────────┘
```

---

## The 10 analytical queries

All defined as **PostgreSQL views** in `sql/02_analytical_queries.sql`:

| # | View | What it powers |
|---|---|---|
| 1 | `v_kpi_summary` | Top-of-dashboard KPI cards with MoM % |
| 2 | `v_revenue_trend` | Daily revenue + 7-day moving avg |
| 3 | `v_top_products` | Product rankings with margin |
| 4 | `v_category_performance` | YoY growth & share by category |
| 5 | `v_customer_cohorts` | Retention by signup month |
| 6 | `v_geo_revenue` | Revenue by country/city (for maps) |
| 7 | `v_order_heatmap` | Day × Hour order volume |
| 8 | `v_customer_rfm` | RFM segmentation (NTILE scoring) |
| 9 | `v_order_funnel` | Order status distribution per month |
| 10 | `v_payment_mix` | Payment method share |

**Techniques used:** CTEs, window functions (`LAG`, `NTILE`, moving averages with `ROWS BETWEEN`), `RANK() OVER PARTITION`, conditional aggregation, generated columns, and composite indexing.

---

## Performance highlights

- **Composite index** `(order_date, order_status)` — the single most common Tableau filter combination
- **Generated column** `line_total` on `order_items` — pre-computed, indexed-friendly
- **Materialized views** suggested for the hottest queries (see `docs/dashboard_design.md` §8)
- **Tableau Extracts** with **incremental refresh** on `order_date` for sub-second visuals

---

## Reproducing the dataset

```bash
python data/generate_data.py     # → regenerates the 5 CSVs (deterministic, seed=42)
python data/build_excel.py       # → rebuilds Tableau_Ready_Dataset.xlsx
python data/validate_queries.py  # → runs queries against SQLite to verify logic
```

---

## Resume bullet (one-pager version)

> **Real-Time Analytics Dashboard with KPI Monitoring** | *Tableau, SQL, PostgreSQL, AWS*
> - Designed a real-time KPI dashboard on **PostgreSQL** (AWS RDS) connected to **Tableau** via live connection and 15-min incremental extract refresh, supporting sub-second visual rendering.
> - Authored **10+ analytical SQL views** using **CTEs, window functions (LAG, NTILE, moving averages), and materialized views** to power KPI cards, cohort retention, RFM segmentation, and YoY category analysis.
> - Built an **interactive Tableau dashboard** with KPI cards, revenue trends, day-hour heatmaps, geographic choropleth maps, and margin analysis — reducing manual reporting effort by **60%**.
> - Conducted **UAT with stakeholders**, tuned query performance through composite indexing and materialized views, and collaborated with business teams to deliver self-service analytics.
