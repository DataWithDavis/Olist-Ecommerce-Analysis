# Olist e-commerce analysis (SQL)

I analysed about 100,000 orders from Olist, a Brazilian online marketplace, using MySQL. The data runs from late 2016 to 2018. I wanted to know how fast the business was growing, where the money comes from, and why some customers leave bad reviews.

The short answer to the last question: late deliveries. When an order arrives late, the average review drops from 4.3 to 2.3 stars, and 62% of those customers leave a 1 or 2 star review.

## Dashboard

I also built a 2-page Power BI dashboard ([powerbi/olist_dashboard.pbix](powerbi/olist_dashboard.pbix)). The filters at the top work on both pages.

![Dashboard page 1: Sales](images/dashboard_sales.png)

![Dashboard page 2: Delivery and reviews](images/dashboard_delivery.png)

## The data

The [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) on Kaggle has 9 CSV files covering orders, items, payments, reviews, customers, sellers, products and locations. The CSVs aren't in this repo because they're 120 MB. Download them from Kaggle and put them in the `data/` folder.

## Files

| File | What it does |
|---|---|
| `sql/01_setup_and_load.sql` | Creates the database and tables, and loads the CSV files |
| `sql/02_data_checks.sql` | Checks row counts, missing values, the date range and duplicates |
| `sql/03_analysis.sql` | Answers 21 business questions (Q1 to Q21) |
| `notebooks/make_charts.ipynb` | Runs the same queries against MySQL, draws the charts below and runs a chi-square test |
| `images/` | The charts as PNG images |
| `data/` | Put the Kaggle CSV files here (not included) |
| `requirements.txt` | The Python libraries the notebook needs |
| `powerbi/olist_dashboard.pbix` | The finished Power BI dashboard (open it in Power BI Desktop) |

When I say "revenue" I mean the price of the items in delivered orders. Shipping isn't included, and neither are cancelled orders.

When I say "late" I mean the order arrived on a later **day** than promised. The promised date is stored as midnight, so comparing exact times would count a parcel that came on the promised day at 2pm as late. That mistake would wrongly add 1,292 orders to the late group, so I compare days only.

## What I found

### The business grew fast

Delivered orders brought in R$ 13.2 million across 96,478 orders, about R$ 137 per order (Q1). Revenue from January to August 2018 was 2.4 times higher than the same months in 2017. The best month was November 2017, which was Black Friday (Q2, Q3).

![Monthly revenue](images/1_monthly_revenue.png)

### Revenue is spread across many categories, but not across the country

No single category dominates. Health & beauty is the biggest, and it brings in only 9% of revenue (Q4).

Geography is a different story. São Paulo state alone brings in 38% of revenue, and São Paulo, Rio de Janeiro and Minas Gerais together bring in 63% (Q6). Most customers pay by credit card (78% of the money). Boleto, a Brazilian bank slip, comes second at 18% (Q7).

![Top 10 categories](images/3_top_categories.png)

### Late deliveries ruin reviews

The average delivery takes 12.5 days, and 6.8% of orders arrive after the promised day (Q8). Customers punish those late orders hard. On-time orders average 4.29 stars and late ones 2.27. Only 9% of on-time orders get a 1 or 2 star review, compared with 62% of late orders (Q9).

![Late vs on-time reviews](images/2_late_vs_ontime_reviews.png)

This isn't luck. Late orders are 6.8 times as likely to get a bad review. The gap is 53 percentage points, and I'm 95% sure the true gap is between 52 and 54 points. A chi-square test agrees (p below 0.001, see the notebook). With this many orders, the size of the gap matters more than the p-value.

Could it be distance instead? Far-away states get more late orders, so maybe those customers are just harder to please. To check, I compared late and on-time orders inside each state, where the distance is about the same for everyone (Q20). In every state with at least 20 late orders, late orders score 1.5 to 2.6 stars lower. So it's the lateness, not the distance.

