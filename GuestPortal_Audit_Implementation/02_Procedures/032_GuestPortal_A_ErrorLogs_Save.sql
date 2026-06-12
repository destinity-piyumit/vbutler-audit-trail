USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_ErrorLogs_Save]
    @Error NVARCHAR(MAX),
    @ErrorSource NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT,
            @AuditUserId INT = -1;

    INSERT INTO GuestPortal_ErrorLogs
    (
        Error,
        ErrorSource
    )
    VALUES
    (
        @Error,
        @ErrorSource
    );

    SET @Id = SCOPE_IDENTITY();

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_ErrorLogs',
        @Id,
        'GP',
        'GPAPI',
        'I',
        @AuditUserId,
        0,
        NULL,
        NULL,
        NULL,
        @Id,
        'GuestPortalErrorLogCreate';
END
GO
