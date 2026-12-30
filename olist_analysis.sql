use olist;
-- Q1. Orders by status
-- Finding: 96,478 of 99,441 (97%) delivered; only 'delivered' counts as revenue.
select order_status, count(order_id) as total_orders
from orders
group by order_status
order by count(order_status) desc;

-- Q2. Monthly revenue and orders (delivered only)
-- Finding: R$13.2M from 96,478 orders (Sep 2016-Aug 2018); Nov 2017 peak R$988K (7,289 orders), then Dec fell to R$726K; Jan-Aug 2018 stayed between R$826K and R$978K.
select DATE_FORMAT(o.order_purchase_timestamp,'%Y-%m') as order_month,
sum(oi.price) as Revenue,
count(distinct o.order_id) as total_orders
from orders o
join order_items oi 
on o.order_id=oi.order_id
where o.order_status='delivered'
group by order_month
order by order_month;

-- Q3. Top categories by revenue and order count (delivered, English names)
-- Finding: health_beauty leads revenue (R$1.23M); bed_bath_table leads orders (9,272); watches_gifts #2 on revenue with only 5,495 orders. LEFT JOIN keeps R$171K of products with no category as 'unknown'.
SELECT COALESCE(ct.product_category_name_english,
p.product_category_name,
'unknown')                AS category,
ROUND(SUM(oi.price), 2)           AS revenue,
COUNT(DISTINCT o.order_id)        AS total_orders
FROM orders o
JOIN order_items oi ON o.order_id = oi.order_id
JOIN products p ON p.product_id = oi.product_id
LEFT JOIN category_translation ct ON p.product_category_name = ct.product_category_name
WHERE o.order_status = 'delivered'
GROUP BY category
ORDER BY revenue DESC;

-- Q4. Average order value (AOV), overall and by category (delivered)
-- Finding: overall AOV R$137.04 (96,478 orders); computers highest at R$1,235.50 but only 177 orders, so small categories skew the top of the list.
select coalesce(product_category_name_english,p.product_category_name,'unknown') as category,
(round(sum(oi.price)/count(distinct o.order_id),2)) as avg_revenue,
count(distinct o.order_id) as total_orders
from orders o  
join order_items oi  
on o.order_id=oi.order_id
join products p 
on p.product_id=oi.product_id
left join category_translation ct 
on p.product_category_name = ct.product_category_name
where o.order_status='delivered'
group by category
order by avg_revenue desc;

select (round(sum(oi.price)/count(distinct o.order_id),2))  as aov,
count(distinct o.order_id) as total_orders
from orders o  
join order_items oi 
on o.order_id=oi.order_id
where order_status='delivered';

-- Q5. Repeat vs one-time customers (delivered, by customer_unique_id)
-- Finding: 97% of 93,358 customers bought only once; just 2,801 (3.0%) are repeat buyers, so retention is Olist's biggest gap.
with customer_orders as (
    select c.customer_unique_id as unique_id,
           count(o.order_id) as order_count
    from orders o
    join customers c on o.customer_id = c.customer_id
    where o.order_status = 'delivered'
    group by unique_id
)
select
    case
        when order_count = 1 then 'one-time'
        else 'repeat'
    end as customer_type,
    count(unique_id) as total_customers
from customer_orders
group by customer_type;

-- Q6. RFM segmentation (recency from 2018-08-29, NTILE for R and M, CASE for F)
-- Finding: At Risk big spenders are 14.7% of customers (13,685) but hold 28.8% of revenue (R$3.80M); Champions + Loyal are only 3% of customers and 5.5% of revenue.
with rfm_base as (
    select c.customer_unique_id,
           count(distinct oi.order_id) as total_order_placed,
           datediff('2018-08-29', max(o.order_purchase_timestamp)) as recency,
           sum(oi.price) as total_spent
    from orders o
    join customers c on c.customer_id = o.customer_id
    join order_items oi on o.order_id = oi.order_id
    where o.order_status = 'delivered'
    group by c.customer_unique_id
)
,rfm_scores as (
    select customer_unique_id,
           total_order_placed,
           recency,
           total_spent,
           ntile(5) over (order by recency desc) as r_score,
           ntile(5) over(order by total_spent asc) as m_score,
           CASE WHEN total_order_placed >=5 THEN 5
           WHEN total_order_placed = 4 then 4
           WHEN total_order_placed = 3 then 3
           WHEN total_order_placed = 2 then 2
           ELSE 1
           END AS f_score 
    from rfm_base
)
,rfm_segments as (
   select *,
   CASE WHEN r_score>=4 AND
   f_score>=2 AND m_score>=4 then 'Champions'
   WHEN f_score>=2 then 'Loyal'
   WHEN r_score<=2 AND m_score>=4 THEN 'At Risk'
   WHEN r_score>=4 THEN 'New Customers'
   WHEN r_score<=2 THEN 'Lost'
   ELSE 'Need Attention'
   END AS rfm
   FROM rfm_scores
)
select rfm, count(*) as customers, sum(total_spent) as revenue
from rfm_segments
group by rfm
ORDER BY revenue DESC;

