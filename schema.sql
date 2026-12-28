-- PostgreSQL Schema for Project 7: AI Customer Support & CRM Automation
-- Run this in Supabase SQL Editor (or any PostgreSQL database) before importing the n8n workflow.

-- 1. Customers table (1 unique profile per email)
CREATE TABLE IF NOT EXISTS customers (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    email VARCHAR(255) NOT NULL,
    CONSTRAINT unique_customers_email UNIQUE (email)
);

-- 2. Customer Complaints table (1-to-Many linked to customers.id)
CREATE TABLE IF NOT EXISTS customer_complaints (
    id SERIAL PRIMARY KEY,
    customer_id INT REFERENCES customers(id),
    customer_name VARCHAR(255) NOT NULL,
    message TEXT NOT NULL,
    priority VARCHAR(50) NOT NULL,
    status VARCHAR(50) DEFAULT 'OPEN',
    created_at TIMESTAMP DEFAULT NOW()
);

-- Example reporting query: view all complaints joined with customer email
-- SELECT
--     cc.id AS complaint_id,
--     c.name AS customer_name,
--     c.email AS customer_email,
--     cc.message,
--     cc.priority,
--     cc.status,
--     cc.created_at
-- FROM customer_complaints cc
-- JOIN customers c ON cc.customer_id = c.id
-- ORDER BY cc.created_at DESC;
