# Tableau Dashboard Design Guide
## Real-Time Analytics Dashboard with KPI Monitoring

This guide walks you through building the dashboard in Tableau Desktop using the included `Tableau_Ready_Dataset.xlsx`.

---

## 1. Connect to the data

1. Open Tableau Desktop → **Connect → Microsoft Excel**.
2. Select `Tableau_Ready_Dataset.xlsx`.
3. Drag **Sales_Data** onto the canvas. This is your single flat fact table — every worksheet below is built from it.
4. Click the data source name → **Extract** for fastest performance, or leave as **Live** for real-time when connected to PostgreSQL.

For the PostgreSQL connection (production):
- **Connect → PostgreSQL** → fill in AWS RDS endpoint, port 5432, database, user, password
- Drag the views from `02_analytical_queries.sql` (or build directly off the base tables)

---

## 2. Calculated fields to create

Right-click the data pane → **Create Calculated Field** for each:

| Field | Formula |
|---|---|
| `Net Revenue` | `[Line Total] - [Discount] + [Shipping Cost]` |
| `Profit Margin %` | `SUM([Gross Profit]) / SUM([Line Total])` |
| `Is Completed` | `[Order Status] = "Completed"` |
| `Order Day Name` | `DATENAME('weekday', [Order Day])` |
| `Revenue (Completed Only)` | `IF [Order Status] = "Completed" THEN [Line Total] END` |

Set `Profit Margin %` default format → **Percentage, 1 decimal**.

---

## 3. Dashboard layout

```
+----------------------------------------------------------+
|  TITLE: Real-Time E-Commerce Analytics                   |
|  [Date filter]  [Country filter]  [Category filter]      |
+----------------------------------------------------------+
|  KPI 1     |  KPI 2     |  KPI 3       |  KPI 4         |
|  Revenue   |  Orders    |  Customers   |  AOV           |
|  $X.XM     |  X,XXX     |  XXX         |  $XXX          |
|  ↑ X.X%    |  ↑ X.X%    |  ↑ X.X%      |  ↑ X.X%        |
+----------------------------------------------------------+
|                                                          |
|       Revenue Trend (line + 7-day moving avg)            |
|                                                          |
+--------------------------------+-------------------------+
|  Top 10 Products (bar)         |  Category Mix (donut)   |
|                                |                         |
+--------------------------------+-------------------------+
|  Revenue Heatmap (Day × Hour)  |  Country Map            |
|                                |                         |
+--------------------------------+-------------------------+
```

---

## 4. Worksheet build instructions

### Worksheet 1 — KPI: Total Revenue
- **Marks:** Text
- Drag `SUM(Revenue (Completed Only))` to Text shelf
- Format as currency, abbreviated (K/M)
- Add `Revenue MoM %` as a smaller text below with up/down arrow using a calculation:
  - `IF [Revenue MoM %] > 0 THEN "▲ " + STR(ROUND([Revenue MoM %],1)) + "%" ELSE "▼ " + STR(ROUND([Revenue MoM %],1)) + "%" END`

Repeat similar pattern for **Orders**, **Customers**, **AOV** (3 more KPI worksheets).

### Worksheet 2 — Revenue Trend
- **Columns:** `Order Day` (continuous, day level)
- **Rows:** `SUM(Revenue (Completed Only))`
- Add a second axis: drag the same measure again, change mark type to **Line**, apply a **Quick Table Calc → Moving Average → 7 previous values**
- Synchronize axes
- Color the moving average a darker shade

### Worksheet 3 — Top 10 Products
- **Rows:** `Product Name` (sorted descending by Revenue)
- **Columns:** `SUM(Revenue)`
- Filter top 10 by `SUM(Revenue)`
- Color by `Profit Margin %` (diverging palette)
- Add `SUM(Gross Profit)` to tooltip

