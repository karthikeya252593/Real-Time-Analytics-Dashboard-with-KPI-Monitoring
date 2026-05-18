-- =====================================================================
-- Real-Time Analytics Dashboard with KPI Monitoring
-- File: 01_schema.sql
-- Purpose: Database schema for e-commerce analytics
-- Database: PostgreSQL 14+
-- =====================================================================

-- Drop existing tables (safe re-run)
DROP TABLE IF EXISTS order_items CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS customers CASCADE;
DROP TABLE IF EXISTS categories CASCADE;

-- ---------------------------------------------------------------------
-- DIMENSION TABLES
-- ---------------------------------------------------------------------

CREATE TABLE categories (
    category_id   SERIAL PRIMARY KEY,
    category_name VARCHAR(100) NOT NULL,
    department    VARCHAR(50)  NOT NULL
);

CREATE TABLE customers (
    customer_id    SERIAL PRIMARY KEY,
    customer_name  VARCHAR(100) NOT NULL,
    email          VARCHAR(150) UNIQUE,
    city           VARCHAR(80),
    state          VARCHAR(50),
    country        VARCHAR(50),
    signup_date    DATE NOT NULL,
    customer_type  VARCHAR(20) CHECK (customer_type IN ('New','Returning','VIP'))
);

CREATE TABLE products (
    product_id    SERIAL PRIMARY KEY,
    product_name  VARCHAR(150) NOT NULL,
    category_id   INT REFERENCES categories(category_id),
    unit_price    NUMERIC(10,2) NOT NULL,
    unit_cost     NUMERIC(10,2) NOT NULL,
    is_active     BOOLEAN DEFAULT TRUE
);

-- ---------------------------------------------------------------------
-- FACT TABLES
-- ---------------------------------------------------------------------

CREATE TABLE orders (
    order_id        SERIAL PRIMARY KEY,
    customer_id     INT REFERENCES customers(customer_id),
    order_date      TIMESTAMP NOT NULL,
    order_status    VARCHAR(20) CHECK (order_status IN ('Completed','Pending','Cancelled','Refunded')),
    payment_method  VARCHAR(30),
    shipping_cost   NUMERIC(8,2),
    discount_amt    NUMERIC(8,2) DEFAULT 0
);

CREATE TABLE order_items (
    order_item_id   SERIAL PRIMARY KEY,
    order_id        INT REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id      INT REFERENCES products(product_id),
    quantity        INT NOT NULL CHECK (quantity > 0),
    unit_price      NUMERIC(10,2) NOT NULL,
    line_total      NUMERIC(12,2) GENERATED ALWAYS AS (quantity * unit_price) STORED
);

-- ---------------------------------------------------------------------
-- INDEXES (key to sub-second query performance in Tableau)
-- ---------------------------------------------------------------------

CREATE INDEX idx_orders_date        ON orders(order_date);
CREATE INDEX idx_orders_customer    ON orders(customer_id);
CREATE INDEX idx_orders_status      ON orders(order_status);
CREATE INDEX idx_items_order        ON order_items(order_id);
CREATE INDEX idx_items_product      ON order_items(product_id);
CREATE INDEX idx_products_category  ON products(category_id);
CREATE INDEX idx_customers_country  ON customers(country);

-- Composite index for the most common Tableau query pattern
CREATE INDEX idx_orders_date_status ON orders(order_date, order_status);
