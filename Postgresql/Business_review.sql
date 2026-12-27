--For October 2026, find total orders, delivered orders, revenue and average order value (AOV).

SELECT
    COUNT(DISTINCT o.order_id) AS total_orders,
    COUNT(DISTINCT o.order_id)
        FILTER (WHERE o.order_status = 'Delivered')
        AS delivered_orders,
    SUM(oi.quantity * oi.unit_price) AS revenue,
    SUM(oi.quantity * oi.unit_price)
        / NULLIF(COUNT(DISTINCT o.order_id), 0) AS aov
FROM orders o
JOIN order_items oi
    ON o.order_id = oi.order_id
WHERE o.order_datetime >= '2026-10-01'
  AND o.order_datetime < '2026-11-01';


--List the top 10 cities by number of orders, with each city’s % share of all orders.

SELECT
    c.city_name,
    COUNT(o.order_id) AS total_orders,
    ROUND(
        COUNT(o.order_id) * 100.0
        / SUM(COUNT(o.order_id)) OVER (),
        2
    ) AS order_share_percentage
FROM cities c
JOIN customers cu
    ON c.city_id = cu.city_id
JOIN orders o
    ON o.customer_id = cu.customer_id
GROUP BY c.city_id, c.city_name
ORDER BY total_orders DESC
LIMIT 10;


--For each express city, find the % of express orders delivered after 60 minutes.

WITH express AS (
    SELECT c.city_name,
           EXTRACT(EPOCH FROM (o.delivered_datetime - o.order_datetime)) / 60 AS mins
    FROM orders o
    JOIN customers cu ON cu.customer_id = o.customer_id
    JOIN cities c     ON c.city_id = cu.city_id
    WHERE o.delivery_type = 'Express'
      AND o.delivered_datetime IS NOT NULL
)
SELECT
    city_name,
    COUNT(*) AS express_orders,
    SUM(CASE WHEN mins > 60 THEN 1 ELSE 0 END) AS breached,
    ROUND(100.0 * SUM(CASE WHEN mins > 60 THEN 1 ELSE 0 END) / COUNT(*), 2) AS breach_pct
FROM express
GROUP BY city_name
ORDER BY breach_pct DESC;

--For Sep–Oct 2026, list Fever & Cold products marked Out of Stock, with orders affected and units lost, by city.

WITH season AS (
    SELECT c.region,
           SUM(CASE WHEN EXTRACT(YEAR FROM o.order_datetime) = 2025
                    THEN oi.quantity * oi.unit_price ELSE 0 END) AS sales_2025,
           SUM(CASE WHEN EXTRACT(YEAR FROM o.order_datetime) = 2026
                    THEN oi.quantity * oi.unit_price ELSE 0 END) AS sales_2026
    FROM orders o
    JOIN order_items oi ON oi.order_id   = o.order_id
    JOIN products p     ON p.product_id  = oi.product_id
    JOIN customers cu   ON cu.customer_id = o.customer_id
    JOIN cities c       ON c.city_id     = cu.city_id
    WHERE p.category = 'Fever & Cold'
      AND oi.item_status = 'Fulfilled'
      AND o.order_status = 'Delivered'
      AND o.order_datetime >= DATE '2025-09-01'
      AND o.order_datetime <  DATE '2025-11-01'
    OR ...   -- (neeche clean version dekho)
    GROUP BY c.region
)
	
--Count fever-panel test bookings per city per week since Aug 2026. Flag weeks that jumped more than 50% over the previous week.

WITH weeks AS (   -- calendar spine: Aug 2026 se aaj tak ke saare Mondays
    SELECT generate_series(
               DATE '2026-08-01',
               CURRENT_DATE,
               INTERVAL '1 week'
           )::date AS week_start
),
weekly AS (
    SELECT c.city_name,
           DATE_TRUNC('week', b.booking_datetime)::date AS week_start,
           COUNT(*) AS bookings
    FROM lab_bookings b
    JOIN lab_tests t      ON t.test_id           = b.test_id
    JOIN phlebotomists ph ON ph.phlebotomist_id  = b.phlebotomist_id
    JOIN cities c         ON c.city_id           = ph.city_id
    WHERE t.test_category = 'Fever Panel'
      AND b.booking_datetime >= DATE '2026-08-01'
    GROUP BY c.city_name, DATE_TRUNC('week', b.booking_datetime)::date
),
city_weeks AS (   
    SELECT c.city_name, w.week_start,
           COALESCE(wk.bookings, 0) AS bookings
    FROM (SELECT DISTINCT city_name FROM weekly) c
    CROSS JOIN weeks w
    LEFT JOIN weekly wk
           ON wk.city_name  = c.city_name
          AND wk.week_start = w.week_start
),
wow AS (
    SELECT city_name, week_start, bookings,
           LAG(bookings) OVER (
               PARTITION BY city_name
               ORDER BY week_start
           ) AS prev_week
    FROM city_weeks
)
SELECT
    city_name,
    week_start,
    prev_week,
    bookings,
    ROUND(100.0 * (bookings - prev_week) / NULLIF(prev_week, 0), 1) AS wow_growth_pct
