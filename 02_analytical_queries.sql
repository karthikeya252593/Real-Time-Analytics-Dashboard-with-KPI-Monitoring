-- =====================================================================
-- Real-Time Analytics Dashboard with KPI Monitoring
-- File: 02_analytical_queries.sql
-- Purpose: SQL queries that power the Tableau dashboard
-- =====================================================================
-- Each named query corresponds to one Tableau worksheet on the dashboard.
-- These are written as VIEWS so Tableau can connect to them directly.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. KPI CARDS  (top of dashboard)
-- ---------------------------------------------------------------------
-- Total Revenue, Total Orders, AOV, Active Customers, MoM growth
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_kpi_summary AS
WITH order_totals AS (
    SELECT
        o.order_id,
        o.order_date,
        o.customer_id,
        o.order_status,
        SUM(oi.line_total) - COALESCE(o.discount_amt, 0) + COALESCE(o.shipping_cost, 0) AS order_revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY o.order_id, o.order_date, o.customer_id, o.order_status, o.discount_amt, o.shipping_cost
),
current_month AS (
    SELECT
        SUM(order_revenue)                AS revenue,
        COUNT(*)                          AS orders,
        COUNT(DISTINCT customer_id)       AS customers,
        AVG(order_revenue)                AS aov
    FROM order_totals
    WHERE DATE_TRUNC('month', order_date) = DATE_TRUNC('month', (SELECT MAX(order_date) FROM order_totals))
),
prev_month AS (
    SELECT
        SUM(order_revenue)                AS revenue,
        COUNT(*)                          AS orders,
        COUNT(DISTINCT customer_id)       AS customers,
        AVG(order_revenue)                AS aov
    FROM order_totals
    WHERE DATE_TRUNC('month', order_date) = DATE_TRUNC('month', (SELECT MAX(order_date) FROM order_totals)) - INTERVAL '1 month'
)
SELECT
    c.revenue        AS current_revenue,
    c.orders         AS current_orders,
    c.customers      AS current_customers,
    c.aov            AS current_aov,
    ROUND(((c.revenue   - p.revenue)   / NULLIF(p.revenue, 0))   * 100, 2) AS revenue_mom_pct,
    ROUND(((c.orders    - p.orders)::numeric / NULLIF(p.orders, 0))    * 100, 2) AS orders_mom_pct,
    ROUND(((c.customers - p.customers)::numeric / NULLIF(p.customers, 0)) * 100, 2) AS customers_mom_pct,
    ROUND(((c.aov       - p.aov)       / NULLIF(p.aov, 0))       * 100, 2) AS aov_mom_pct
FROM current_month c CROSS JOIN prev_month p;


