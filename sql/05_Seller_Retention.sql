/*
===============================================================================
DỰ ÁN    : Olist - Phân tích tăng trưởng và duy trì người bán
TẬP TIN  : 05_Seller_Retention.sql
MỤC ĐÍCH : Phân tích hoạt động, tỷ lệ duy trì, tình trạng ngừng giao dịch và
           việc quay lại giao dịch của người bán trong năm 2017.
PHẠM VI  : Các đơn hàng có trạng thái 'delivered', ngày đặt hàng trong năm 2017.
===============================================================================

CÁC ĐỊNH NGHĨA SỬ DỤNG
- Người bán hoạt động trong tháng: có ít nhất một đơn hàng 'delivered' trong tháng đó, dựa trên trạng thái đơn hàng hiện có trong bộ dữ liệu.
- Người bán được duy trì (Retained): hoạt động trong cả hai tháng liên tiếp.
- Người bán mất hoạt động (Lost): hoạt động ở tháng trước nhưng không hoạt động
  ở tháng hiện tại. Đây là trạng thái không ghi nhận giao dịch, không khẳng định
  người bán đã rời bỏ sàn.
- Người bán hoạt động mới trong tháng (NewActive): có hoạt động ở tháng hiện tại
  nhưng không có hoạt động ở tháng trước. Nhóm này có thể bao gồm người bán quay
  lại, không nhất thiết là người bán mới tham gia sàn.
- Người bán quay lại (Returned): thuộc nhóm mất hoạt động từ tháng 5 sang tháng 6
  và có ít nhất một đơn hàng 'delivered' từ tháng 7 đến tháng 12/2017.

LƯU Ý VỀ DỮ LIỆU
- Ngày hoạt động được xác định theo order_purchase_timestamp.
- Trạng thái 'delivered' là trạng thái hiện có trong bộ dữ liệu, không phải
  lịch sử trạng thái của đơn hàng tại từng thời điểm trong quá khứ.
- Dữ liệu không cung cấp ngày đăng ký người bán; tháng giao dịch đầu tiên quan
  sát được không đồng nghĩa với tháng đăng ký.
- Các kết quả phản ánh giao dịch quan sát được, không cho biết nguyên nhân người
  bán ngừng giao dịch hoặc quay lại.
===============================================================================
*/

USE OlistDB;
GO

/* ===========================================================================
   Q1. SỐ LƯỢNG NGƯỜI BÁN HOẠT ĐỘNG THEO THÁNG
   Câu hỏi: Mỗi tháng trong năm 2017 có bao nhiêu người bán phát sinh giao dịch?
   =========================================================================== */

;WITH DeliveredOrders2017 AS
(
    SELECT
        o.order_id AS OrderId,
        DATEFROMPARTS(
            YEAR(o.order_purchase_timestamp),
            MONTH(o.order_purchase_timestamp),
            1
        ) AS ActivityMonth
    FROM dbo.orders AS o
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '20170101'
      AND o.order_purchase_timestamp <  '20180101'
),
MonthlyActiveSellers AS
(
    -- Mỗi người bán chỉ xuất hiện một lần trong mỗi tháng.
    SELECT DISTINCT
        oi.seller_id AS SellerId,
        d.ActivityMonth
    FROM DeliveredOrders2017 AS d
    INNER JOIN dbo.order_items AS oi
        ON d.OrderId = oi.order_id
)
SELECT
    ActivityMonth,
    COUNT(*) AS ActiveSellerCount
FROM MonthlyActiveSellers
GROUP BY ActivityMonth
ORDER BY ActivityMonth;
GO

/* ===========================================================================
   Q2. TỶ LỆ DUY TRÌ NGƯỜI BÁN GIỮA HAI THÁNG LIÊN TIẾP
   Câu hỏi: Trong số người bán hoạt động ở tháng trước, bao nhiêu người tiếp tục
            có giao dịch ở tháng kế tiếp?
   =========================================================================== */

