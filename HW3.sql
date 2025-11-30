-- Задание 1
SELECT 
    job_industry_category,
    COUNT(*) as client_count
FROM customer
GROUP BY job_industry_category
ORDER BY client_count DESC;

-- Задание 2
SELECT 
    EXTRACT(YEAR FROM CAST(o.order_date AS DATE)) as year,
    EXTRACT(MONTH FROM CAST(o.order_date AS DATE)) as month,
    c.job_industry_category,
    SUM(oi.item_list_price_at_sale * oi.quantity) as total_revenue
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id
JOIN customer c ON o.customer_id = c.customer_id
WHERE o.order_status = 'Approved'
GROUP BY 
    EXTRACT(YEAR FROM CAST(o.order_date AS DATE)),
    EXTRACT(MONTH FROM CAST(o.order_date AS DATE)),
    c.job_industry_category
ORDER BY year, month, c.job_industry_category;

-- Задание 3
SELECT 
    p.brand,
    COUNT(DISTINCT CASE 
        WHEN o.online_order = 'True' 
        AND o.order_status = 'Approved' 
        AND c.job_industry_category = 'IT' 
        THEN o.order_id 
    END) as online_orders_count
FROM product p
LEFT JOIN order_items oi ON p.product_id = oi.product_id
LEFT JOIN orders o ON oi.order_id = o.order_id
LEFT JOIN customer c ON o.customer_id = c.customer_id
GROUP BY p.brand
ORDER BY online_orders_count DESC;

-- Задание 4
-- group by
SELECT 
    c.customer_id,
    c.first_name,
    c.last_name,
    SUM(oi.item_list_price_at_sale * oi.quantity) as total_revenue,
    MAX(oi.item_list_price_at_sale * oi.quantity) as max_order_amount,
    MIN(oi.item_list_price_at_sale * oi.quantity) as min_order_amount,
    COUNT(DISTINCT o.order_id) as order_count,
    AVG(oi.item_list_price_at_sale * oi.quantity) as avg_order_amount
FROM customer c
LEFT JOIN orders o ON c.customer_id = o.customer_id AND o.order_status = 'Approved'
LEFT JOIN order_items oi ON o.order_id = oi.order_id
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY total_revenue DESC NULLS LAST, order_count DESC NULLS LAST;

-- Оконные функции

WITH order_stats AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        o.order_id,
        SUM(oi.item_list_price_at_sale * oi.quantity) as order_total
    FROM customer c
    LEFT JOIN orders o ON c.customer_id = o.customer_id AND o.order_status = 'Approved'
    LEFT JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY c.customer_id, c.first_name, c.last_name, o.order_id
),
customer_aggregates AS (
    SELECT 
        customer_id,
        first_name,
        last_name,
        SUM(order_total) as total_revenue,
        MAX(order_total) as max_order_amount,
        MIN(order_total) as min_order_amount,
        COUNT(order_id) as order_count,
        AVG(order_total) as avg_order_amount
    FROM order_stats
    GROUP BY customer_id, first_name, last_name
),
window_calcs AS (
    SELECT 
        *,
        SUM(total_revenue) OVER (PARTITION BY customer_id) as window_total_revenue,
        MAX(max_order_amount) OVER (PARTITION BY customer_id) as window_max_order,
        MIN(min_order_amount) OVER (PARTITION BY customer_id) as window_min_order,
        COUNT(order_count) OVER (PARTITION BY customer_id) as window_order_count,
        AVG(avg_order_amount) OVER (PARTITION BY customer_id) as window_avg_order
    FROM customer_aggregates
)
SELECT 
    customer_id,
    first_name,
    last_name,
    window_total_revenue as total_revenue,
    window_max_order as max_order_amount,
    window_min_order as min_order_amount,
    window_order_count as order_count,
    window_avg_order as avg_order_amount
FROM window_calcs
ORDER BY total_revenue DESC NULLS LAST, order_count DESC NULLS LAST;

