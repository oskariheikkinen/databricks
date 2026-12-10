-- Kysely 1:
SELECT * FROM demo_analytics.sales.fact_orders LIMIT 10;


-- Kysely 2:
WITH monthly AS (
  SELECT order_month, SUM(revenue) AS revenue
  FROM demo_analytics.sales.vw_sales_enriched
  GROUP BY order_month
)
SELECT order_month,
       revenue,
       SUM(revenue) OVER (ORDER BY order_month) AS cumulative_revenue,
       ROUND(100 * (revenue - LAG(revenue) OVER (ORDER BY order_month))
                 / LAG(revenue) OVER (ORDER BY order_month), 1) AS mom_growth_pct
FROM monthly
ORDER BY order_month;

-- Kysely 3:
WITH ranked AS (
  SELECT region, product_name, SUM(revenue) AS revenue,
         RANK() OVER (PARTITION BY region ORDER BY SUM(revenue) DESC) AS rnk
  FROM demo_analytics.sales.vw_sales_enriched
  GROUP BY region, product_name
)
SELECT region, rnk, product_name, ROUND(revenue, 0) AS revenue
FROM ranked
WHERE rnk <= 3
ORDER BY region, rnk;