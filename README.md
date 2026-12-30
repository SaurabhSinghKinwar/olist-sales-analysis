# Olist E-commerce Sales & Customer Analytics

An analysis of 99K orders from Olist, a Brazilian online marketplace, using MySQL and Power BI. It looks at sales, customers, delivery and how sellers join the platform.

![Olist sales dashboard](dashboard.png)

## Key findings

| Finding | Recommended action |
|---|---|
| **At Risk customers** are 14.7% of customers but 28.8% of revenue | Test a 30-day coupon on 1,000 of them before sending it to everyone |
| **Paid search** turns 12.3% of seller leads into deals, against 5.6% for social | Compare cost per deal, then move some budget to paid search if it is cheaper |
| **Late orders** average 2.27 stars, against 4.29 for on-time orders. Sellers sent 72% of the late orders on time | Test a faster courier in Rio de Janeiro, where 12.1% of orders arrive late |

The full reasoning and limits are in [FINDINGS.md](FINDINGS.md).

## Questions answered in SQL

All 13 queries are in [olist_analysis.sql](olist_analysis.sql), each with its result.

- **Sales (Q1-Q4, Q11, Q12):** order status, monthly revenue and growth, top categories overall and by state, average order value
- **Customers (Q5, Q6):** repeat and one-time customers, RFM segments
- **Delivery and payments (Q7, Q8, Q13):** late delivery and review scores, payment methods, where delays happen
- **Seller leads (Q9, Q10):** conversion and revenue by marketing channel

**SQL used:** joins, CTEs, CASE WHEN, and window functions (NTILE, LAG, RANK)

## Power BI dashboard

One page covering orders, average order value, revenue, monthly trend, top categories, customer segments and lead conversion. It uses 5 DAX measures. The customer segments were calculated in SQL and then loaded into Power BI.

## How the numbers are defined

- **Revenue:** product price of delivered orders only, without delivery charges
- **Late:** delivered after the promised day. Promised dates are stored as midnight, so the time of day is ignored
- **Leads:** sellers who want to sell on Olist, not customers

## Data

Public datasets from Kaggle: [Brazilian E-Commerce](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) and [Marketing Funnel](https://www.kaggle.com/datasets/olistbr/marketing-funnel-olist), both by Olist. Orders run from September 2016 to August 2018 (delivered orders).
