# Telecom Transactions ETL Project – SSIS

## Project Overview

This project is an ETL pipeline built using SQL Server Integration Services (SSIS). Its main purpose is to process telecom transaction files and load their data into a SQL Server database.

The source files contain telecom events in CSV format, but some records may have missing or invalid values. The package handles these cases during the loading process.

The package performs the following tasks:

- Reads all CSV files from the source folder using a Foreach Loop Container.
- Copies each file to the processed files folder.
- Reads the transaction data from each file.
- Uses the IMSI value to retrieve the subscriber ID from the reference table.
- Replaces missing subscriber IDs with `-99999`.
- Extracts TAC and SNR values from the IMEI.
- Loads valid records into `fact_transaction`.
- Sends rejected records to separate error tables for further checking.

## Architecture

The package is divided into two main parts: Control Flow and Data Flow.

### Control Flow

The Control Flow manages the processing of multiple files.

1. **Foreach Loop Container:** Goes through all CSV files in the source folder.
2. **File System Task:** Copies the current file into the processed files folder.
3. **Data Flow Task:** Reads the file, transforms the records, and loads the data into SQL Server.

### Data Flow

The data moves through the following components:

```text
Flat File Source
       |
       |---- Error Output ----> error_source
       |
       v
Lookup Subscriber ID
       |
       v
Derived Column - Subscriber ID
       |
       v
Derived Column - TAC & SNR
       |
       v
OLE DB Destination
       |
       |---- Error Output ----> error_destination_output
       |
       v
fact_transaction
```

The Lookup component checks whether the IMSI exists in the reference table. If no matching record is found, the transaction continues with a NULL subscriber ID, which is replaced in the next step.

Records that cannot be read correctly or fail during insertion are stored in their corresponding error tables.

## Tech Stack

| Component | Technology |
|---|---|
| ETL Tool | SQL Server Integration Services (SSIS) |
| Development Environment | Visual Studio |
| SSIS Extension | SQL Server Integration Services Projects |
| Database | Microsoft SQL Server Express |
| Database Management | SQL Server Management Studio (SSMS) |
| Connection Provider | MSOLEDBSQL |

## Repository Structure

```text
.
│
├── SQL Queries
│   ├── Create_database.sql
│   └── Seed_dim_imsi.sql
│
├── Load_Data.dtsx
│
├── Source Files
│   ├── 01_clean_data.csv
│   ├── 02_clean_data_with_null.csv
│   ├── 03_sample_data.csv
│   ├── batch_01_file_01.csv
│   ├── batch_01_file_02.csv
│   ├── batch_01_file_03.csv
│   ├── batch_01_file_04.csv
│   ├── batch_01_file_05.csv
│   ├── batch_02_file_01.csv
│   ├── batch_02_file_02.csv
│   ├── batch_02_file_03.csv
│   ├── batch_02_file_04.csv
│   └── batch_02_file_05.csv
│
└── processed files
```

## SSIS Package Design

### Connection Managers

The package uses three connection managers:

| Name | Type | Description |
|---|---|---|
| Source files | Flat File | Reads the current CSV file. Its path changes depending on the file being processed. |
| processed files | File | Specifies the destination folder for copied files. |
| Telecom_Database | OLE DB | Connects to the SQL Server database. |

The database connection is configured as follows:

- Server: `localhost\SQLEXPRESS`
- Database: `SSIS_Telecom_DB`
- Authentication: Windows Authentication

### Variables

The following variables are used to control file processing:

| Variable | Description |
|---|---|
| folder_path | Source folder path, including the trailing backslash. |
| FF_src_file_name | Name of the current file without its extension. |
| file_extention | File extension (`.csv`). |
| full_path | Complete path of the current file. |

The `full_path` variable uses this expression:

```text
@[User::folder_path] + @[User::FF_src_file_name] + @[User::file_extention]
```

### Control Flow Components

**Foreach Loop Container**

The container uses a Foreach File Enumerator to find all files matching `*.csv` in the source folder.

It processes the files one by one and stores the current file name in `FF_src_file_name`.

**File System Task**

Copies the current file from the source folder to the processed files folder. If a file with the same name already exists, it is overwritten.

**Data Flow Task – Load CSV into Database**

This task handles reading, transforming, and loading the transaction records.

### Data Flow Components

| Component | Type | Description |
|---|---|---|
| FF SRC Read Transactions | Flat File Source | Reads transaction records from the pipe-delimited CSV file. |
| Lookup Subscriber ID | Lookup | Matches IMSI values with the reference table. |
| Derived Subscriber_id | Derived Column | Replaces NULL subscriber IDs with `-99999`. |
| Derived Calculate SNR & TAC | Derived Column | Extracts TAC and SNR from the IMEI value. |
| OLE DB Dest load Transactions | OLE DB Destination | Loads records into `fact_transaction`. |
| OLE DB Dest Errors | OLE DB Destination | Stores records rejected during database insertion. |
| Error Source | OLE DB Destination | Stores records that fail while reading the source file. |

### Transformation Logic

**1. Subscriber ID Lookup**

The Lookup component uses the following query:

```sql
SELECT imsi, subscriber_id
FROM dim_imsi_reference;
```

The IMSI column is used to find the matching subscriber ID.

If no match is found, the record continues with a NULL value.

**2. Handling Missing Subscriber IDs**

The Derived Column component replaces NULL values with the default value:

```text
ISNULL(subscriber_id) ? -99999 : subscriber_id
```

**3. Extracting TAC and SNR**

The IMEI value is divided into two parts:

- TAC: First 8 digits.
- SNR: Next 6 digits.

The following expressions are used:

TAC:

```text
(ISNULL(imei) || LEN(imei) < 14) ? "-99999" : SUBSTRING(imei,1,8)
```