;WITH DeliveredOrders2017 AS
(
    SELECT
        o.order_id AS OrderId,
        DATEFROMPARTS(
            YEAR(o.order_purchase_timestamp),
            MONTH(o.order_purchase_timestamp),
            1
        ) AS ActivityMonth
    FROM dbo.orders AS o
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '20170101'
      AND o.order_purchase_timestamp <  '20180101'
),
MonthlyActiveSellers AS
(
    SELECT DISTINCT
        oi.seller_id AS SellerId,
        d.ActivityMonth
    FROM DeliveredOrders2017 AS d
    INNER JOIN dbo.order_items AS oi
        ON d.OrderId = oi.order_id
),
MonthPairs AS
(
    -- Tạo đầy đủ 11 cặp tháng liên tiếp từ tháng 1-2 đến tháng 11-12.
    SELECT
        CAST(PreviousMonth AS DATE) AS PreviousMonth,
        CAST(CurrentMonth AS DATE) AS CurrentMonth
    FROM (VALUES
        ('20170101', '20170201'),
        ('20170201', '20170301'),
        ('20170301', '20170401'),
        ('20170401', '20170501'),
        ('20170501', '20170601'),
        ('20170601', '20170701'),
        ('20170701', '20170801'),
        ('20170801', '20170901'),
        ('20170901', '20171001'),
        ('20171001', '20171101'),
        ('20171101', '20171201')
    ) AS mp(PreviousMonth, CurrentMonth)
),
PreviousMonthSellers AS
(
    SELECT
        mp.PreviousMonth,
        mp.CurrentMonth,
        mas.SellerId
    FROM MonthPairs AS mp
    INNER JOIN MonthlyActiveSellers AS mas
        ON mp.PreviousMonth = mas.ActivityMonth
),
CurrentMonthSellers AS
(
    SELECT
        mp.PreviousMonth,
        mp.CurrentMonth,
        mas.SellerId
    FROM MonthPairs AS mp
    INNER JOIN MonthlyActiveSellers AS mas
        ON mp.CurrentMonth = mas.ActivityMonth
),
SellerStatusChanges AS
(
    -- FULL OUTER JOIN giữ lại cả người bán chỉ có ở tháng trước hoặc tháng hiện tại.
    SELECT
        COALESCE(pms.PreviousMonth, cms.PreviousMonth) AS PreviousMonth,
        COALESCE(pms.CurrentMonth, cms.CurrentMonth) AS CurrentMonth,
        COALESCE(pms.SellerId, cms.SellerId) AS SellerId,
        CASE
            WHEN pms.SellerId IS NOT NULL AND cms.SellerId IS NOT NULL
                THEN 'Retained'
            WHEN pms.SellerId IS NOT NULL AND cms.SellerId IS NULL
                THEN 'Lost'
            ELSE 'NewActive'
        END AS SellerStatus
    FROM PreviousMonthSellers AS pms
    FULL OUTER JOIN CurrentMonthSellers AS cms
        ON pms.PreviousMonth = cms.PreviousMonth
       AND pms.CurrentMonth = cms.CurrentMonth
       AND pms.SellerId = cms.SellerId
)
SELECT
    PreviousMonth,
    CurrentMonth,
    COUNT(CASE
        WHEN SellerStatus IN ('Retained', 'Lost') THEN 1
    END) AS PreviousActiveSellers,
    COUNT(CASE
        WHEN SellerStatus IN ('Retained', 'NewActive') THEN 1
    END) AS CurrentActiveSellers,
    COUNT(CASE
        WHEN SellerStatus = 'Retained' THEN 1
    END) AS RetainedSellers,
    COUNT(CASE
        WHEN SellerStatus = 'Lost' THEN 1
    END) AS LostSellers,
    COUNT(CASE
        WHEN SellerStatus = 'NewActive' THEN 1
    END) AS NewActiveSellers,
    CAST(
        100.0 * COUNT(CASE
            WHEN SellerStatus = 'Retained' THEN 1
        END)
        / NULLIF(
            COUNT(CASE
                WHEN SellerStatus IN ('Retained', 'Lost') THEN 1
            END),
            0
        )
        AS DECIMAL(10,2)
    ) AS RetentionRatePct
