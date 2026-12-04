/*
===============================================================================
DỰ ÁN  : Olist Seller Growth & Retention Analysis
TẬP TIN: 03_Seller_Performance.sql
MỤC ĐÍCH:
    Đo lường hiệu suất giao dịch ở cấp người bán và mức độ tập trung
    giao dịch giữa các người bán.
PHẠM VI:
    Đơn hàng có trạng thái 'delivered', ngày đặt hàng trong năm 2017.
===============================================================================

CÁC CÂU HỎI PHÂN TÍCH
Q1. Mỗi người bán hoạt động có bao nhiêu đơn hàng đã giao?
Q2. Số đơn hàng trung bình và trung vị trên mỗi người bán là bao nhiêu?
Q3. Có bao nhiêu người bán chỉ hoàn thành đúng một đơn hàng?
Q4. Top 10 người bán đóng góp bao nhiêu phần trăm tổng seller-orders?
Q5. Hoạt động giao dịch được phân bổ như thế nào giữa các nhóm người bán?

ĐỊNH NGHĨA VÀ CHỈ SỐ
- Active Seller: Người bán có ít nhất một seller-order trong năm 2017.
- Seller-order: Một cặp duy nhất (seller_id, order_id).
- Total Seller-Orders: Tổng số cặp seller-order trong phạm vi phân tích.
- Top 10 Contribution: Tỷ trọng seller-orders của 10 người bán có số lượng
  seller-orders cao nhất trên tổng seller-orders.

CẤP ĐỘ DỮ LIỆU
- Seller-level summary: Một dòng cho mỗi người bán.
- Seller-order: Một cặp duy nhất (seller_id, order_id).

LƯU Ý
- Một đơn hàng trên sàn có thể chứa sản phẩm từ nhiều người bán.
  Vì vậy, tổng seller-orders có thể lớn hơn số đơn hàng duy nhất trên sàn.
- Mẫu số của Top 10 Contribution là tổng seller-orders, không phải tổng
  số đơn hàng duy nhất của marketplace.
- Trạng thái 'delivered' là trạng thái hiện có trong bộ dữ liệu, không phải
  lịch sử trạng thái đơn hàng tại từng thời điểm trong quá khứ.
- Các chỉ số phản ánh giao dịch quan sát được, không đại diện cho doanh thu
  thuần, lợi nhuận hoặc số lượng đơn vị sản phẩm.
===============================================================================
*/

USE OlistDB;
GO

/* ===========================================================================
   Q1. TỔNG HỢP SỐ ĐƠN HÀNG ĐÃ GIAO THEO NGƯỜI BÁN
   Câu hỏi: Mỗi người bán hoạt động có bao nhiêu seller-orders trong năm 2017?
   =========================================================================== */

;WITH DeliveredOrders2017 AS
(
    SELECT
        o.order_id AS OrderId
    FROM dbo.orders AS o
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '20170101'
      AND o.order_purchase_timestamp <  '20180101'
),
SellerOrders2017 AS
(
    -- Mỗi cặp SellerId và OrderId chỉ được tính một lần.
    SELECT DISTINCT
        oi.seller_id AS SellerId,
        d.OrderId
    FROM DeliveredOrders2017 AS d
    INNER JOIN dbo.order_items AS oi
        ON d.OrderId = oi.order_id
),
SellerOrderSummary AS
(
    -- Tổng hợp số seller-orders của từng người bán.
    SELECT
        SellerId,
        COUNT(*) AS TotalSellerOrders
    FROM SellerOrders2017
    GROUP BY SellerId
)
SELECT
    SellerId,
    TotalSellerOrders
FROM SellerOrderSummary
ORDER BY TotalSellerOrders DESC, SellerId;
GO

/* ===========================================================================
   Q2. SỐ ĐƠN HÀNG TRUNG BÌNH VÀ TRUNG VỊ TRÊN MỖI NGƯỜI BÁN
   Câu hỏi: Một người bán hoạt động có trung bình và trung vị bao nhiêu
            seller-orders trong năm 2017?
   =========================================================================== */

;WITH DeliveredOrders2017 AS
(
    SELECT
        o.order_id AS OrderId
    FROM dbo.orders AS o
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '20170101'
      AND o.order_purchase_timestamp <  '20180101'
),
SellerOrders2017 AS
(
    SELECT DISTINCT
        oi.seller_id AS SellerId,
        d.OrderId
    FROM DeliveredOrders2017 AS d
    INNER JOIN dbo.order_items AS oi
        ON d.OrderId = oi.order_id
),
SellerOrderSummary AS
(
    SELECT
        SellerId,
        COUNT(*) AS TotalSellerOrders
    FROM SellerOrders2017
    GROUP BY SellerId
),
SellerOrderStatistics AS
(
    -- PERCENTILE_CONT tính trung vị liên tục trên phân phối seller-orders.
    SELECT DISTINCT
        AVG(CAST(TotalSellerOrders AS DECIMAL(18,2))) OVER () AS AverageSellerOrders,
        PERCENTILE_CONT(0.5) WITHIN GROUP
            (ORDER BY TotalSellerOrders) OVER () AS MedianSellerOrders
    FROM SellerOrderSummary
)
SELECT
    (SELECT COUNT(*) FROM SellerOrderSummary) AS TotalActiveSellers,
    (SELECT SUM(TotalSellerOrders) FROM SellerOrderSummary) AS TotalSellerOrders,
    CAST(AverageSellerOrders AS DECIMAL(18,2)) AS AverageSellerOrders,
    CAST(MedianSellerOrders AS DECIMAL(18,2)) AS MedianSellerOrders
