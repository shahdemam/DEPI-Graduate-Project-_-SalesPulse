# Sales Performance Analysis

![Python](https://img.shields.io/badge/Python-pandas%20%7C%20seaborn-3776AB?logo=python&logoColor=white)
![SQL Server](https://img.shields.io/badge/SQL%20Server-T--SQL-CC2927?logo=microsoftsqlserver&logoColor=white)
![Power BI](https://img.shields.io/badge/Power%20BI-Dashboard-F2C811?logo=powerbi&logoColor=black)
![Tableau](https://img.shields.io/badge/Tableau-Dashboard-E97627?logo=tableau&logoColor=white)
https://colab.research.google.com/drive/1JkRZT-u9N80PgQKRCnjzV_KBvNpt3p0w?usp=sharing
An end-to-end data analysis project on **23,603 sales order lines (May 2011 – May 2014)** — from a raw Excel file to a cleaned dataset, a normalized SQL Server database, and interactive dashboards in Power BI and Tableau.
https://colab.research.google.com/drive/1JkRZT-u9N80PgQKRCnjzV_KBvNpt3p0w?usp=sharing
https://drive.google.com/file/d/19NCg1_Y_SJyO4U7P1qsDIklfD6--m35F/view?usp=sharing
https://drive.google.com/drive/folders/1HV3aTunnMmICSn3kpHZBjWRZOTrqHcKS?usp=sharing

> Capstone project — Digital Egypt Pioneers Initiative · Track: Data Analysis

---

## Table of Contents

- [Overview](#overview)
- [Key Findings](#key-findings)
- [Workflow](#workflow)
- [Repository Structure](#repository-structure)
- [Getting Started](#getting-started)
- [Database Schema](#database-schema)
- [Data Dictionary](#data-dictionary)
- [Limitations](#limitations)
- [Team](#team)

---

## Overview

| | |
|---|---|
| **Records** | 23,603 order lines × 22 columns |
| **Orders** | 1,465 orders from 294 customers |
| **Period** | 31 May 2011 – 1 May 2014 |
| **Products** | 250 products · 33 sub-categories · 4 categories |
| **Geography** | 8 territories in 3 territory groups |
| **Sales team** | 10 sales persons |
| **Valid revenue** | ≈ $24.4M (excluding cancelled & rejected orders) |

Each row in the dataset is one **product line inside an order**, not a full order.

**Business questions answered**

- How does revenue change over time?
- Which categories, products and territories drive the most revenue?
- How concentrated is revenue among customers?
- How many orders are cancelled or rejected, and where?
- How do sales persons compare?

---

## Key Findings

| Finding | Result |
|---|---|
| Revenue from **Bikes** | **80.3%** of valid revenue (Accessories: 0.9%) |
| Revenue from **Canada** | **37.4%** (Australia: 4.9%) |
| Customer concentration | The top **20%** of customers generate **71.7%** of revenue |
| Cancelled / rejected lines | **19.0%** of all lines — **27.0%** in Pacific vs **16.7%** in North America |
| Growth | Average monthly revenue in 2013 was about **83% higher** than in 2012 |

> Revenue = `OrderQty × UnitPrice`, computed on valid orders only. Figures describe patterns in this dataset, not causes.

An overview poster is available in [`docs/Sales_Infographic.pdf`](docs/Sales_Infographic.pdf).

---

## Workflow

1. **Python (pandas) — preprocessing**
   Checked quality (no missing values, no duplicates), converted Excel serial dates to real dates, dropped 4 redundant columns, engineered 13 features (e.g. `LineTotal`, `Year`, `DaysToShip`, `IsValidOrder`) and inspected outliers with the IQR method. Outliers were kept — they are genuine large sales.
2. **EDA & visualization (Jupyter notebook)**
   23 charts covering distributions and skewness, order status, monthly and yearly trends, categories and products (Pareto), territories, sales persons, customers (concentration and RFM segmentation), shipping, tax/freight and correlations.
3. **SQL Server**
   Normalized the data into 9 related tables, loaded from CSV with `BULK INSERT` through a staging table, then wrote 23 analytical queries using a flat view, CTEs and window functions (`RANK`, `LAG`, `NTILE`).
4. **Power BI**
   Interactive dashboard built on the cleaned data.
5. **Tableau**
   Dashboard for the executive overview.

---

## Repository Structure

```
.
├── data/
│   ├── Sales (3).xlsx            # original raw data
│   ├── Sales_raw.csv             # raw data, ISO dates, plain numbers (used by SQL)
│   └── sales_cleaned.csv         # cleaned data with engineered features
├── notebooks/
│   └── Sales_Analysis.ipynb      # preprocessing + EDA + visualization
├── sql/
│   └── Sales_Database_FromFile.sql   # schema, BULK INSERT load, 23 queries
├── powerbi/                      # Power BI dashboard (.pbix)
├── tableau/                      # Tableau workbook (.twbx)
├── docs/
│   └── Sales_Infographic.pdf     # project infographic
└── README.md
```

---

## Getting Started

### 1. Notebook

```bash
pip install pandas numpy matplotlib seaborn openpyxl jupyter
jupyter notebook notebooks/Sales_Analysis.ipynb
```

Place the raw Excel file next to the notebook, or change `FILE_PATH` in the first cell. The notebook also writes `sales_cleaned.csv` / `sales_cleaned.xlsx`.

### 2. SQL Server (2017 or later)

1. Copy `Sales_raw.csv` to a folder SQL Server can read, e.g. `C:\Data\`.
2. Open `sql/Sales_Database_FromFile.sql` in SSMS or Azure Data Studio.
3. If needed, edit the path in the `BULK INSERT ... FROM 'C:\Data\Sales_raw.csv'` line.
4. Run the whole script. It creates the staging table, loads the file, builds the 9 tables, creates the `vw_Sales` view and then contains the 23 analysis queries.

Use `Sales_raw.csv` rather than a CSV saved from Excel: Excel adds currency symbols and thousands separators to numbers, which `BULK INSERT` cannot convert.

### 3. Dashboards

Open the files in `powerbi/` and `tableau/` with Power BI Desktop and Tableau Desktop. Publishing to Tableau Public requires the data source to be an **extract**.

---

## Database Schema

```mermaid
erDiagram
    Customer ||--o{ Orders : places
    SalesPerson ||--o{ Orders : handles
    Territory ||--o{ Orders : "belongs to"
    Status ||--o{ Orders : "has"
    Orders ||--|{ OrderDetails : contains
    Product ||--o{ OrderDetails : "sold in"
    ProductSubCategory ||--o{ Product : groups
    ProductCategory ||--o{ ProductSubCategory : groups
```

| Table | Description |
|---|---|
| `Orders` | One row per order: dates, status, customer, sales person, territory |
| `OrderDetails` | One row per product line: quantity, unit price, tax, freight |
| `Customer`, `SalesPerson` | Lookup tables |
| `Territory`, `Status` | Territory name/group and order status |
| `ProductCategory` → `ProductSubCategory` → `Product` | Product hierarchy |

---

## Data Dictionary

| Column | Description |
|---|---|
| `OrderDetailID` | Unique ID of the order line |
| `OrderID` | Order the line belongs to |
| `OrderDate` | Date the order was placed |
| `ShipDate` | Date the order was shipped |
| `DueDate` | Date by which the order is due to be delivered |
| `StatusID`, `Status` | Order status: Approved, In process, Shipped, Backordered, Cancelled, Rejected |
| `CustomerID` | Customer ID |
| `SalesPersonID` | Sales person ID |
| `TerritoryID`, `Territory`, `TerritoryGroup` | Sales territory and its group (North America, Europe, Pacific) |
| `ShipMethodID`, `ShipMethod` | Shipping method (single value in the data, dropped in cleaning) |
| `ProductID`, `Product` | Product ID and name |
| `ProductSubCategory`, `ProductCategory` | Product hierarchy |
| `OrderQty` | Quantity ordered |
| `UnitPrice` | Price per unit |
| `TaxAmt` | Tax amount for the line |
| `Freight` | Freight cost for the line |

---

## Limitations

- **Partial years:** the data starts on 31 May 2011 and ends on 1 May 2014, so 2011 and 2014 are incomplete. Years are compared using average monthly revenue.
- **Few order dates:** orders are recorded on only about 40 distinct dates, mostly around month end, and some months have no orders. Day-of-week analysis is therefore not reliable.
- **Orders only:** there is no cost, profit or delivery-confirmation data, so profitability and late-delivery analysis are not possible.
- **Correlation, not causation:** the results describe patterns in the data and do not prove causes.

---

## Team

**Supervisor:** Karim Bakly

| Name |
|---|
| Shahd |
| Raghd |
| Nermeen |
| Areej |
| Mariam |

*Digital Egypt Pioneers Initiative · 2026*
