/***************************************************************************************************
*
* Project: aggregated report by pick-up tasks
* Author: Pedro Jaqueta
*
* Description:
* The query groups rows by pick-up ID, summing the numerical values and concatenating the 
* unique text descriptions for each group, ensuring that each name appears only once, even if
* it was present in multiple rows of the original data
*
* Key Challenges Addressed:
* - Data is fragmented across different tables with similar but distinct structures.
* - A single pick-up task can be associated with multiple payers, invoices, or documents,
* leading to row duplication in simple joins.
*
* Solution:
* 1.  A CTE (`UnifiedData`) uses UNION ALL to merge records from both sources.
* 2.  A second CTE (`NumberedData`) leverages the ROW_NUMBER() window function to identify and
* flag duplicate entries for payers, company names, and invoices within the same pick-up task.
* 3.  The final SELECT statement aggregates the financial data (SUM) and uses STRING_AGG with
* a CASE statement to concatenate the deduplicated identifiers into a clean, comma-separated list.
*
* Key SQL Techniques Demonstrated:
* - Common Table Expressions (CTEs) for modularity.
* - UNION ALL for data source consolidation.
* - Advanced JOINs (LEFT, OUTER).
* - Window Functions (ROW_NUMBER) for complex deduplication logic.
* - Conditional Aggregation (STRING_AGG with CASE WHEN).
* - Data type casting and handling.
*
***************************************************************************************************/

