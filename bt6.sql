
CREATE TABLE products (
    id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    stock INTEGER NOT NULL CHECK (stock >= 0)
);


INSERT INTO products (name, stock) VALUES
('Laptop Dell XPS', 50),
('Monitor Samsung', 100);


CREATE TABLE orders (
    id SERIAL PRIMARY KEY,
    product_id INTEGER REFERENCES products(id),
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    order_status VARCHAR(50) DEFAULT 'Pending'
);

CREATE OR REPLACE FUNCTION update_product_stock()
RETURNS TRIGGER AS $$
DECLARE
    v_product_id INTEGER;
    v_quantity_change INTEGER;
    v_current_stock INTEGER;
BEGIN
    IF (TG_OP = 'INSERT') THEN
        v_product_id := NEW.product_id;
        v_quantity_change := NEW.quantity * (-1); -- Giảm tồn kho

    ELSIF (TG_OP = 'UPDATE') THEN

        IF OLD.product_id <> NEW.product_id THEN
            RAISE EXCEPTION 'Không được phép thay đổi sản phẩm trong đơn hàng đã tạo.';
        END IF;

        v_product_id := NEW.product_id;
        -- Tính toán sự thay đổi: (số lượng cũ - số lượng mới)
        -- Nếu New > Old: v_quantity_change âm (giảm tồn kho)
        -- Nếu New < Old: v_quantity_change dương (tăng tồn kho)
        v_quantity_change := OLD.quantity - NEW.quantity;

    ELSIF (TG_OP = 'DELETE') THEN
        v_product_id := OLD.product_id;
        v_quantity_change := OLD.quantity * 1;

    ELSE
        RETURN NULL;
    END IF;

    SELECT stock INTO v_current_stock
    FROM products
    WHERE id = v_product_id
    FOR UPDATE; -- Khóa dòng để tránh Race Condition

    IF (v_quantity_change < 0) AND (v_current_stock + v_quantity_change < 0) THEN
        RAISE EXCEPTION 'Lỗi tồn kho: Số lượng đặt hàng (%) vượt quá số lượng tồn kho hiện tại (%) cho sản phẩm ID %.',
            ABS(v_quantity_change), v_current_stock, v_product_id;
    END IF;

    UPDATE products
    SET stock = stock + v_quantity_change
    WHERE id = v_product_id;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER inventory_management_trigger
BEFORE INSERT OR UPDATE OR DELETE ON orders
FOR EACH ROW
EXECUTE FUNCTION update_product_stock();

INSERT INTO orders (product_id, quantity) VALUES (1, 5);
SELECT * FROM products WHERE id = 1;

INSERT INTO orders (product_id, quantity) VALUES (1, 50);

UPDATE orders
SET quantity = 2
WHERE id = 1;

SELECT * FROM products WHERE id = 1;

DELETE FROM orders
WHERE id = 1;