create database SSIS_Telecom_DB;
go

use SSIS_Telecom_DB;
go

create table dbo.fact_transaction (
    id int identity(1,1) primary key,
    transaction_id int not null,
    imsi varchar(9) not null,
    subscriber_id int not null,
    tac varchar(8) not null,
    snr varchar(6) not null,
    imei varchar(20) null,
    cell int not null,
    lac int not null,
    event_type varchar(1) null,
    event_ts datetime not null
);

create table dbo.error_destination_output (
    id int,
    imsi varchar(9),
    imei varchar(20),
    cell int,
    lac int,
    event_type varchar(1),
    event_ts datetime,
    tac varchar(8),
    snr varchar(6),
    file_name varchar(255),
    ErrorCode int,
    ErrorColumn int
);

create table dbo.error_source (
    id int identity(1,1) primary key,
    [Flat File Source Error Output Column] varchar(max),
    file_name varchar(255),
    ErrorCode int,
    ErrorColumn int
);
