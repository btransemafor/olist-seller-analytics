/*
===============================================================================
PROJECT : Olist Seller Growth & Retention Analysis
FILE    : 04_Product_Performance.sql
PURPOSE : Phân tích sản phẩm được bán và mức độ đóng góp của sản phẩm
          vào hoạt động kinh doanh của người bán.
PERIOD  : 01/01/2017 - 31/12/2017
===============================================================================

CÂU HỎI KINH DOANH

Q1. Mỗi người bán đã bán bao nhiêu sản phẩm khác nhau trong năm 2017?
Q2. Mỗi người bán có bao nhiêu dòng sản phẩm trong các đơn hàng đã giao?
Q3. GMV của từng người bán trong năm 2017 là bao nhiêu?
Q4. Những sản phẩm nào đóng góp nhiều nhất vào hoạt động bán hàng của
    từng người bán?
Q5. Hoạt động bán hàng của mỗi người bán phụ thuộc vào một số ít sản phẩm
    ở mức độ nào?

CÁC CHỈ SỐ PHÂN TÍCH

- Distinct Products Sold: Số sản phẩm khác nhau đã bán.
- Total Order Item Rows: Tổng số dòng sản phẩm trong các đơn hàng.
- GMV: Tổng giá trị sản phẩm, tính bằng SUM(order_items.price).
- Average Items per Observed Product: Số dòng sản phẩm trung bình trên
  mỗi sản phẩm đã bán.
- Top Product Contribution: Tỷ trọng đóng góp của sản phẩm có GMV cao nhất.

GRAIN DỮ LIỆU

- Phân tích người bán - sản phẩm: Mỗi dòng đại diện cho một cặp
  (seller_id, product_id).
- Tổng hợp người bán: Mỗi dòng đại diện cho một người bán.

GIỚI HẠN DỮ LIỆU

- Bộ dữ liệu không cung cấp ngày đăng bán hoặc ngày tải sản phẩm lên
  marketplace.
- Không diễn giải số sản phẩm khác nhau đã bán là tổng số sản phẩm
  đang được đăng bán.
- Mối quan hệ giữa người bán và sản phẩm được xác định dựa trên dữ liệu
  giao dịch trong bảng order_items.
- Một product_id có thể xuất hiện trong dữ liệu giao dịch của nhiều
  người bán khác nhau.
- shipping_limit_date là thời hạn bàn giao hàng cho đơn vị vận chuyển,
  không phải ngày đăng bán sản phẩm.
- order_item_id là số thứ tự của dòng sản phẩm trong một đơn hàng,
  không phải số lượng sản phẩm thực tế.
- GMV được tính từ giá sản phẩm (price), không bao gồm phí vận chuyển
  và không đồng nghĩa với doanh thu thuần hoặc lợi nhuận.
===============================================================================
*/

USE OlistDB;
GO


/* ---------------------------------------------------------------------------
   Q1. SỐ LƯỢNG SẢN PHẨM KHÁC NHAU ĐÃ BÁN THEO NGƯỜI BÁN
--------------------------------------------------------------------------- */

-- Đếm số product_id khác nhau được từng người bán bán ra trong năm 2017.

WITH CompletedOrders2017 AS 
(
    SELECT 
        order_id AS OrderId
    FROM orders
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp >= '20170101'
      AND order_purchase_timestamp < '20180101'
),

SellerCompletedOrders2017 AS 
(
    SELECT 
        co.OrderId,
        oi.seller_id AS SellerId,
        oi.product_id AS ProductId
    FROM CompletedOrders2017 co
    JOIN order_items oi 
        ON co.OrderId = oi.order_id
),

SellerProductSummary2017 AS 
(
    SELECT 
        SellerId,
        COUNT(DISTINCT ProductId) AS TotalUniqueProductsSold2017
    FROM SellerCompletedOrders2017
    GROUP BY SellerId
)

SELECT *
FROM SellerProductSummary2017
ORDER BY TotalUniqueProductsSold2017 DESC;


/* ---------------------------------------------------------------------------
   Q2. SỐ DÒNG SẢN PHẨM TRONG ĐƠN HÀNG THEO NGƯỜI BÁN
--------------------------------------------------------------------------- */

-- Đếm tổng số dòng sản phẩm trong các đơn hàng đã giao của từng người bán.
-- Lưu ý: Mỗi order_item_id đại diện cho một dòng sản phẩm trong đơn hàng,
-- không nhất thiết tương ứng với một đơn vị sản phẩm được bán.

