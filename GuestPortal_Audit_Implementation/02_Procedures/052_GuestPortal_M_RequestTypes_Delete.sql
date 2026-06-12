USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_M_RequestTypes_Delete]
    @Id INT,
    @Code NVARCHAR(10)
AS
BEGIN
    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_RequestTypes',
        @Id,
        'GP',
        'GPCONFIG',
        'D',
        -1,
        0,
        NULL,
        NULL,
        NULL,
        @Id,
        'RequestTypeDelete';

    DELETE FROM GuestPortal_RequestTypes
    WHERE Id = @Id
      AND Code = @Code;
END
GO