-- Q7. Late vs on-time delivery and average review score (delivered orders)
-- Finding: 6,381 late orders with a review averaged 2.27 stars vs 4.29 for on-time, about 2 stars lower. Late = after the promised day (DATE() ignores the time).
SELECT COUNT(DISTINCT o.order_id) AS total_orders, ROUND(AVG(ors.review_score),2) AS avg_review_score, CASE WHEN DATE(order_delivered_customer_date) > DATE(order_estimated_delivery_date) THEN 'LATE'
ELSE 'ON TIME' END AS status
FROM orders AS o
JOIN order_reviews AS ors
ON o.order_id = ors.order_id
WHERE o.order_status='delivered'
GROUP BY status;

-- Q8. Payment method mix (delivered orders)
-- Finding: credit card dominates (74,304 orders, 78.5% of R$15.4M paid); boleto is 18%, vouchers and debit card under 4% combined.
SELECT COUNT(DISTINCT op.order_id) AS total_orders,payment_type, SUM(payment_value) AS total_payments
FROM order_payments AS op
JOIN orders AS o
ON op.order_id = o.order_id
WHERE o.order_status='delivered'
GROUP BY payment_type
ORDER BY total_payments DESC;

-- Q9. Lead-to-deal conversion by marketing channel (8,000 leads, 842 deals = 10.5%)
-- Finding: paid search (12.3%) and organic search (11.8%) convert best among known channels; social brings 1,350 leads but converts only 5.6%, email just 3.0%.
SELECT COALESCE(l.origin,'UNKNOWN') AS channel, COUNT(*) AS leads, COUNT(cd.mql_id) AS converted, ROUND(100*(COUNT(cd.mql_id)/ COUNT(*)),1) AS Conversion_pct
FROM leads AS l
LEFT JOIN closed_deals AS cd
ON cd.mql_id = l.mql_id
GROUP BY channel
ORDER BY Conversion_pct DESC;

-- Q10. Revenue from funnel sellers by marketing channel (delivered orders)
-- Finding: only 376 of 842 signed sellers made a sale (R$665K); organic + paid search brought 211 of them and over half that revenue, social just 31 sellers.
SELECT COALESCE(l.origin,'UNKNOWN') AS channel, COUNT(DISTINCT oi.seller_id) AS total_sellers, SUM(oi.price) AS revenue
FROM leads AS l
INNER JOIN closed_deals AS cd
ON l.mql_id = cd.mql_id
JOIN order_items AS oi
ON oi.seller_id = cd.seller_id
JOIN orders AS o
ON o.order_id = oi.order_id
WHERE o.order_status= 'delivered'
GROUP BY channel
ORDER BY revenue DESC;

-- Q11. Month-over-month revenue growth (LAG window function, delivered orders)
-- Finding: Nov 2017 Black Friday spiked +52.4% then Dec fell -26.5%; in 2018 revenue plateaued at R$0.83-0.98M/month (MoM -12% to +15%). 2016 excluded (tiny test base).
WITH monthly_revenue AS (SELECT DATE_FORMAT(order_purchase_timestamp,'%Y-%m') AS month, SUM(oi.price) AS revenue
FROM orders AS o
JOIN order_items AS oi
ON o.order_id = oi.order_id
WHERE order_status= 'delivered'
GROUP BY month
),
growth AS ( 
    SELECT month, revenue, LAG(revenue) OVER(ORDER BY month) AS prev_revenue
    FROM monthly_revenue
)
SELECT month, revenue, prev_revenue, ROUND((revenue- prev_revenue)*100/(prev_revenue),1) AS growth_rev_perc
FROM growth
ORDER BY month;

-- Q12. Top 3 categories by revenue in each state (RANK + PARTITION BY, delivered)
-- Finding: health_beauty is #1 in 15 of 27 states (top 3 in 23); but SP's #1 is bed_bath_table (R$472K) and RJ's is watches_gifts (R$175K). Output shows Portuguese names (beleza_saude = health_beauty).
WITH state_category AS (
    SELECT p.product_category_name AS product_category, SUM(oi.price) AS revenue, c.customer_state AS customer_state
FROM products AS p
JOIN order_items AS oi
ON p.product_id= oi.product_id
JOIN orders AS o
ON oi.order_id = o.order_id
JOIN customers AS c
ON c.customer_id = o.customer_id
WHERE order_status = 'delivered'
GROUP BY product_category, customer_state
),
 rnk AS (
    SELECT RANK() OVER(PARTITION BY customer_state ORDER BY revenue DESC) AS top3, product_category, revenue, customer_state
    FROM state_category
 )
 SELECT product_category, revenue, customer_state, top3
 FROM rnk
 WHERE top3<=3
 ORDER BY customer_state, top3;

-- Q13. Who causes late deliveries: the seller or something after the seller? (delivered orders)
-- Finding: of 6,534 late orders, sellers sent 4,720 (72%) on time and 1,814 (28%) late, so most delays happen after the seller.
WITH late_orders AS (
  SELECT o.order_id,
         MAX(CASE WHEN o.order_delivered_carrier_date > oi.shipping_limit_date
                  THEN 1 ELSE 0 END) AS seller_late
  FROM orders AS o
  JOIN order_items AS oi
    ON o.order_id = oi.order_id
  WHERE o.order_status = 'delivered'
    AND DATE(o.order_delivered_customer_date) > DATE(o.order_estimated_delivery_date)
  GROUP BY o.order_id
)
SELECT CASE WHEN seller_late = 1 THEN 'Seller late'
            ELSE 'Seller on time' END AS delay_group,
       COUNT(*) AS late_orders
FROM late_orders
GROUP BY delay_group;
