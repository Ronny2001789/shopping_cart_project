-- 1) TABLES

-- Table to store all available products
CREATE TABLE products (
    id INT PRIMARY KEY,            -- Unique identifier for each product
    name VARCHAR(50),              -- Name of the product
    price DECIMAL(10,2)            -- Price of the product (up to 10 digits, 2 decimals)
);

-- Table to store items added to the shopping cart
CREATE TABLE cart (
    productid INT PRIMARY KEY,     -- References a product in the products table
    qty INT CHECK (qty > 0),       -- Quantity of the product in the cart
    FOREIGN KEY (productid) REFERENCES products(id)  -- Ensures the product exists
);

-- Table to store user information
CREATE TABLE users (
    user_id INT PRIMARY KEY,       -- Unique identifier for each user
    username VARCHAR(50)           -- Username of the user
);

-- Table to store order headers (main order information)
CREATE TABLE orderheader (
    orderid SERIAL PRIMARY KEY,    -- Unique order ID, auto-incremented
    user_id INT,                   -- User who placed the order
    orderdate TIMESTAMP DEFAULT CURRENT_TIMESTAMP, -- When the order was placed
    FOREIGN KEY (user_id) REFERENCES users(user_id)  -- Ensures the user exists
);

-- Table to store order details (products in each order)
CREATE TABLE orderdetails (
    orderheaderid INT,             -- References the order in orderheader table
    prodid INT,                    -- References the product in products table
    qty INT CHECK (qty > 0),       -- Quantity of the product in the order
    PRIMARY KEY (orderheaderid, prodid), -- Prevent duplicate product lines in same order
    FOREIGN KEY (orderheaderid) REFERENCES orderheader(orderid),
    FOREIGN KEY (prodid) REFERENCES products(id)
);

-- 2) INSERT INITIAL DATA
INSERT INTO products (id, name, price) VALUES
(1, 'Coke', 10.00),
(2, 'Chips', 5.00)
ON CONFLICT DO NOTHING;

INSERT INTO users (user_id, username) VALUES
(1, 'Arnold'),
(2, 'Sheryl')
ON CONFLICT DO NOTHING;

-- 3) CREATE FUNCTIONS FOR CART OPERATIONS
-- Add item function
CREATE OR REPLACE FUNCTION add_to_cart(p_product_id INT)
RETURNS VOID AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM cart WHERE productid = p_product_id) THEN
        UPDATE cart
        SET qty = qty + 1
        WHERE productid = p_product_id;
    ELSE
        INSERT INTO cart(productid, qty)
        VALUES (p_product_id, 1);
    END IF;
END;
$$ LANGUAGE plpgsql;

-- Remove item function
CREATE OR REPLACE FUNCTION remove_from_cart(p_product_id INT)
RETURNS VOID AS $$
BEGIN
    IF EXISTS (SELECT 1 FROM cart WHERE productid = p_product_id AND qty > 1) THEN
        UPDATE cart
        SET qty = qty - 1
        WHERE productid = p_product_id;
    ELSE
        DELETE FROM cart
        WHERE productid = p_product_id;
    END IF;
END;
$$ LANGUAGE plpgsql;

-- 4) ADD ITEMS TO CART
SELECT add_to_cart(1); -- Coke
SELECT add_to_cart(1); -- Coke again
SELECT add_to_cart(2); -- Chips
SELECT * FROM cart;

-- 5) REMOVE ITEM FROM CART
SELECT remove_from_cart(2); -- Remove one Coke
SELECT * FROM cart;

-- 6) CHECKOUT
-- Step A: Insert into order header (User 2 in this example)
INSERT INTO orderheader (user_id)
VALUES (2)
RETURNING orderid;

-- Step B: Copy cart into orderdetails
INSERT INTO orderdetails (orderheaderid, prodid, qty)
SELECT o.orderid, c.productid, c.qty
FROM cart c
CROSS JOIN (
    SELECT currval(pg_get_serial_sequence('orderheader', 'orderid')) AS orderid
) o;

-- Step C: Clear cart
DELETE FROM cart;

-- 7) PRINT ORDERS
-- 1) Show all orders with details
SELECT oh.orderid,
       oh.orderdate,
       u.username,
       p.name AS product_name,
       od.qty,
       p.price
FROM orderheader oh
JOIN users u ON oh.user_id = u.user_id
JOIN orderdetails od ON oh.orderid = od.orderheaderid
JOIN products p ON od.prodid = p.id
ORDER BY oh.orderid, p.name;