WITH CompletedOrders2017 AS 
(
    SELECT 
        order_id AS OrderId
    FROM orders
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp >= '20170101'
      AND order_purchase_timestamp < '20180101'
),

SellerCompletedOrders2017 AS 
(
    SELECT 
        co.OrderId,
        oi.seller_id AS SellerId,
        oi.product_id AS ProductId, 
        oi.order_item_id AS OrderItemId
    FROM CompletedOrders2017 co
    JOIN order_items oi 
        ON co.OrderId = oi.order_id
),

SellerProductSummary2017 AS 
(
    SELECT 
        SellerId,
        COUNT(DISTINCT ProductId) AS TotalUniqueProductsSold2017, 
        COUNT(OrderItemId) AS TotalOrderItemRows
    FROM SellerCompletedOrders2017
    GROUP BY SellerId
)

SELECT *
FROM SellerProductSummary2017
ORDER BY TotalUniqueProductsSold2017, TotalOrderItemRows DESC;


/* ---------------------------------------------------------------------------
   Q3. GMV THEO NGƯỜI BÁN
--------------------------------------------------------------------------- */

-- Tính tổng giá trị sản phẩm (GMV) của từng người bán trong năm 2017.
-- GMV được tính bằng tổng giá sản phẩm (price), không bao gồm phí vận chuyển.

WITH CompletedOrders2017 AS 
(
    SELECT 
        order_id AS OrderId
    FROM orders
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp >= '20170101'
      AND order_purchase_timestamp < '20180101'
),

SellerCompletedOrders2017 AS 
(
    SELECT 
        co.OrderId,
        oi.seller_id AS SellerId,
        oi.product_id AS ProductId, 
        oi.order_item_id AS OrderItemId, 
        oi.price
    FROM CompletedOrders2017 co
    JOIN order_items oi 
        ON co.OrderId = oi.order_id
),

SellerProductSummary2017 AS 
(
    SELECT 
        SellerId,
        COUNT(DISTINCT ProductId) AS TotalUniqueProductsSold2017, 
        COUNT(OrderItemId) AS TotalOrderItemRows, 
        SUM(Price) AS GMV 
    FROM SellerCompletedOrders2017
    GROUP BY SellerId
)

SELECT *
FROM SellerProductSummary2017;


/* ---------------------------------------------------------------------------
   Q4. HIỆU SUẤT BÁN HÀNG THEO TỪNG SẢN PHẨM CỦA NGƯỜI BÁN
--------------------------------------------------------------------------- */

-- Tổng hợp kết quả bán hàng tại cấp độ người bán - sản phẩm.
-- Các chỉ số bao gồm:
-- + Số đơn hàng có chứa sản phẩm.
-- + GMV của từng sản phẩm.
-- + Thứ hạng sản phẩm theo số lượng đơn hàng trong từng người bán.

WITH CompletedOrders2017 AS 
(
    SELECT 
        order_id AS OrderId
    FROM orders
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp >= '20170101'
      AND order_purchase_timestamp < '20180101'
),

SellerCompletedOrders2017 AS 
(
    SELECT 
        co.OrderId,
        oi.seller_id AS SellerId,
        oi.product_id AS ProductId, 
        oi.order_item_id AS OrderItemId, 
        oi.price
    FROM CompletedOrders2017 co
    JOIN order_items oi 
        ON co.OrderId = oi.order_id
),

SellerProductSummary2017 AS 
(
    SELECT 
        SellerId,
        ProductId, 
        COUNT(DISTINCT OrderId) AS TotalSellerOrders,
        SUM(price) AS GMV,
        ROW_NUMBER() OVER(
            PARTITION BY SellerId 
            ORDER BY COUNT(DISTINCT OrderId) DESC
        ) AS ProductRankBySellerOrders
    FROM SellerCompletedOrders2017
    GROUP BY SellerId, ProductId
)

SELECT *
FROM SellerProductSummary2017;


/* ---------------------------------------------------------------------------
   Q5. MỨC ĐỘ TẬP TRUNG GMV THEO SẢN PHẨM CỦA NGƯỜI BÁN
--------------------------------------------------------------------------- */

-- Tính GMV và tỷ trọng đóng góp của từng sản phẩm trên tổng GMV
-- của người bán tương ứng.
-- Xếp hạng sản phẩm theo GMV trong từng người bán để xác định
-- những sản phẩm đóng góp nhiều nhất vào hoạt động bán hàng.

WITH CompletedOrders2017 AS 
(
    SELECT 
        order_id AS OrderId
    FROM orders
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp >= '20170101'
      AND order_purchase_timestamp < '20180101'
),