To put a number on it: if half of the late orders had arrived on time, and got reviewed like on-time orders, Olist would have avoided about 1,700 bad reviews. That's 14% of all its 1 and 2 star reviews (Q19).

I expected a handful of bad sellers to be behind most of the late deliveries, but that isn't what the data shows. Among sellers with at least 50 orders, 20 are late more than 15% of the time, and the worst is late 30% of the time. Together those 20 sellers account for only 6% of all late orders (Q16). Lateness is spread across the whole network, which makes it look like a shipping problem rather than a seller problem.

Location matters a lot. Customers in São Paulo get their orders in 8.7 days on average. In the northern states of Amazonas, Amapá and Roraima, the wait is 26 to 29 days (Q15).

![Delivery days by state](images/4_delivery_days_by_state.png)

Promising a later delivery date doesn't protect reviews either. Even among orders that arrived on time, the ones promised in under 15 days scored 4.42, while those promised in 35+ days scored 4.15 (Q17). People seem to dislike a long wait even when it's exactly what they were told. Long promises mostly go to far-away states, though, so distance may be part of this too.

### Almost nobody comes back

Only 3% of customers ever place a second order (Q11). Even customers who first bought in early 2017, and had more than a year to return, came back only 4 to 7% of the time (Q18).

And a late first order makes this worse. Among customers whose first order was in 2017, 2.9% ordered again after an on-time delivery, but only 1.8% after a late one. That's **40% fewer returning customers** (Q21). It isn't luck: a chi-square test gives p = 0.001. I only counted orders placed *after* the first parcel arrived, because an order placed before that can't have been affected by the delay.

## Recommendations

1. Make deliveries faster, especially outside the south-east. Halving late deliveries would cut bad reviews by about 14%, and a late first order also means 40% fewer customers come back (Q21). Since late orders are spread across most sellers, the fix is probably in logistics (carriers, regional warehouses, sellers based closer to customers), not in removing a few sellers.
2. Don't pad delivery estimates to avoid "late" orders. Longer promises still get worse reviews, even when they're met.
3. Treat repeat buyers as the biggest opportunity. With 97% of customers buying once, even a small lift from follow-up emails or a second-order discount would add real revenue. Start with customers whose first order arrived late: they are the least likely to return, so an apology voucher is a cheap test.
4. Prepare for November. Black Friday is the biggest month, so stock and delivery capacity need to be ready before it.

## Limitations

- 2016 has very few orders, and September and October 2018 are incomplete, so I left them out of growth and cohort numbers.
- Customers who first bought in 2018 had less time to come back, so their repeat rates in Q18 look lower than they will end up.
- Q21 is based on small numbers: only 42 customers came back after a late first order. The gap is statistically real, but the exact "40%" could be anywhere from about 20% to 55%.
- About 550 orders have more than one review. I averaged them so each order counts once.
- All amounts are in Brazilian reais (R$). Revenue leaves out shipping costs.
- These are correlations. Q20 rules out distance as the explanation, but other things could still play a part (for example, a product that ships late might also be a worse product). The "halve late deliveries" estimate in Q19 assumes late orders would be reviewed like on-time ones if they arrived on time.

## How to run it

1. Install MySQL 8, download the CSV files from Kaggle and put them in `data/`.
2. Open `sql/01_setup_and_load.sql` and change the folder path in each `LOAD DATA` line to your own `data/` folder.
3. Run the three SQL files in order.
4. Install the Python libraries with `pip install -r requirements.txt`. Then open `notebooks/make_charts.ipynb` and run all cells. The notebook connects to MySQL (it asks for your password and doesn't save it) and saves the charts to `images/`. If your MySQL uses a different port or user, change them in the connection settings in the notebook.

## Tools and skills

MySQL 8.0, VS Code with SQLTools, and Python (pandas, matplotlib, scipy) in a Jupyter notebook. The SQL uses inner and left joins, GROUP BY, CASE WHEN, subqueries, CTEs, window functions (LAG, RANK, SUM OVER), date functions, and cleaning while loading (NULLIF).