FROM SellerStatusChanges
GROUP BY
    PreviousMonth,
    CurrentMonth
ORDER BY CurrentMonth;
GO

/* ===========================================================================
   Q3. PHÂN TÍCH NGƯỜI BÁN NGỪNG PHÁT SINH GIAO DỊCH
   Câu hỏi: Người bán nào có giao dịch trong tháng 5 nhưng không có giao dịch
            trong tháng 6/2017? Mức độ hoạt động của họ trước đó ra sao?
   =========================================================================== */

;WITH DeliveredOrders2017 AS
(
    SELECT
        o.order_id AS OrderId,
        DATEFROMPARTS(
            YEAR(o.order_purchase_timestamp),
            MONTH(o.order_purchase_timestamp),
            1
        ) AS ActivityMonth
    FROM dbo.orders AS o
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '20170101'
      AND o.order_purchase_timestamp <  '20180101'
),
MonthlyActiveSellers AS
(
    SELECT DISTINCT
        oi.seller_id AS SellerId,
        d.ActivityMonth
    FROM DeliveredOrders2017 AS d
    INNER JOIN dbo.order_items AS oi
        ON d.OrderId = oi.order_id
),
SellersLostFromMayToJune AS
(
    -- Người bán có giao dịch tháng 5 nhưng không có giao dịch tháng 6.
    SELECT may.SellerId
    FROM MonthlyActiveSellers AS may
    LEFT JOIN MonthlyActiveSellers AS jun
        ON may.SellerId = jun.SellerId
       AND jun.ActivityMonth = '20170601'
    WHERE may.ActivityMonth = '20170501'
      AND jun.SellerId IS NULL
),
PriorActivityFrequency AS
(
    -- Đếm số tháng có giao dịch của từng người bán trong giai đoạn tháng 1-5.
    SELECT
        lost.SellerId,
        COUNT(DISTINCT mas.ActivityMonth) AS PriorActiveMonths
    FROM SellersLostFromMayToJune AS lost
    INNER JOIN MonthlyActiveSellers AS mas
        ON lost.SellerId = mas.SellerId
    WHERE mas.ActivityMonth BETWEEN '20170101' AND '20170501'
    GROUP BY lost.SellerId
),
SellerActivitySegments AS
(
    SELECT
        SellerId,
        CASE
            WHEN PriorActiveMonths = 1 THEN N'Hoạt động thấp'
            WHEN PriorActiveMonths BETWEEN 2 AND 4 THEN N'Hoạt động không liên tục'
            WHEN PriorActiveMonths = 5 THEN N'Hoạt động thường xuyên'
        END AS ActivitySegment
    FROM PriorActivityFrequency
)
SELECT
    ActivitySegment,
    COUNT(*) AS SellerCount,
    CAST(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER ()
        AS DECIMAL(5,2)
    ) AS SharePct
FROM SellerActivitySegments
GROUP BY ActivitySegment
ORDER BY SellerCount DESC;
GO

/* ===========================================================================
   Q4. PHÂN TÍCH NGƯỜI BÁN QUAY LẠI HOẠT ĐỘNG
   Đối tượng: Người bán có giao dịch tháng 5 nhưng không có giao dịch tháng 6.
   Giai đoạn theo dõi việc quay lại: tháng 7 đến tháng 12/2017.

   PHẦN 1: Tỷ lệ người bán có giao dịch quay lại.
   =========================================================================== */