WITH UnifiedData AS (
    -- Section 1: Data from primary shipping documents
    SELECT
        tasks.PickupID,
        CAST(tasks.CreationDate AS DATE) AS PickupDate,
        docs.EscortCost,
        docs.UnloadingCost,
        docs.ParkingCost,
        CAST(docs.PayerID AS VARCHAR(MAX)) AS PayerID,
        customers.LegalName AS PayerName,
        customers.TaxID,
        tasks.VehiclePlate1,
        tasks.VehiclePlate2,
        drivers.DriverName,
        pickup_terminals.LegalName AS PickupTerminal,
        delivery_terminals.LegalName AS DeliveryTerminal,
        -- Unify invoice ID, handling cases where it might come from a different source
        (CASE WHEN invoices.SourceSystem = 'T' THEN invoices.InvoiceID ELSE CAST(docs.InvoiceID_Legacy AS VARCHAR(10)) END) AS InvoiceID
    FROM
        ShipmentDocuments AS docs
        LEFT JOIN DocumentMappings AS map ON docs.ShipmentDocumentID = map.SourceDocumentID AND map.DocumentType = 'ShippingDoc'
        LEFT JOIN Customers AS customers ON docs.PayerID = customers.CustomerID
        LEFT JOIN PickupTasks AS tasks ON tasks.PickupID = docs.PickupID
        LEFT JOIN Drivers AS drivers ON tasks.DriverID = drivers.DriverID
        LEFT JOIN Customers AS pickup_terminals ON tasks.PickupTerminalID = pickup_terminals.CustomerID
        LEFT JOIN Customers AS delivery_terminals ON tasks.DeliveryTerminalID = delivery_terminals.CustomerID
        LEFT JOIN Invoices AS invoices ON CAST(docs.InvoiceID_Legacy AS VARCHAR(10)) = CAST(invoices.InvoiceID AS VARCHAR(10)) AND invoices.InstallmentNumber = 1

    UNION ALL

    -- Section 2: Data from internal service orders
    SELECT
        tasks.PickupID,
        CAST(tasks.CreationDate AS DATE) AS PickupDate,
        orders.EscortCost,
        orders.UnloadingCost,
        orders.ParkingCost,
        CAST(orders.PayerID AS VARCHAR(MAX)) AS PayerID,
        customers.LegalName AS PayerName,
        customers.TaxID,
        tasks.VehiclePlate1,
        tasks.VehiclePlate2,
        drivers.DriverName,
        pickup_terminals.LegalName AS PickupTerminal,
        delivery_terminals.LegalName AS DeliveryTerminal,
        (CASE WHEN invoices.SourceSystem = 'T' THEN invoices.InvoiceID ELSE CAST(notes.InvoiceID_Legacy AS VARCHAR(10)) END) AS InvoiceID
    FROM
        ServiceOrders AS orders
        LEFT JOIN DocumentMappings AS map ON orders.OrderID = map.SourceDocumentID AND map.DocumentType = 'ServiceOrder'
        LEFT JOIN Customers AS customers ON orders.PayerID = customers.CustomerID
        LEFT JOIN PickupTasks AS tasks ON tasks.PickupID = orders.PickupID
        LEFT JOIN Drivers AS drivers ON tasks.DriverID = drivers.DriverID
        LEFT JOIN Customers AS pickup_terminals ON tasks.PickupTerminalID = pickup_terminals.CustomerID
        LEFT JOIN Customers AS delivery_terminals ON tasks.DeliveryTerminalID = delivery_terminals.CustomerID
        LEFT JOIN FiscalNotes AS notes ON notes.SourceDocumentID = orders.SourceNoteID AND notes.DocumentType = 'FiscalNote'
        LEFT JOIN Invoices AS invoices ON CAST(notes.InvoiceID AS VARCHAR(10)) = CAST(invoices.InvoiceID AS VARCHAR(10)) AND invoices.InstallmentNumber IS NULL

),
NumberedData AS (
    -- Use window functions to assign a row number to each record within a pick-up task.
    -- This allows us to later select only the first occurrence (rn = 1) of duplicated text fields.
    SELECT
        *,
        ROW_NUMBER() OVER(PARTITION BY PickupID, PickupDate, PickupTerminal, DeliveryTerminal, DriverName, VehiclePlate1, VehiclePlate2, PayerID ORDER BY PickupID) as rn_Payer,
        ROW_NUMBER() OVER(PARTITION BY PickupID, PickupDate, PickupTerminal, DeliveryTerminal, DriverName, VehiclePlate1, VehiclePlate2, PayerName ORDER BY PickupID) as rn_PayerName,
        ROW_NUMBER() OVER(PARTITION BY PickupID, PickupDate, PickupTerminal, DeliveryTerminal, DriverName, VehiclePlate1, VehiclePlate2, InvoiceID ORDER BY PickupID) as rn_Invoice
    FROM
        UnifiedData
    WHERE
        PickupID IS NOT NULL AND PickupDate IS NOT NULL
)
-- Final Aggregation: Group by the pick-up task and aggregate the results.
SELECT
    PickupID,
    PickupDate,
    PickupTerminal,
    DeliveryTerminal,
    DriverName,
    VehiclePlate1,
    VehiclePlate2,
    -- Sum the costs from all related documents for the pick-up
    SUM(EscortCost) AS TotalEscortCost,
    SUM(UnloadingCost) AS TotalUnloadingCost,
    SUM(ParkingCost) AS TotalParkingCost,
    -- Use STRING_AGG on the deduplicated fields to create a clean, comma-separated list.
    STRING_AGG(CASE WHEN rn_Payer = 1 THEN PayerID ELSE NULL END, ', ') AS PayerIDs,
    STRING_AGG(CASE WHEN rn_PayerName = 1 THEN PayerName ELSE NULL END, ', ') AS PayerNames,
    STRING_AGG(CASE WHEN rn_PayerName = 1 THEN TaxID ELSE NULL END, ', ') AS TaxIDs,
    STRING_AGG(CASE WHEN rn_Invoice = 1 THEN InvoiceID ELSE NULL END, ', ') AS InvoiceIDs
FROM
    NumberedData
GROUP BY
    PickupID,
    PickupDate,
    PickupTerminal,
    DeliveryTerminal,
    DriverName,
    VehiclePlate1,
    VehiclePlate2
ORDER BY
    PickupID DESC;