SellerCompletedOrders2017 AS 
(
    SELECT 
        co.OrderId,
        oi.seller_id AS SellerId,
        oi.product_id AS ProductId,
        oi.order_item_id AS OrderItemId,
        oi.price
    FROM CompletedOrders2017 co
    JOIN order_items oi 
        ON co.OrderId = oi.order_id
),

SellerProductSummary2017 AS 
(
    SELECT 
        SellerId,
        ProductId,

        SUM(price) AS ProductGMV2017,

        CAST(
            SUM(price) * 100.0
            / NULLIF(SUM(SUM(price)) OVER(PARTITION BY SellerId), 0)
            AS DECIMAL(10,2)
        ) AS ProductGMVContributionPct,

        DENSE_RANK() OVER(
            PARTITION BY SellerId 
            ORDER BY SUM(price) DESC
        ) AS ProductRankByGMV

    FROM SellerCompletedOrders2017
    GROUP BY 
        SellerId,
        ProductId
)

SELECT *
FROM SellerProductSummary2017
ORDER BY 
    SellerId,
    ProductRankByGMV;




    
/* ---------------------------------------------------------------------------
   Q5.1. PHÂN NHÓM SELLER THEO TỶ TRỌNG GMV CỦA SẢN PHẨM BÁN CHẠY NHẤT
--------------------------------------------------------------------------- */

-- Bước 1: Tính GMV và tỷ trọng GMV của từng sản phẩm trong mỗi seller.
-- Bước 2: Xác định tỷ trọng GMV cao nhất của mỗi seller.
-- Bước 3: Phân nhóm seller theo tỷ trọng GMV của sản phẩm đứng đầu.
-- Bước 4: Đếm số seller và tính tỷ lệ trên tổng số seller.

WITH CompletedOrders2017 AS
(
    SELECT
        order_id AS OrderId
    FROM orders
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp >= '20170101'
      AND order_purchase_timestamp < '20180101'
),

SellerCompletedOrders2017 AS
(
    SELECT
        co.OrderId,
        oi.seller_id AS SellerId,
        oi.product_id AS ProductId,
        oi.price AS Price
    FROM CompletedOrders2017 co
    JOIN order_items oi
        ON co.OrderId = oi.order_id
),

SellerProductGMV AS
(
    SELECT
        SellerId,
        ProductId,
        SUM(Price) AS ProductGMV,

        SUM(Price) * 100.0
        / NULLIF(
            SUM(SUM(Price)) OVER(PARTITION BY SellerId),
            0
        ) AS ProductGMVContributionPct

    FROM SellerCompletedOrders2017
    GROUP BY
        SellerId,
        ProductId
),

SellerTopProduct AS
(
    SELECT
        SellerId,
        MAX(ProductGMVContributionPct)
            AS TopProductContributionPct
    FROM SellerProductGMV
    GROUP BY SellerId
),

SellerConcentrationSegment AS
(
    SELECT
        SellerId,
        TopProductContributionPct,

        CASE
            WHEN TopProductContributionPct < 30
                THEN 'Duoi 30%'

            WHEN TopProductContributionPct < 50
                THEN '30% den duoi 50%'

            WHEN TopProductContributionPct < 80
                THEN '50% den duoi 80%'

            ELSE 'Tu 80% tro len'
        END AS ContributionSegment

    FROM SellerTopProduct
),

SegmentList AS
(
    SELECT *
    FROM (VALUES
        (1, 'Duoi 30%'),
        (2, '30% den duoi 50%'),
        (3, '50% den duoi 80%'),
        (4, 'Tu 80% tro len')
    ) AS Segments(SegmentOrder, ContributionSegment)
)

SELECT
    sl.ContributionSegment,
    COUNT(sc.SellerId) AS TotalSellers,

    CAST(
        COUNT(sc.SellerId) * 100.0
        / NULLIF((SELECT COUNT(*) FROM SellerTopProduct), 0)
        AS DECIMAL(10,2)
    ) AS SellerPercentage

FROM SegmentList sl
LEFT JOIN SellerConcentrationSegment sc
    ON sl.ContributionSegment = sc.ContributionSegment

GROUP BY
    sl.SegmentOrder,
    sl.ContributionSegment

ORDER BY
    sl.SegmentOrder;


/* ---------------------------------------------------------------------------
   Q6. TỔNG HỢP CÁC CHỈ SỐ HIỆU SUẤT SẢN PHẨM TOÀN BỘ NGƯỜI BÁN
--------------------------------------------------------------------------- */

