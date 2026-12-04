
/*
===============================================================================
PROJECT : Olist Seller Growth & Retention Analysis
FILE    : Seller_Retention_Reactivation.sql
PURPOSE : Prepare reporting views for Dashboard 2.
DASHBOARD: Seller Retention & Reactivation | 2017
DATABASE: OlistDB
===============================================================================

BUSINESS LOGIC
- Active Seller: Có ít nhất một đơn hàng delivered trong tháng.
- Lost Seller: Active tháng 5 nhưng inactive tháng 6.
- Reactivated Seller: Có đơn hàng delivered trở lại từ tháng 7 đến tháng 12.
- Activity Segment: Dựa trên số tháng hoạt động từ tháng 1 đến tháng 5.

PREREQUISITE VIEWS
- reporting.vw_SellerMonthlyActivity2017
- reporting.vw_SellerRetentionMonthly2017
- reporting.vw_SellerGrowthMonthly2017
*/

USE OlistDB;
GO


/* ===========================================================================
   1. SELLERS LOST FROM MAY TO JUNE
   =========================================================================== */

CREATE OR ALTER VIEW reporting.vw_SellersLostMayJune2017
AS
SELECT may.seller_id AS SellerId
FROM reporting.vw_SellerMonthlyActivity2017 AS may
LEFT JOIN reporting.vw_SellerMonthlyActivity2017 AS jun
    ON may.seller_id = jun.seller_id
   AND jun.activity_month = '20170601'
WHERE may.activity_month = '20170501'
  AND jun.seller_id IS NULL;
GO


/* ===========================================================================
   2. SELLER ACTIVITY SEGMENTATION
   =========================================================================== */

-- Phân nhóm Seller bị mất dựa trên số tháng hoạt động từ tháng 1 đến tháng 5.

CREATE OR ALTER VIEW reporting.vw_SellerActivitySegmentMayJune2017
AS
WITH PriorActivity AS
(
    SELECT
        lost.SellerId,
        COUNT(DISTINCT activity.activity_month) AS PriorActiveMonths
    FROM reporting.vw_SellersLostMayJune2017 AS lost
    INNER JOIN reporting.vw_SellerMonthlyActivity2017 AS activity
        ON lost.SellerId = activity.seller_id
    WHERE activity.activity_month BETWEEN '20170101' AND '20170501'
    GROUP BY lost.SellerId
)
SELECT
    SellerId,
    CASE
        WHEN PriorActiveMonths = 1 THEN 'Low Activity'
        WHEN PriorActiveMonths BETWEEN 2 AND 4 THEN 'Intermittent'
        WHEN PriorActiveMonths = 5 THEN 'Consistent'
    END AS ActivitySegment
FROM PriorActivity;
GO


-- Tổng hợp số lượng và tỷ trọng Seller theo từng nhóm.

CREATE OR ALTER VIEW reporting.vw_Seller_Activity_Segmentation2017
AS
SELECT
    ActivitySegment,
    COUNT(*) AS SellerCount,
    CAST(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER ()
        AS DECIMAL(5,2)
    ) AS SharePct
FROM reporting.vw_SellerActivitySegmentMayJune2017
GROUP BY ActivitySegment;
GO


/* ===========================================================================
   3. REACTIVATION BY SELLER SEGMENT
   =========================================================================== */

CREATE OR ALTER VIEW reporting.vw_Seller_ReactivationBySegment2017
AS
WITH SellerReturnStatus AS
(
    SELECT
        segment.SellerId,
        segment.ActivitySegment,
        CASE
            WHEN EXISTS
            (
                SELECT 1
                FROM reporting.vw_SellerMonthlyActivity2017 AS activity
                WHERE activity.seller_id = segment.SellerId
                  AND activity.activity_month BETWEEN '20170701' AND '20171201'
            )
            THEN 'Returned'
            ELSE 'Not Returned'
        END AS ReactivationStatus
    FROM reporting.vw_SellerActivitySegmentMayJune2017 AS segment
)
SELECT
    ActivitySegment,
    COUNT(*) AS TotalLostSellers,
    COUNT(CASE
        WHEN ReactivationStatus = 'Returned' THEN 1
    END) AS ReturnedSellers,
    COUNT(CASE
        WHEN ReactivationStatus = 'Not Returned' THEN 1
    END) AS NotReturnedSellers,
    CAST(
        100.0 * COUNT(CASE
            WHEN ReactivationStatus = 'Returned' THEN 1
        END) / NULLIF(COUNT(*), 0)
        AS DECIMAL(5,2)
    ) AS ReactivationRate