SNR:

```text
(ISNULL(imei) || LEN(imei) < 14) ? "-99999" : SUBSTRING(imei,9,6)
```

If the IMEI is missing or contains fewer than 14 characters, both values are set to `-99999`.

**4. Loading the Data**

The OLE DB Destination loads the transformed records into:

`[dbo].[fact_transaction]`

The destination uses Fast Load with the following options:

- TABLOCK
- CHECK_CONSTRAINTS

The error disposition is set to Redirect Row, allowing rejected records to be sent to `error_destination_output`.

### Error Handling

The package handles errors in two different stages:

| Error Table | Purpose |
|---|---|
| error_source | Stores records that fail during source file reading. |
| error_destination_output | Stores records rejected by the SQL Server destination. |

This allows failed records to be kept for investigation instead of being completely lost.

### Business Rules

| Scenario | Result |
|---|---|
| IMSI does not exist in the reference table | subscriber_id = -99999 |
| IMEI is NULL | TAC and SNR = -99999 |
| IMEI contains fewer than 14 characters | TAC and SNR = -99999 |
| Required database values are missing | Row is redirected to error_destination_output |
| Data cannot be read correctly from the source file | Row is redirected to error_source |

## Data Model

### 1. fact_transaction

This is the main fact table where successfully processed transactions are stored.

| Column | Data Type | Description |
|---|---|---|
| id | int identity | Primary key |
| transaction_id | int | Original transaction ID from the source file |
| imsi | varchar(9) | Subscriber IMSI |
| subscriber_id | int | Subscriber ID retrieved from the reference table |
| tac | varchar(10) | First 8 digits of the IMEI |
| snr | varchar(10) | Serial number extracted from the IMEI |
| imei | varchar(20) | Device IMEI |
| cell | int | Cell tower ID |
| lac | int | Location Area Code |
| event_type | varchar(1) | Type of network event |
| event_ts | datetime | Event timestamp |

### 2. dim_imsi_reference

This table contains the IMSI values and their corresponding subscriber IDs. It is used by the Lookup component during the ETL process.

| Column | Data Type | Description |
|---|---|---|
| id | int identity | Primary key |
| imsi | varchar(9) | IMSI value |
| subscriber_id | int | Subscriber identifier |

### 3. error_destination_output

This table stores records that fail during insertion into the main fact table.

It also contains SSIS error information to help identify the reason for rejection.

| Column | Data Type |
|---|---|
| id | int |
| transaction_id | int |
| imsi | varchar(9) |
| imei | varchar(20) |
| cell | int |
| lac | int |
| event_type | varchar(1) |
| event_ts | datetime |
| tac | varchar(10) |
| snr | varchar(10) |
| ErrorCode | int |
| ErrorColumn | int |

### 4. error_source

This table is used for records that fail during the source reading stage.

| Column | Data Type |
|---|---|
| id | int identity |
| Flat File Source Error Output Column | varchar(max) |
| ErrorCode | int |
| ErrorColumn | int |

## Source Data

All input files use the pipe (`|`) delimiter and contain the following columns:

```text
id | imsi | imei | cell | lac | event_type | event_ts
```

The project includes different files to test the package with various data conditions.

| File | Purpose |
|---|---|
| 01_clean_data.csv | Contains normal and well-formatted records. |
| 02_clean_data_with_null.csv | Contains missing values to test NULL handling. |
| 03_sample_data.csv | Contains incorrect values and incomplete records. |
| batch_01_file_01–05.csv | First group of transaction files. |
| batch_02_file_01–05.csv | Second group of transaction files. |

The sample files help test how the package handles both valid and invalid transaction data.

## Getting Started

### Prerequisites

Before running the project, make sure you have:

- Microsoft SQL Server Express.
- Visual Studio.
- SQL Server Integration Services Projects extension.
- SQL Server Management Studio (SSMS), recommended.

### Database Setup

First, create the database and its tables.

Run the SQL scripts in the following order:

**1. Create_database.sql**

Creates `SSIS_Telecom_DB` and the required tables:

- fact_transaction
- error_destination_output
- error_source
- dim_imsi_reference

**2. Seed_dim_imsi.sql**

Populates the `dim_imsi_reference` table with IMSI and subscriber ID values.

### Package Configuration

Open `Load_Data.dtsx` in Visual Studio.

Before running the package, update the following settings:

1. Set `User::folder_path` to the location of your Source Files folder. Make sure the path ends with `\`.
2. Update the folder path in the Foreach Loop Container.
3. Set the destination path of the processed files connection manager.
4. Check the `Telecom_Database` connection manager and update the SQL Server instance if necessary.

## Running the Package

After completing the database setup and updating the connection paths, run the package from Visual Studio by clicking Start.

The package will process the CSV files one by one, apply the required transformations, and load the results into the database.

It can also be deployed to the SSIS Catalog and executed through SSMS.

### Checking the Results

Use the following SQL queries to check the results after execution.

**Number of successfully loaded transactions:**

```sql
SELECT COUNT(*)
FROM fact_transaction;
```

**Number of rejected destination records:**

```sql
SELECT COUNT(*)
FROM error_destination_output;
```

**Number of source reading errors:**

```sql
SELECT COUNT(*)
FROM error_source;
```

**Number of records with an unknown subscriber:**

```sql
SELECT COUNT(*)
FROM fact_transaction
WHERE subscriber_id = -99999;
```

## Known Limitations & Future Improvements

The package currently uses local folder paths and a fixed SQL Server connection, so these settings need to be updated when running the project on another machine.

Possible improvements include:

- Using package parameters for file paths and connection settings.
- Adding execution logs to monitor package runs.
- Improving error reporting and tracking.
- Adding more validation rules for incoming transaction data.

---

**End of Project Documentation**
