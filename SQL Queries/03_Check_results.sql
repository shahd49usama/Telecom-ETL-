use SSIS_Telecom_DB;
go

select * from dbo.fact_transaction;

select * from dbo.dim_imsi_reference;

select * from dbo.error_destination_output;

select * from dbo.error_source;

select count(*) as fact_count from dbo.fact_transaction;

select count(*) as rejected_count from dbo.error_destination_output;

select count(*) as source_error_count from dbo.error_source;

select count(*) as unknown_subscriber_count
from dbo.fact_transaction
where subscriber_id = -99999;
