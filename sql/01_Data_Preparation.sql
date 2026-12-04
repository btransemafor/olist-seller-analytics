
/*
===============================================================================
DỰ ÁN   : Olist Seller Growth & Retention Analysis
TỆP     : 01_Data_Preparation.sql
MỤC ĐÍCH: Kiểm tra dữ liệu nguồn và chuẩn bị các VIEW/TABLE dùng chung
           cho quá trình phân tích và báo cáo.
GIAI ĐOẠN: 2017-01-01 đến 2017-12-31 (trừ khi có ghi chú khác)
DATABASE: OlistDB
===============================================================================

THỨ TỰ THỰC HIỆN
1. Chạy tệp này trước tiên.
2. Kiểm tra và xác nhận kết quả kiểm tra chất lượng dữ liệu.
3. Chỉ tạo các đối tượng reporting dùng chung tại đây khi chúng
   thực sự cần thiết cho nhiều phần phân tích.

LƯU Ý
- Các bảng dữ liệu nguồn được lưu trong schema dbo.
- Giữ nguyên dữ liệu nguồn, không chỉnh sửa trực tiếp.
- Sử dụng các đơn hàng có trạng thái 'delivered' làm định nghĩa
  đơn hàng hoàn tất trong phạm vi dự án.
- Sử dụng khoảng thời gian dạng nửa mở:
  >= '20170101' AND < '20180101'.
*/

USE OlistDB;
GO

/* ---------------------------------------------------------------------------
   1. KIỂM TRA DỮ LIỆU NGUỒN (SOURCE DATA VALIDATION)
--------------------------------------------------------------------------- */

-- Kiểm tra tổng số dòng của các bảng dữ liệu nguồn được sử dụng trong dự án.
SELECT 'orders' AS TableName, COUNT(*) AS TotalRows
FROM dbo.orders

UNION ALL

SELECT 'order_items', COUNT(*)
FROM dbo.order_items

UNION ALL

SELECT 'sellers', COUNT(*)
FROM dbo.sellers;


-- Kiểm tra phân bố đơn hàng theo từng trạng thái.
SELECT
    order_status,
    [TotalOrdersByStatus] = COUNT(DISTINCT order_id),
    [Percentage] = CAST(
        COUNT(DISTINCT order_id) * 100.0
        / SUM(COUNT(*)) OVER ()
        AS DECIMAL(10,2)
    )
FROM dbo.orders
GROUP BY order_status
ORDER BY [TotalOrdersByStatus] DESC;


-- Kiểm tra thời điểm đặt hàng sớm nhất và muộn nhất trong dữ liệu.
SELECT
    MIN(order_purchase_timestamp) AS FirstOrderDate,
    MAX(order_purchase_timestamp) AS LastOrderDate,
    COUNT(DISTINCT order_id) AS TotalOrders
FROM dbo.orders;


-- Kiểm tra số lượng đơn hàng không có sản phẩm trong bảng order_items.
SELECT COUNT(DISTINCT order_id) AS OrdersWithoutItems
FROM dbo.orders
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.order_items
    WHERE orders.order_id = order_items.order_id
);


/* ---------------------------------------------------------------------------
   2. ĐỊNH NGHĨA NGHIỆP VỤ (BUSINESS DEFINITIONS)
--------------------------------------------------------------------------- */

-- 1. Đơn hàng hoàn tất (Completed Order)
--    Một đơn hàng được xem là hoàn tất khi order_status = 'delivered'.
--    Đây là quy ước phân tích dựa trên trạng thái đơn hàng trong bộ dữ liệu.

-- 2. Giai đoạn phân tích (Analysis Period)
--    Giai đoạn phân tích chính: Năm 2017.
--    Điều kiện lọc theo thời điểm đặt hàng:
--    >= '20170101' AND < '20180101'.

-- 3. Người bán hoạt động (Active Seller)
--    Người bán được xem là hoạt động trong một tháng nếu có ít nhất
--    một đơn hàng chứa sản phẩm của người bán được giao thành công
--    trong tháng đó.
--    Thời điểm xác định hoạt động: order_purchase_timestamp.

-- 4. Đơn hàng của người bán (Seller-Order)
--    Là một cặp duy nhất gồm (seller_id, order_id).
--    Mỗi seller-order thể hiện một người bán tham gia vào
--    một đơn hàng trên sàn thương mại điện tử.

-- 5. Phân biệt đơn hàng trên sàn và đơn hàng của người bán
--    Một đơn hàng trên sàn có thể chứa sản phẩm từ nhiều người bán.
--    Vì vậy, một đơn hàng trên sàn có thể tạo ra nhiều seller-order.
--    Không đồng nhất seller-order với số lượng đơn hàng duy nhất trên sàn.

-- 6. Tổng giá trị hàng hóa của người bán (Seller GMV)
--    Được tính bằng tổng giá trị sản phẩm đã bán:
--    SUM(order_items.price).
--    Không bao gồm phí vận chuyển (freight_value).

-- 7. Danh mục sản phẩm đã phát sinh giao dịch (Observed Product Portfolio)
--    Là số lượng sản phẩm riêng biệt có liên kết với người bán
--    trong bảng order_items.
--    Chỉ phản ánh các sản phẩm đã xuất hiện trong giao dịch,
--    không đại diện cho toàn bộ danh mục sản phẩm người bán đăng bán
--    trên sàn thương mại điện tử.


/* ---------------------------------------------------------------------------
   3. CÁC ĐỐI TƯỢNG BÁO CÁO DÙNG CHUNG (REUSABLE REPORTING OBJECTS)
--------------------------------------------------------------------------- */

-- Tạo schema reporting nếu schema này chưa tồn tại.
IF SCHEMA_ID('reporting') IS NULL
BEGIN
    EXEC('CREATE SCHEMA reporting');
END;
GO

-- Quy ước đặt tên:
-- reporting.vw_SellerPerformance2017