;WITH DeliveredOrders2017 AS
(
    SELECT
        o.order_id AS OrderId,
        DATEFROMPARTS(
            YEAR(o.order_purchase_timestamp),
            MONTH(o.order_purchase_timestamp),
            1
        ) AS ActivityMonth
    FROM dbo.orders AS o
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '20170101'
      AND o.order_purchase_timestamp <  '20180101'
),
MonthlyActiveSellers AS
(
    SELECT DISTINCT
        oi.seller_id AS SellerId,
        d.ActivityMonth
    FROM DeliveredOrders2017 AS d
    INNER JOIN dbo.order_items AS oi
        ON d.OrderId = oi.order_id
),
SellersLostFromMayToJune AS
(
    SELECT may.SellerId
    FROM MonthlyActiveSellers AS may
    LEFT JOIN MonthlyActiveSellers AS jun
        ON may.SellerId = jun.SellerId
       AND jun.ActivityMonth = '20170601'
    WHERE may.ActivityMonth = '20170501'
      AND jun.SellerId IS NULL
),
SellerActivityJulyToDecember AS
(
    SELECT
        SellerId,
        ActivityMonth
    FROM MonthlyActiveSellers
    WHERE ActivityMonth BETWEEN '20170701' AND '20171201'
),
SellerReturnStatus AS
(
    SELECT
        lost.SellerId,
        CASE
            WHEN EXISTS
            (
                SELECT 1
                FROM SellerActivityJulyToDecember AS activity
                WHERE activity.SellerId = lost.SellerId
            ) THEN N'Quay lại'
            ELSE N'Chưa quay lại'
        END AS ReturnStatus
    FROM SellersLostFromMayToJune AS lost
)
SELECT
    ReturnStatus,
    COUNT(*) AS SellerCount,
    CAST(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER ()
        AS DECIMAL(5,2)
    ) AS ReturnRatePct
FROM SellerReturnStatus
GROUP BY ReturnStatus
ORDER BY ReturnStatus;
GO

/* ===========================================================================
   Q4 - PHẦN 2: THÁNG QUAY LẠI ĐẦU TIÊN
   Câu hỏi: Trong số người bán có quay lại, họ ghi nhận giao dịch trở lại đầu
            tiên vào tháng nào?
   Lưu ý: Mỗi người bán chỉ được tính vào một tháng - tháng hoạt động sớm nhất
          trong giai đoạn tháng 7 đến tháng 12/2017.
   =========================================================================== */

;WITH DeliveredOrders2017 AS
(
    SELECT
        o.order_id AS OrderId,
        DATEFROMPARTS(
            YEAR(o.order_purchase_timestamp),
            MONTH(o.order_purchase_timestamp),
            1
        ) AS ActivityMonth
    FROM dbo.orders AS o
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '20170101'
      AND o.order_purchase_timestamp <  '20180101'
),
MonthlyActiveSellers AS
(
    SELECT DISTINCT
        oi.seller_id AS SellerId,
        d.ActivityMonth
    FROM DeliveredOrders2017 AS d
    INNER JOIN dbo.order_items AS oi
        ON d.OrderId = oi.order_id
),
SellersLostFromMayToJune AS
(
    SELECT may.SellerId
    FROM MonthlyActiveSellers AS may
    LEFT JOIN MonthlyActiveSellers AS jun
        ON may.SellerId = jun.SellerId
       AND jun.ActivityMonth = '20170601'
    WHERE may.ActivityMonth = '20170501'
      AND jun.SellerId IS NULL
),
SellerActivityJulyToDecember AS
(
    SELECT
        SellerId,
        ActivityMonth
    FROM MonthlyActiveSellers
    WHERE ActivityMonth BETWEEN '20170701' AND '20171201'
),
FirstReturnMonthBySeller AS
(
    SELECT
        lost.SellerId,
        MIN(mas.ActivityMonth) AS FirstReturnMonth
    FROM SellersLostFromMayToJune AS lost
    INNER JOIN SellerActivityJulyToDecember AS mas
        ON lost.SellerId = mas.SellerId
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
GROUP BY FirstReturnMonth
ORDER BY FirstReturnMonth;
GO