-- Tổng hợp quy mô hoạt động bán hàng và các chỉ số trung bình,
-- trung vị ở cấp người bán trong năm 2017.
--
-- Grain:
-- + SellerProductSummary: Một dòng cho mỗi cặp SellerId - ProductId.
-- + SellerSummary: Một dòng cho mỗi SellerId.
-- + Kết quả cuối cùng: Một dòng tổng hợp toàn bộ người bán.

WITH CompletedOrders2017 AS
(
    SELECT
        order_id AS OrderId
    FROM dbo.orders
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp >= '20170101'
      AND order_purchase_timestamp < '20180101'
),

SellerProductDetails AS
(
    SELECT
        oi.seller_id AS SellerId,
        oi.product_id AS ProductId,
        oi.order_item_id AS OrderItemId,
        oi.price AS Price
    FROM CompletedOrders2017 co
    INNER JOIN dbo.order_items oi
        ON co.OrderId = oi.order_id
),

-- Tổng hợp chỉ số tại cấp người bán - sản phẩm.
SellerProductSummary AS
(
    SELECT
        SellerId,
        ProductId,
        COUNT(OrderItemId) AS TotalOrderItemRows,
        SUM(Price) AS ProductGMV
    FROM SellerProductDetails
    GROUP BY
        SellerId,
        ProductId
),

-- Tổng hợp chỉ số tại cấp người bán.
SellerSummary AS
(
    SELECT
        SellerId,
        COUNT(*) AS TotalUniqueProductsSold,
        SUM(TotalOrderItemRows) AS TotalOrderItemRows,
        SUM(ProductGMV) AS SellerGMV
    FROM SellerProductSummary
    GROUP BY SellerId
),

-- Tính trung vị của từng chỉ số ở cấp người bán.
MedianStats AS
(
    SELECT
        MAX(MedianUniqueProductsSold) AS MedianUniqueProductsPerSeller,
        MAX(MedianOrderItemRows) AS MedianOrderItemRowsPerSeller,
        MAX(MedianGMV) AS MedianGMVPerSeller
    FROM
    (
        SELECT
            PERCENTILE_CONT(0.5) WITHIN GROUP
                (ORDER BY TotalUniqueProductsSold)
                OVER () AS MedianUniqueProductsSold,

            PERCENTILE_CONT(0.5) WITHIN GROUP
                (ORDER BY TotalOrderItemRows)
                OVER () AS MedianOrderItemRows,

            PERCENTILE_CONT(0.5) WITHIN GROUP
                (ORDER BY SellerGMV)
                OVER () AS MedianGMV
        FROM SellerSummary
    ) AS MedianCalculation
)

SELECT
    -- Quy mô hoạt động bán hàng.
    COUNT(*) AS TotalActiveSellers,

    SUM(TotalUniqueProductsSold) AS TotalSellerProductPairs,

    SUM(TotalOrderItemRows) AS TotalOrderItemRows,

    CAST(SUM(SellerGMV) AS DECIMAL(18,2)) AS TotalGMV,

    -- Số sản phẩm khác nhau đã bán trên mỗi người bán.
    CAST(
        AVG(1.0 * TotalUniqueProductsSold)
        AS DECIMAL(18,2)
    ) AS AvgUniqueProductsPerSeller,

    CAST(
        MedianStats.MedianUniqueProductsPerSeller
        AS DECIMAL(18,2)
    ) AS MedianUniqueProductsPerSeller,

    -- Số dòng sản phẩm trên mỗi người bán.
    CAST(
        AVG(1.0 * TotalOrderItemRows)
        AS DECIMAL(18,2)
    ) AS AvgOrderItemRowsPerSeller,

    CAST(
        MedianStats.MedianOrderItemRowsPerSeller
        AS DECIMAL(18,2)
    ) AS MedianOrderItemRowsPerSeller,

    -- GMV trên mỗi người bán.
    CAST(
        AVG(1.0 * SellerGMV)
        AS DECIMAL(18,2)
    ) AS AvgGMVPerSeller,

    CAST(
        MedianStats.MedianGMVPerSeller
        AS DECIMAL(18,2)
    ) AS MedianGMVPerSeller

FROM SellerSummary
CROSS JOIN MedianStats
GROUP BY
    MedianStats.MedianUniqueProductsPerSeller,
    MedianStats.MedianOrderItemRowsPerSeller,
    MedianStats.MedianGMVPerSeller;