-- ---------------------------------------------------------------------
-- 2. REVENUE TREND  (daily, with 7-day moving average)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_revenue_trend AS
SELECT
    DATE(o.order_date)                                    AS order_day,
    SUM(oi.line_total - 0)                                AS gross_revenue,
    SUM(oi.line_total) - SUM(COALESCE(o.discount_amt,0))
        + SUM(COALESCE(o.shipping_cost,0))                AS net_revenue,
    COUNT(DISTINCT o.order_id)                            AS order_count,
    -- 7-day moving average using window function
    AVG(SUM(oi.line_total)) OVER (
        ORDER BY DATE(o.order_date)
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS revenue_7d_avg
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY DATE(o.order_date)
ORDER BY order_day;


-- ---------------------------------------------------------------------
-- 3. TOP PRODUCTS  (by revenue, with category context)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_top_products AS
SELECT
    p.product_id,
    p.product_name,
    c.category_name,
    c.department,
    SUM(oi.quantity)                                AS units_sold,
    SUM(oi.line_total)                              AS revenue,
    SUM(oi.quantity * (p.unit_price - p.unit_cost)) AS gross_profit,
    ROUND(
        (SUM(oi.quantity * (p.unit_price - p.unit_cost))
            / NULLIF(SUM(oi.line_total), 0)) * 100,
        2
    ) AS margin_pct,
    RANK() OVER (PARTITION BY c.department ORDER BY SUM(oi.line_total) DESC) AS rank_in_dept
FROM order_items oi
JOIN products   p ON p.product_id   = oi.product_id
JOIN categories c ON c.category_id  = p.category_id
JOIN orders     o ON o.order_id     = oi.order_id
WHERE o.order_status = 'Completed'
GROUP BY p.product_id, p.product_name, c.category_name, c.department
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- 4. CATEGORY PERFORMANCE  (revenue share + YoY growth)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_category_performance AS
WITH cat_yearly AS (
    SELECT
        c.category_name,
        c.department,
        EXTRACT(YEAR FROM o.order_date)::INT AS yr,
        SUM(oi.line_total)                   AS revenue
    FROM order_items oi
    JOIN products   p ON p.product_id  = oi.product_id
    JOIN categories c ON c.category_id = p.category_id
    JOIN orders     o ON o.order_id    = oi.order_id
    WHERE o.order_status = 'Completed'
    GROUP BY c.category_name, c.department, EXTRACT(YEAR FROM o.order_date)
)
SELECT
    category_name,
    department,
    yr,
    revenue,
    LAG(revenue) OVER (PARTITION BY category_name ORDER BY yr) AS prev_year_revenue,
    ROUND(
        ((revenue - LAG(revenue) OVER (PARTITION BY category_name ORDER BY yr))
            / NULLIF(LAG(revenue) OVER (PARTITION BY category_name ORDER BY yr), 0)) * 100,
        2
    ) AS yoy_growth_pct,
    ROUND(
        (revenue / SUM(revenue) OVER (PARTITION BY yr)) * 100,
        2
    ) AS share_of_year_pct
FROM cat_yearly
ORDER BY yr DESC, revenue DESC;


-- ---------------------------------------------------------------------
-- 5. CUSTOMER COHORT ANALYSIS  (retention by signup month)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_customer_cohorts AS
WITH cohort AS (
    SELECT
        customer_id,
        DATE_TRUNC('month', signup_date)::DATE AS cohort_month
    FROM customers
),
activity AS (
    SELECT
        o.customer_id,
        DATE_TRUNC('month', o.order_date)::DATE AS activity_month
    FROM orders o
    WHERE o.order_status = 'Completed'
    GROUP BY o.customer_id, DATE_TRUNC('month', o.order_date)
)
SELECT
    c.cohort_month,
    a.activity_month,
    -- "Month number" since signup: 0 = signup month, 1 = next month, etc.
    (EXTRACT(YEAR  FROM a.activity_month) - EXTRACT(YEAR  FROM c.cohort_month)) * 12
  + (EXTRACT(MONTH FROM a.activity_month) - EXTRACT(MONTH FROM c.cohort_month))
        AS months_since_signup,
    COUNT(DISTINCT c.customer_id) AS active_customers
FROM cohort c
JOIN activity a ON a.customer_id = c.customer_id
GROUP BY c.cohort_month, a.activity_month
ORDER BY c.cohort_month, a.activity_month;


-- ---------------------------------------------------------------------
-- 6. GEOGRAPHIC REVENUE  (for choropleth map in Tableau)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_geo_revenue AS
SELECT
    c.country,
    c.state,
    c.city,
    COUNT(DISTINCT o.order_id)         AS order_count,
    COUNT(DISTINCT c.customer_id)      AS customer_count,
    SUM(oi.line_total)                 AS revenue,
    AVG(oi.line_total)                 AS avg_line_value
FROM customers c
JOIN orders     o  ON o.customer_id = c.customer_id
JOIN order_items oi ON oi.order_id   = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY c.country, c.state, c.city
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- 7. HOURLY ORDER HEATMAP  (day-of-week vs hour-of-day)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_order_heatmap AS
SELECT
    TO_CHAR(order_date, 'Day')         AS day_name,
    EXTRACT(DOW   FROM order_date)::INT AS day_of_week,
    EXTRACT(HOUR  FROM order_date)::INT AS hour_of_day,
    COUNT(*)                           AS order_count,
    SUM(shipping_cost)                 AS shipping_revenue
FROM orders
WHERE order_status = 'Completed'
GROUP BY day_name, day_of_week, hour_of_day
ORDER BY day_of_week, hour_of_day;


-- ---------------------------------------------------------------------
-- 8. CUSTOMER SEGMENTATION  (RFM-lite: Recency, Frequency, Monetary)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_customer_rfm AS
WITH cust_stats AS (
    SELECT
        c.customer_id,
        c.customer_name,
        c.country,
        c.customer_type,
        MAX(o.order_date)                         AS last_order,
        COUNT(DISTINCT o.order_id)                AS frequency,
        SUM(oi.line_total)                        AS monetary
    FROM customers c
    LEFT JOIN orders     o  ON o.customer_id = c.customer_id AND o.order_status = 'Completed'
    LEFT JOIN order_items oi ON oi.order_id  = o.order_id
    GROUP BY c.customer_id, c.customer_name, c.country, c.customer_type
)
SELECT
    customer_id,
    customer_name,
    country,
    customer_type,
    last_order,
    CURRENT_DATE - DATE(last_order)                       AS recency_days,
    frequency,
    monetary,
    NTILE(5) OVER (ORDER BY (CURRENT_DATE - DATE(last_order)) DESC) AS recency_score,
    NTILE(5) OVER (ORDER BY frequency)                    AS frequency_score,
    NTILE(5) OVER (ORDER BY monetary)                     AS monetary_score
FROM cust_stats
WHERE last_order IS NOT NULL;


-- ---------------------------------------------------------------------
-- 9. ORDER STATUS FUNNEL  (for conversion/cancellation tracking)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_order_funnel AS
SELECT
    DATE_TRUNC('month', order_date)::DATE AS month,
    order_status,
    COUNT(*)                              AS order_count,
    ROUND(
        (COUNT(*)::numeric
            / SUM(COUNT(*)) OVER (PARTITION BY DATE_TRUNC('month', order_date))) * 100,
        2
    ) AS pct_of_month
FROM orders
GROUP BY DATE_TRUNC('month', order_date), order_status
ORDER BY month DESC, order_count DESC;


-- ---------------------------------------------------------------------
-- 10. PAYMENT METHOD MIX
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_payment_mix AS
SELECT
    payment_method,
    COUNT(*)                                AS order_count,
    SUM(oi.line_total)                      AS revenue,
    AVG(oi.line_total)                      AS avg_order_value,
    ROUND(
        (SUM(oi.line_total) / SUM(SUM(oi.line_total)) OVER ()) * 100,
        2
    ) AS revenue_share_pct
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.order_status = 'Completed'
GROUP BY payment_method
ORDER BY revenue DESC;


-- =====================================================================
-- TABLEAU CONNECTION NOTE
-- =====================================================================
-- In Tableau Desktop:
--   1. Connect -> PostgreSQL
--   2. Use "Custom SQL" or drag each view onto the canvas
--   3. For "real-time" feel: set Live connection (not Extract)
--   4. For larger data: use Extract with incremental refresh on order_date
-- =====================================================================
