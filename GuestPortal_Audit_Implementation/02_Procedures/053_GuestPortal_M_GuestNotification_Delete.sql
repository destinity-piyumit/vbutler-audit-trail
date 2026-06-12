USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_M_GuestNotification_Delete]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @PropertyId INT;

    SELECT @PropertyId = PropertyId
    FROM GuestPortal_GuestNotifications WITH (NOLOCK)
    WHERE Id = @Id;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_GuestNotifications',
        @Id,
        'GP',
        'GPNOTIFY',
        'D',
        -1,
        @PropertyId,
        NULL,
        NULL,
        NULL,
        @Id,
        'GuestNotificationDelete';

    DELETE FROM GuestPortal_GuestNotifications
    WHERE Id = @Id;
END
GO