### Worksheet 4 — Category Mix
- **Marks:** Pie (or build a donut by adding 2 measures to dual axis)
- **Angle:** `SUM(Revenue (Completed Only))`
- **Color:** `Category`
- **Label:** Category + percent of total

### Worksheet 5 — Day × Hour Heatmap
- **Columns:** `Hour of Day` (discrete)
- **Rows:** `Order Day Name`
- **Marks:** Square
- **Color:** `COUNT(Order ID)` (sequential blue scale)
- Sort rows manually: Sun → Sat (or Mon → Sun)
- This is your "peak ordering time" visualization

### Worksheet 6 — Geographic Map
- Double-click `Country` → Tableau auto-creates lat/long
- **Marks:** Map
- **Color:** `SUM(Revenue (Completed Only))`
- **Size:** `COUNT(DISTINCT Customer ID)`

### Worksheet 7 — Customer RFM Scatter (optional)
- Use the **Customer_RFM** sheet
- **Columns:** `Recency (days)`
- **Rows:** `Monetary`
- **Size:** `Frequency`
- **Color:** Combination of R/F/M scores

---

## 5. Dashboard assembly

1. **Dashboard → New Dashboard**, size = **Automatic** (or 1366 × 768 for fixed)
2. Drag a **Horizontal** container at the top → drop all 4 KPI worksheets in
3. Below it, drag the **Revenue Trend** worksheet (full width)
4. Below that, a **Horizontal** container with Top Products + Category Mix
5. Bottom row: Heatmap + Map
6. Add the **Date** filter as a slider, **Country** and **Category** as multi-select dropdowns
7. Apply each filter to **All Worksheets Using This Data Source** (right-click → Apply to Worksheets → All)

---

## 6. Interactivity to add

- **Action filter:** clicking a category in the donut filters all other sheets
- **Highlight action:** hovering a country highlights related products
- **URL action:** click a product → open its page in a new tab (if you have URLs)
- **Parameter:** "Top N Products" slider (1 → 25) that drives the bar chart

---

## 7. Publish & refresh

- **Tableau Server / Cloud:** File → Publish Workbook
- Set **Extract Refresh Schedule:** every 15 min (for near real-time) or hourly
- For true real-time, switch to **Live** connection on the PostgreSQL data source

---

## 8. Performance tuning (for the sub-100ms claim)

- **Indexes** on `orders(order_date)`, `orders(order_status)`, `order_items(order_id)` — already in `01_schema.sql`
- **Materialized views** for `v_kpi_summary` and `v_revenue_trend` (refresh every 5 min via cron):
  ```sql
  CREATE MATERIALIZED VIEW mv_revenue_trend AS SELECT ... ;
  CREATE UNIQUE INDEX ON mv_revenue_trend (order_day);
  REFRESH MATERIALIZED VIEW CONCURRENTLY mv_revenue_trend;
  ```
- **Tableau Extracts** with **Incremental Refresh** on `order_date`
- **Context filters** for `Order Status = 'Completed'` so Tableau pre-filters before other calculations

---

## 9. Bonus: resume bullet rewrite

> **Real-Time Analytics Dashboard with KPI Monitoring** | *Tableau, SQL, PostgreSQL, AWS*
> - Designed and deployed a real-time KPI dashboard on **PostgreSQL** (AWS RDS) connected to **Tableau** via live connection and 15-min incremental extract refresh, supporting sub-second visual rendering.
> - Authored **10+ advanced SQL queries** using **CTEs, window functions (LAG, NTILE, moving averages), and materialized views** to power KPI cards, cohort retention, RFM segmentation, and YoY category analysis.
> - Built an **interactive Tableau dashboard** with KPI cards, revenue trend with 7-day moving average, day-of-week × hour heatmap, geographic choropleth, and product-margin analysis — reducing manual reporting effort by **60%**.
> - Conducted **UAT with stakeholders**, tuned query performance through composite indexing and materialized views, and collaborated with business teams to deliver self-service analytics.