-- Задание 5

WITH customer_totals AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        COALESCE(SUM(oi.item_list_price_at_sale * oi.quantity), 0) as total_amount
    FROM customer c
    LEFT JOIN orders o ON c.customer_id = o.customer_id AND o.order_status = 'Approved'
    LEFT JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY c.customer_id, c.first_name, c.last_name
),
ranked_customers AS (
    SELECT 
        customer_id,
        first_name,
        last_name,
        total_amount,
        ROW_NUMBER() OVER (ORDER BY total_amount ASC) as min_rank,
        ROW_NUMBER() OVER (ORDER BY total_amount DESC) as max_rank
    FROM customer_totals
),
min_customers AS (
    SELECT 
        first_name,
        last_name,
        total_amount,
        'min' as type
    FROM ranked_customers
    WHERE min_rank <= 3
),
max_customers AS (
    SELECT 
        first_name,
        last_name,
        total_amount,
        'max' as type
    FROM ranked_customers
    WHERE max_rank <= 3
)
SELECT * FROM min_customers
UNION ALL
SELECT * FROM max_customers
ORDER BY type, total_amount;

-- Задание 6
WITH ranked_orders AS (
    SELECT 
        o.customer_id,
        c.first_name,
        c.last_name,
        o.order_id,
        o.order_date,
        oi.item_list_price_at_sale * oi.quantity as order_amount,
        ROW_NUMBER() OVER (PARTITION BY o.customer_id ORDER BY o.order_date, o.order_id) as order_rank
    FROM orders o
    JOIN customer c ON o.customer_id = c.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'Approved'
)
SELECT 
    customer_id,
    first_name,
    last_name,
    order_id,
    order_date,
    order_amount
FROM ranked_orders
WHERE order_rank = 2;

-- Задание 7

WITH order_dates AS (
    SELECT 
        o.customer_id,
        c.first_name,
        c.last_name,
        c.job_title,
        CAST(o.order_date AS DATE) as order_date,
        LEAD(CAST(o.order_date AS DATE)) OVER (PARTITION BY o.customer_id ORDER BY CAST(o.order_date AS DATE)) as next_order_date
    FROM orders o
    JOIN customer c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'Approved'
),
order_gaps AS (
    SELECT 
        customer_id,
        first_name,
        last_name,
        job_title,
        next_order_date - order_date as days_between_orders
    FROM order_dates
    WHERE next_order_date IS NOT NULL
),
max_gaps AS (
    SELECT 
        customer_id,
        first_name,
        last_name,
        job_title,
        MAX(days_between_orders) as max_gap_days
    FROM order_gaps
    GROUP BY customer_id, first_name, last_name, job_title
    HAVING COUNT(*) >= 1
)
SELECT 
    first_name,
    last_name,
    job_title,
    max_gap_days
FROM max_gaps
ORDER BY max_gap_days DESC;

-- Задание 8

WITH customer_totals AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        c.wealth_segment,
        COALESCE(SUM(oi.item_list_price_at_sale * oi.quantity), 0) as total_revenue
    FROM customer c
    LEFT JOIN orders o ON c.customer_id = o.customer_id AND o.order_status = 'Approved'
    LEFT JOIN order_items oi ON o.order_id = oi.order_id
    GROUP BY c.customer_id, c.first_name, c.last_name, c.wealth_segment
),
ranked_customers AS (
    SELECT 
        customer_id,
        first_name,
        last_name,
        wealth_segment,
        total_revenue,
        ROW_NUMBER() OVER (PARTITION BY wealth_segment ORDER BY total_revenue DESC) as rank_in_segment
    FROM customer_totals
)
SELECT 
    first_name,
    last_name,
    wealth_segment,
    total_revenue
FROM ranked_customers
WHERE rank_in_segment <= 5
ORDER BY wealth_segment, rank_in_segment;