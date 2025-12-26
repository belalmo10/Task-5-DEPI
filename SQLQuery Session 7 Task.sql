-- Customer activity log
CREATE TABLE sales.customer_log (
    log_id INT IDENTITY(1,1) PRIMARY KEY,
    customer_id INT,
    action VARCHAR(50),
    log_date DATETIME DEFAULT GETDATE()
);

-- Price history tracking
CREATE TABLE production.price_history (
    history_id INT IDENTITY(1,1) PRIMARY KEY,
    product_id INT,
    old_price DECIMAL(10,2),
    new_price DECIMAL(10,2),
    change_date DATETIME DEFAULT GETDATE(),
    changed_by VARCHAR(100)
);

-- Order audit trail
CREATE TABLE sales.order_audit (
    audit_id INT IDENTITY(1,1) PRIMARY KEY,
    order_id INT,
    customer_id INT,
    store_id INT,
    staff_id INT,
    order_date DATE,
    audit_timestamp DATETIME DEFAULT GETDATE()
);

--1
CREATE NONCLUSTERED INDEX IX_Customers_Email
ON sales.customers (email);

--2
CREATE NONCLUSTERED INDEX IX_Products_Category_Brand
ON production.products (category_id, brand_id);

--3
CREATE NONCLUSTERED INDEX IX_Orders_OrderDate
ON sales.orders (order_date)
INCLUDE (customer_id, store_id, order_status);

--4
CREATE TRIGGER trg_Customer_Insert_Log
ON sales.customers
AFTER INSERT
AS
BEGIN
    INSERT INTO sales.customer_log (customer_id, action)
    SELECT customer_id, 'Customer Created'
    FROM inserted;
END;

--5
CREATE TRIGGER trg_Product_Price_Update
ON production.products
AFTER UPDATE
AS
BEGIN
    IF UPDATE(list_price)
BEGIN
    INSERT INTO production.price_history(product_id, old_price, new_price, changed_by)
    SELECT d.product_id,d.list_price,i.list_price,SYSTEM_USER
    FROM deleted d JOIN inserted i ON d.product_id = i.product_id
    WHERE d.list_price <> i.list_price;
END
END;

--6
CREATE TRIGGER trg_Category_Prevent_Delete
ON production.categories
INSTEAD OF DELETE
AS
BEGIN
    IF EXISTS (
    SELECT 1
    FROM production.products p JOIN deleted d ON p.category_id = d.category_id)
    BEGIN
        RAISERROR ('Cannot delete category: products exist in this category.',16,1);
    RETURN;
END
DELETE FROM production.categories
WHERE category_id IN (SELECT category_id FROM deleted);
END;

--7
CREATE TRIGGER trg_OrderItem_Insert_UpdateStock
ON sales.order_items
AFTER INSERT
AS
BEGIN
    UPDATE s
    SET s.quantity = s.quantity - i.quantity
    FROM production.stocks s JOIN inserted i ON s.product_id = i.product_id;
END;

--8
CREATE TRIGGER trg_Order_Audit
ON sales.orders
AFTER INSERT
AS
BEGIN
    INSERT INTO sales.order_audit (order_id, customer_id, store_id, staff_id, order_date)
    SELECT order_id,customer_id,store_id,staff_id,order_date
    FROM inserted;
END;
