-- Sample data for the "production" database. Runs once, the first time postgres-prod starts.

CREATE TABLE customers (
    id    SERIAL PRIMARY KEY,
    name  TEXT NOT NULL,
    email TEXT NOT NULL
);

CREATE TABLE products (
    id    SERIAL PRIMARY KEY,
    name  TEXT NOT NULL,
    price NUMERIC(8,2) NOT NULL
);

CREATE TABLE orders (
    id          SERIAL PRIMARY KEY,
    customer_id INT REFERENCES customers(id),
    product_id  INT REFERENCES products(id),
    quantity    INT NOT NULL
);

INSERT INTO customers (name, email) VALUES
    ('Asha',  'asha@example.com'),
    ('Ben',   'ben@example.com'),
    ('Chloe', 'chloe@example.com'),
    ('Dev',   'dev@example.com');

INSERT INTO products (name, price) VALUES
    ('Notebook', 4.50),
    ('Pen',      1.25),
    ('Backpack', 39.99);

-- 50 made-up orders so the tables aren't tiny
INSERT INTO orders (customer_id, product_id, quantity)
SELECT (i % 4) + 1, (i % 3) + 1, 1 + (i % 5)
FROM generate_series(1, 50) AS i;
