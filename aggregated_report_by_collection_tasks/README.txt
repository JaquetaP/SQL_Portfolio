# Author

Pedro Samuel Do Rosário Jaqueta
Linkedln: https://www.linkedin.com/in/pedro-jaqueta-21446a326
GitHub: https://github.com/JaquetaP

# SQL Project: Turning Messy Data into a Clean, Aggregated Report

## 🎯 What This Project Is About

In this project, I tackle a common and tricky data challenge: creating a clean summary report from data that's inherently messy and duplicated. My goal was to write a single, robust SQL query that could consolidate financial information while ensuring that related details (like a list of customers or invoices) were neat, accurate, and free of repetition.

## 📄 The Challenge: Messy Reports and Bad Numbers

Imagine trying to build a financial summary for freight shipments. You join a few tables, and suddenly your report is a mess. A single shipment might appear five times simply because it had five related documents. This creates two huge problems that make any report untrustworthy:

1.  **Your Totals Are Wrong:** If you try to `SUM()` the costs, your final number could be five times higher than it should be. This is a critical error in any business context.
2.  **Your Report Is Unreadable:** A "Payers" column might look like this: `'Client X, Client X, Client X...'`. It’s not just ugly; it's misleading and makes it impossible to get a clear picture of the data.

I wrote this query to fix exactly that.

## 💡 My Approach: A Three-Step Solution

Instead of writing one massive, hard-to-read query, I broke the problem down into three logical steps using Common Table Expressions (CTEs). This approach makes the logic much easier to follow and debug.

**Step 1: Get All the Data in One Place (`UnifiedData`)**
First things first, I needed a single source of truth. This CTE uses `UNION ALL` to pull records from two different sources (you can think of them as "shipping documents" and "internal service orders") and stacks them into one comprehensive dataset to work with.

**Step 2: The "Magic" - Flagging the Duplicates (`NumberedData`)**
This is the heart of the solution. I used the powerful `ROW_NUMBER()` window function to intelligently scan the data. For each individual shipment, it assigns a sequential number (1, 2, 3...) to every associated record. This effectively "flags" the *first time* the query sees a specific payer or invoice. Any duplicates get a number higher than 1.

**Step 3: Aggregate, Clean, and Present (The Final `SELECT`)**
With all the records neatly flagged, the final step becomes straightforward. I grouped all the data by shipment and used `SUM()` to get the correct financial totals. For the text fields, I combined `STRING_AGG` with a simple `CASE` statement that says: *"only add this value to the list IF its row number from the previous step is 1."*

This elegantly filters out all the noise, leaving a clean, comma-separated list and accurate totals.

## ✨ What This Query Showcases

This single query is a great example of several modern and powerful SQL techniques that are essential for any data professional:

* **Common Table Expressions (CTEs):** For writing clean, modular, and readable code.
* **Window Functions:** Using `ROW_NUMBER() OVER (PARTITION BY ...)` to apply logic across a specific subset of data without complex self-joins.
* **Conditional Aggregation:** Combining `STRING_AGG` with `CASE WHEN` to perform smart, rule-based aggregations.
* **`UNION ALL` & `LEFT JOIN`:** The foundational tools for merging and linking datasets from various sources.
* **Problem-Solving:** Demonstrates an ability to understand a business problem and translate it into an efficient and elegant technical solution.

## Schema: Sample Data Model

For this query to run, the database would require a schema similar to the one below:

```sql
-- A simplified table structure to provide context for the query.
CREATE TABLE PickupTasks (
    PickupID INT PRIMARY KEY,
    CreationDate DATE,
    DriverID INT,
    PickupTerminalID INT,
    DeliveryTerminalID INT,
    VehiclePlate1 VARCHAR(10),
    VehiclePlate2 VARCHAR(10)
);

CREATE TABLE ShipmentDocuments (
    ShipmentDocumentID INT PRIMARY KEY,
    PickupID INT,
    PayerID INT,
    EscortCost DECIMAL(10, 2),
    UnloadingCost DECIMAL(10, 2),
    ParkingCost DECIMAL(10, 2)
);

CREATE TABLE Customers (
    CustomerID INT PRIMARY KEY,
    LegalName VARCHAR(255),
    TaxID VARCHAR(20)
);

-- And so on for Drivers, Invoices, etc.