```sql
/*
===============================================================================
PROJECT : Olist Seller Growth & Retention Analysis
FILE    : Seller_Growth_Overview.sql
PURPOSE : Prepare reporting views for Dashboard 1.
DASHBOARD: Olist Seller Growth Overview | 2017
DATABASE: OlistDB
===============================================================================

BUSINESS LOGIC
- Active Seller: Có ít nhất một đơn hàng delivered trong tháng.
- Delivered Order: Đơn hàng có order_status = 'delivered'.
- Seller Growth Rate:
  (Active Sellers - Previous Month Active Sellers)
  / Previous Month Active Sellers * 100

ANALYSIS PERIOD
- 2017-01-01 to 2017-12-31
- Based on order_purchase_timestamp.

PREREQUISITE
- reporting.vw_SellerMonthlyActivity2017
*/

USE OlistDB;
GO


/* ===========================================================================
   1. MONTHLY SELLER GROWTH
   =========================================================================== */

CREATE OR ALTER VIEW reporting.vw_SellerGrowthMonthly2017
AS
WITH MonthlyActiveSellers AS
(
    SELECT
        activity_month AS ActivityMonth,
        COUNT(DISTINCT seller_id) AS ActiveSellers
    FROM reporting.vw_SellerMonthlyActivity2017
    GROUP BY activity_month
),
SellerGrowth AS
(
    SELECT
        ActivityMonth,
        ActiveSellers,
        LAG(ActiveSellers) OVER (
            ORDER BY ActivityMonth
        ) AS PreviousMonthActiveSellers
    FROM MonthlyActiveSellers
)
SELECT
    ActivityMonth,
    ActiveSellers,
    PreviousMonthActiveSellers,
    CAST(
        (ActiveSellers - PreviousMonthActiveSellers) * 100.0
        / NULLIF(PreviousMonthActiveSellers, 0)
        AS DECIMAL(10,2)
    ) AS SellerGrowthRate
FROM SellerGrowth;
GO


/* ===========================================================================
   2. MONTHLY DELIVERED ORDERS
   =========================================================================== */

CREATE OR ALTER VIEW reporting.vw_DeliveredOrdersMonthly2017
AS
SELECT
    DATEFROMPARTS(
        YEAR(order_purchase_timestamp),
        MONTH(order_purchase_timestamp),
        1
    ) AS ActivityMonth,
    COUNT(DISTINCT order_id) AS DeliveredOrders
FROM dbo.orders
WHERE order_status = 'delivered'
  AND order_purchase_timestamp >= '20170101'
  AND order_purchase_timestamp < '20180101'
GROUP BY
    DATEFROMPARTS(
        YEAR(order_purchase_timestamp),
        MONTH(order_purchase_timestamp),
        1
    );
GO


/* ===========================================================================
   3. VALIDATION - DASHBOARD 1
   =========================================================================== */

-- 3.1. Monthly Seller Growth
SELECT *
FROM reporting.vw_SellerGrowthMonthly2017
ORDER BY ActivityMonth;


-- 3.2. Monthly Delivered Orders
SELECT *
FROM reporting.vw_DeliveredOrdersMonthly2017
ORDER BY ActivityMonth;


-- 3.3. Tổng số đơn hàng delivered trong năm 2017
SELECT
    SUM(DeliveredOrders) AS TotalDeliveredOrders
FROM reporting.vw_DeliveredOrdersMonthly2017;


-- 3.4. Tháng có số Seller hoạt động cao nhất
SELECT TOP 1
    ActivityMonth,
    ActiveSellers
FROM reporting.vw_SellerGrowthMonthly2017
ORDER BY ActiveSellers DESC;
GO
```