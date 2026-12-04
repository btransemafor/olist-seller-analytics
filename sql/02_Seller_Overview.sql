
/*
===============================================================================
DU AN    : Olist Seller Growth & Retention Analysis
FILE     : 02_Seller_Overview.sql
MUC DICH : Tim hieu quy mo va tinh hinh hoat dong cua nguoi ban.
GIAI DOAN: 01/01/2017 - 31/12/2017
===============================================================================

CAC CAU HOI KINH DOANH

Q1. Co bao nhieu nguoi ban duoc ghi nhan trong bo du lieu?
Q2. Co bao nhieu nguoi ban hoan thanh it nhat mot don hang trong nam 2017?
Q3. Ty le nguoi ban co hoat dong giao dich trong nam 2017 la bao nhieu?
Q4. So luong nguoi ban hoat dong hang thang thay doi nhu the nao trong nam 2017?

CAC CHI SO PHAN TICH

- Tong so nguoi ban trong bo du lieu (Sellers in Dataset)
- So nguoi ban hoat dong trong nam 2017 (Active Sellers 2017)
- Ty le hoat dong cua nguoi ban (Seller Activity Rate)
- So nguoi ban hoat dong theo thang (Monthly Active Sellers)

NGUON DU LIEU

- dbo.sellers
- dbo.orders
- dbo.order_items

GIOI HAN DU LIEU

- Bang sellers khong co thong tin ngay dang ky cua nguoi ban.
- Khong the xac dinh tong so nguoi ban da dang ky tinh den ngay 31/12/2017.
- Seller Activity Rate la ty le mo ta, lay tong so seller trong bo du lieu
  lam mau so; khong phai ty le chuyen doi tu dang ky sang hoat dong.
- Xu huong nguoi ban hoat dong theo thang khong duoc dien giai la xu huong
  thu hut nguoi ban moi.
===============================================================================
*/

USE OlistDB;
GO


/* ---------------------------------------------------------------------------
   Q1. TONG SO NGUOI BAN TRONG BO DU LIEU
--------------------------------------------------------------------------- */

-- Dem so nguoi ban duy nhat duoc ghi nhan trong bang sellers.

SELECT
    COUNT(DISTINCT seller_id) AS TotalSellersInDataset
FROM dbo.sellers;


/* ---------------------------------------------------------------------------
   Q2. SO NGUOI BAN HOAT DONG TRONG NAM 2017
--------------------------------------------------------------------------- */

-- Dinh nghia:
-- Nguoi ban duoc xem la hoat dong neu co it nhat mot don hang da giao
-- (delivered) trong nam 2017.

WITH CompletedOrders2017 AS
(
    -- Buoc 1: Lay cac don hang da giao trong nam 2017.
    SELECT
        order_id
    FROM dbo.orders
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp >= '20170101'
      AND order_purchase_timestamp < '20180101'
),

ActiveSellers2017 AS
(
    -- Buoc 2: Xac dinh cac nguoi ban co san pham trong cac don hang tren.
    -- DISTINCT dam bao moi nguoi ban chi duoc dem mot lan.
    SELECT DISTINCT
        oi.seller_id
    FROM dbo.order_items oi
    INNER JOIN CompletedOrders2017 co
        ON oi.order_id = co.order_id
)

-- Buoc 3: Dem tong so nguoi ban hoat dong trong nam 2017.
SELECT
    COUNT(*) AS TotalActiveSellers2017
FROM ActiveSellers2017;


/* ---------------------------------------------------------------------------
   Q3. TY LE HOAT DONG CUA NGUOI BAN TRONG NAM 2017
--------------------------------------------------------------------------- */

-- Tu so:
-- So nguoi ban co it nhat mot don hang da giao trong nam 2017.
--
-- Mau so:
-- Tong so nguoi ban duoc ghi nhan trong bang dbo.sellers.
--
-- Cong thuc:
-- Seller Activity Rate = (Active Sellers / Sellers in Dataset) * 100
--
-- Luu y:
-- Day la ty le mo ta muc do hoat dong giao dich trong bo du lieu,
-- khong phai ty le chuyen doi tu dang ky sang hoat dong.

WITH CompletedOrders2017 AS
(
    SELECT
        order_id
    FROM dbo.orders
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp >= '20170101'
      AND order_purchase_timestamp < '20180101'
),

ActiveSellers2017 AS
(
    SELECT DISTINCT
        oi.seller_id
    FROM dbo.order_items oi
    INNER JOIN CompletedOrders2017 co
        ON oi.order_id = co.order_id
)

SELECT
    (
        SELECT COUNT(DISTINCT seller_id)
        FROM dbo.sellers
    ) AS TotalSellersInDataset,

    (
        SELECT COUNT(*)
        FROM ActiveSellers2017
    ) AS TotalActiveSellers2017,

    CAST(
        (
            SELECT COUNT(*) * 100.0
            FROM ActiveSellers2017
        )
        /
        NULLIF(
            (
                SELECT COUNT(DISTINCT seller_id)
                FROM dbo.sellers
            ),
            0
        )
        AS DECIMAL(10,2)
    ) AS SellerActivityRate2017;


/* ---------------------------------------------------------------------------
   Q4. SO NGUOI BAN HOAT DONG THEO THANG TRONG NAM 2017
--------------------------------------------------------------------------- */

-- Dinh nghia:
-- Nguoi ban duoc xem la hoat dong trong mot thang neu co it nhat mot
-- don hang da giao trong thang do.
--
-- Grain:
-- Moi dong ket qua dai dien cho mot thang.
--
-- Luu y:
-- Chi hien thi cac thang co phat sinh hoat dong giao dich.

WITH CompletedOrders2017 AS
(
    -- Buoc 1: Lay cac don hang da giao trong nam 2017
    -- va chuan hoa ngay dat hang ve ngay dau tien cua thang.
    SELECT
        order_id,

        DATEFROMPARTS(
            YEAR(order_purchase_timestamp),
            MONTH(order_purchase_timestamp),
            1
        ) AS OrderMonth

    FROM dbo.orders
    WHERE order_status = 'delivered'
      AND order_purchase_timestamp >= '20170101'
      AND order_purchase_timestamp < '20180101'
),

MonthlyActiveSellers AS
(
    -- Buoc 2: Xac dinh nguoi ban co giao dich trong tung thang.
    -- Moi seller chi xuat hien mot lan trong moi thang.
    SELECT DISTINCT
        oi.seller_id,
        co.OrderMonth
    FROM dbo.order_items oi
    INNER JOIN CompletedOrders2017 co
        ON oi.order_id = co.order_id
), 
MonthlySellerSummary AS
(
    -- Bước 3: Tổng hợp số người bán hoạt động theo tháng
    -- và lấy số lượng của tháng liền trước.
    SELECT
        OrderMonth,
        COUNT(*) AS TotalActiveSellers,
        LAG(COUNT(*)) OVER (
            ORDER BY OrderMonth
        ) AS PreviousMonthActiveSellers
    FROM MonthlyActiveSellers
    GROUP BY OrderMonth
)
-- Tinh muc do tang truong 
SELECT OrderMonth, 
       TotalActiveSellers,
       PreviousMonthActiveSellers, 
       TotalActiveSellers - PreviousMonthActiveSellers AS ActiveSellerChange,
       [ActiveSellerGrowthRate] = 
      CAST(
      ([TotalActiveSellers] - PreviousMonthActiveSellers)*100 / NULLIF([PreviousMonthActiveSellers],0) AS decimal(10,2))

FROM MonthlySellerSummary