FROM wow
WHERE prev_week IS NOT NULL
  AND bookings    >= 15
  AND prev_week   >= 5       
  AND (bookings - prev_week)::numeric / prev_week > 0.5
ORDER BY week_start, city_name;

--For Sep–Oct 2026, list Fever & Cold products marked Out of Stock, with orders affected and units lost, by city.

WITH base AS (
    SELECT
        c.city_name,
        p.product_name,
        COUNT(DISTINCT oi.order_id) AS orders_affected,
        SUM(oi.quantity)            AS units_lost
    FROM order_items oi
    JOIN orders o     ON o.order_id    = oi.order_id
    JOIN products p   ON p.product_id  = oi.product_id
    JOIN customers cu ON cu.customer_id = o.customer_id
    JOIN cities c     ON c.city_id     = cu.city_id
    WHERE oi.item_status = 'Out of Stock'
      AND p.category     = 'Fever & Cold'
      AND o.order_datetime >= DATE '2026-09-01'
      AND o.order_datetime <  DATE '2026-11-01'
    GROUP BY c.city_name, p.product_name
)
SELECT city_name, product_name, orders_affected, units_lost
FROM base
WHERE orders_affected >= 5
ORDER BY orders_affected DESC;

--Rank phlebotomists within each city by completed collections. Return ranks 1 to 3, including ties.


WITH perf AS (
    SELECT
        c.city_name,
        ph.phlebotomist_id,
        ph.phlebotomist_name,
        COUNT(*) FILTER (WHERE b.collection_status = 'Collected') AS collected,
        COUNT(*) FILTER (WHERE b.collection_status = 'Missed')    AS missed
    FROM lab_bookings b
    JOIN phlebotomists ph ON ph.phlebotomist_id = b.phlebotomist_id
    JOIN cities c         ON c.city_id          = ph.city_id
    WHERE b.collection_status IN ('Collected', 'Missed')   -- optional
    GROUP BY c.city_name, ph.phlebotomist_id, ph.phlebotomist_name
),
ranked AS (
    SELECT *,
           DENSE_RANK() OVER (
               PARTITION BY city_name
               ORDER BY collected DESC, missed ASC, phlebotomist_name
           ) AS rnk
    FROM perf
)
SELECT city_name, rnk, phlebotomist_name, collected, missed
FROM ranked
WHERE rnk <= 3
ORDER BY city_name, rnk, phlebotomist_name;

--By category, find items switched to a cheaper generic, the % switched, and total customer savings.

SELECT
    bought.category,
    COUNT(*) AS total_items,
    COUNT(*) FILTER (WHERE oi.substituted_from_product_id IS NOT NULL) AS switched_items,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE oi.substituted_from_product_id IS NOT NULL)
              / COUNT(*),
        2
    ) AS switched_pct,
    ROUND(
        SUM(
            (COALESCE(original.selling_price, oi.unit_price) - oi.unit_price)
            * oi.quantity
        ),
        2
    ) AS customer_savings
FROM order_items oi
JOIN products bought   ON bought.product_id   = oi.product_id
LEFT JOIN products original ON original.product_id = oi.substituted_from_product_id
WHERE oi.item_status = 'Fulfilled'
GROUP BY bought.category
ORDER BY customer_savings DESC NULLS LAST;


SELECT * FROM cities
SELECT * FROM consultations
SELECT * FROM customers
SELECT * from lab_bookings
SELECT * FROM lab_tests
SELECT * FROM order_items
SELECT * FROM orders
SELECT * FROM phlebotomists
SELECT * FROM products



























































































































































































































































































































































































































































































































