FROM SellerOrderStatistics;
GO

/* ===========================================================================
   Q3. SỐ NGƯỜI BÁN CHỈ CÓ MỘT SELLER-ORDER
   Câu hỏi: Có bao nhiêu người bán chỉ hoàn thành đúng một seller-order?
   =========================================================================== */

;WITH DeliveredOrders2017 AS
(
    SELECT
        o.order_id AS OrderId
    FROM dbo.orders AS o
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '20170101'
      AND o.order_purchase_timestamp <  '20180101'
),
SellerOrders2017 AS
(
    SELECT DISTINCT
        oi.seller_id AS SellerId,
        d.OrderId
    FROM DeliveredOrders2017 AS d
    INNER JOIN dbo.order_items AS oi
        ON d.OrderId = oi.order_id
),
SellerOrderSummary AS
(
    SELECT
        SellerId,
        COUNT(*) AS TotalSellerOrders
    FROM SellerOrders2017
    GROUP BY SellerId
)
SELECT
    COUNT(*) AS SellersWithExactlyOneOrder,
    CAST(
        100.0 * COUNT(*) / NULLIF((SELECT COUNT(*) FROM SellerOrderSummary), 0)
        AS DECIMAL(10,2)
    ) AS PercentageOfActiveSellers
FROM SellerOrderSummary
WHERE TotalSellerOrders = 1;
GO

/* ===========================================================================
   Q4. TỶ TRỌNG SELLER-ORDERS CỦA TOP 10 NGƯỜI BÁN
   Câu hỏi: 10 người bán có số seller-orders cao nhất đóng góp bao nhiêu
            phần trăm tổng seller-orders?
   =========================================================================== */

;WITH DeliveredOrders2017 AS
(
    SELECT
        o.order_id AS OrderId
    FROM dbo.orders AS o
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '20170101'
      AND o.order_purchase_timestamp <  '20180101'
),
SellerOrders2017 AS
(
    SELECT DISTINCT
        oi.seller_id AS SellerId,
        d.OrderId
    FROM DeliveredOrders2017 AS d
    INNER JOIN dbo.order_items AS oi
        ON d.OrderId = oi.order_id
),
SellerOrderSummary AS
(
    SELECT
        SellerId,
        COUNT(*) AS TotalSellerOrders
    FROM SellerOrders2017
    GROUP BY SellerId
),
RankedSellers AS
(
    -- Xếp hạng người bán theo số seller-orders giảm dần.
    SELECT
        SellerId,
        TotalSellerOrders,
        ROW_NUMBER() OVER (
            ORDER BY TotalSellerOrders DESC, SellerId
        ) AS SellerRank
    FROM SellerOrderSummary
)
SELECT
    SUM(CASE WHEN SellerRank <= 10 THEN TotalSellerOrders ELSE 0 END)
        AS Top10SellerOrders,
    SUM(TotalSellerOrders) AS TotalSellerOrders,
    CAST(
        100.0 * SUM(CASE WHEN SellerRank <= 10 THEN TotalSellerOrders ELSE 0 END)
        / NULLIF(SUM(TotalSellerOrders), 0)
        AS DECIMAL(10,2)
    ) AS Top10SellerContributionPct
FROM RankedSellers;
GO

/* ===========================================================================
   Q5. PHÂN NHÓM NGƯỜI BÁN THEO KHỐI LƯỢNG GIAO DỊCH
   Câu hỏi: Tổng seller-orders được phân bổ như thế nào giữa các nhóm người bán?

   Phương pháp:
   - Chia người bán thành 4 nhóm có quy mô gần bằng nhau theo số lượng seller.
   - NTILE(4) xếp người bán theo số seller-orders giảm dần.
   - Nhóm 1 gồm những người bán có số seller-orders cao nhất.
   - Đây là phân nhóm tương đối trong tập dữ liệu, không phải ngưỡng
     hiệu suất cố định áp dụng cho các giai đoạn hoặc marketplace khác.
   =========================================================================== */

;WITH DeliveredOrders2017 AS
(
    SELECT
        o.order_id AS OrderId
    FROM dbo.orders AS o
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '20170101'
      AND o.order_purchase_timestamp <  '20180101'
),
SellerOrders2017 AS
(
    SELECT DISTINCT
        oi.seller_id AS SellerId,
        d.OrderId
    FROM DeliveredOrders2017 AS d
    INNER JOIN dbo.order_items AS oi
        ON d.OrderId = oi.order_id
),
SellerOrderSummary AS
(
    SELECT
        SellerId,
        COUNT(*) AS TotalSellerOrders
    FROM SellerOrders2017
    GROUP BY SellerId
),
SellerSegments AS
(
    SELECT
        SellerId,
        TotalSellerOrders,
        NTILE(4) OVER (
            ORDER BY TotalSellerOrders DESC, SellerId
        ) AS PerformanceSegment
    FROM SellerOrderSummary
)
SELECT
    PerformanceSegment,
    COUNT(*) AS SellerCount,
    SUM(TotalSellerOrders) AS TotalSellerOrders,
    CAST(AVG(CAST(TotalSellerOrders AS DECIMAL(18,2))) AS DECIMAL(18,2))
        AS AverageSellerOrders,
    CAST(
        100.0 * SUM(TotalSellerOrders)
        / NULLIF((SELECT SUM(TotalSellerOrders) FROM SellerOrderSummary), 0)
        AS DECIMAL(10,2)
    ) AS SellerOrderContributionPct
FROM SellerSegments
GROUP BY PerformanceSegment
ORDER BY PerformanceSegment;
GO