FROM SellerReturnStatus
GROUP BY ActivitySegment;
GO


/* ===========================================================================
   4. OVERALL REACTIVATION STATUS
   =========================================================================== */

CREATE OR ALTER VIEW reporting.vw_Seller_ReactivationStatus2017
AS
WITH SellerReturnStatus AS
(
    SELECT
        lost.SellerId,
        CASE
            WHEN EXISTS
            (
                SELECT 1
                FROM reporting.vw_SellerMonthlyActivity2017 AS activity
                WHERE activity.seller_id = lost.SellerId
                  AND activity.activity_month BETWEEN '20170701' AND '20171201'
            )
            THEN 'Returned'
            ELSE 'Not Returned'
        END AS ReturnStatus
    FROM reporting.vw_SellersLostMayJune2017 AS lost
)
SELECT
    ReturnStatus,
    COUNT(*) AS SellerCount,
    CAST(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER ()
        AS DECIMAL(5,2)
    ) AS ReturnRatePct
FROM SellerReturnStatus
GROUP BY ReturnStatus;
GO


/* ===========================================================================
   5. FIRST REACTIVATION MONTH
   =========================================================================== */

CREATE OR ALTER VIEW reporting.vw_Seller_FirstReturnMonth2017
AS
WITH FirstReturnMonthBySeller AS
(
    SELECT
        lost.SellerId,
        MIN(activity.activity_month) AS FirstReturnMonth
    FROM reporting.vw_SellersLostMayJune2017 AS lost
    INNER JOIN reporting.vw_SellerMonthlyActivity2017 AS activity
        ON lost.SellerId = activity.seller_id
    WHERE activity.activity_month BETWEEN '20170701' AND '20171201'
    GROUP BY lost.SellerId
)
SELECT
    FirstReturnMonth,
    COUNT(*) AS ReturnedSellerCount,
    CAST(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER ()
        AS DECIMAL(5,2)
    ) AS ShareOfReturnedSellersPct
FROM FirstReturnMonthBySeller
GROUP BY FirstReturnMonth;
GO


/* ===========================================================================
   6. SELLER RETENTION DASHBOARD DATASET
   =========================================================================== */

CREATE OR ALTER VIEW reporting.vw_SellerRetentionDashboard2017
AS
SELECT
    retention.ActivityMonth,
    growth.ActiveSellers,
    retention.RetainedSellers,
    retention.LostSellers,
    retention.NewActiveSellers,
    retention.RetentionRate
FROM reporting.vw_SellerRetentionMonthly2017 AS retention
LEFT JOIN reporting.vw_SellerGrowthMonthly2017 AS growth
    ON retention.ActivityMonth = growth.ActivityMonth;
GO


/* ===========================================================================
   7. VALIDATION - DASHBOARD 2
   =========================================================================== */

-- 7.1. Retention theo tháng
SELECT *
FROM reporting.vw_SellerRetentionDashboard2017
ORDER BY ActivityMonth;


-- 7.2. Phân nhóm Seller bị mất
SELECT *
FROM reporting.vw_Seller_Activity_Segmentation2017
ORDER BY ActivitySegment;


-- 7.3. Tỷ lệ quay lại theo nhóm Seller
SELECT *
FROM reporting.vw_Seller_ReactivationBySegment2017
ORDER BY ActivitySegment;


-- 7.4. Tổng quan trạng thái quay lại
SELECT *
FROM reporting.vw_Seller_ReactivationStatus2017
ORDER BY ReturnStatus;


-- 7.5. Tháng quay lại đầu tiên
SELECT *
FROM reporting.vw_Seller_FirstReturnMonth2017
ORDER BY FirstReturnMonth;


-- 7.6. Kiểm tra tổng số Seller trong cohort bị mất
SELECT COUNT(*) AS TotalLostSellers
FROM reporting.vw_SellersLostMayJune2017;
GO
