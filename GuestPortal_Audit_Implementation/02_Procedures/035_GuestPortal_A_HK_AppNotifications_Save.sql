USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_HK_AppNotifications_Save]
    @Title NVARCHAR(500),
    @Message NVARCHAR(MAX),
    @PropertyId INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id INT,
            @AuditUserId INT = -1;

    INSERT INTO HK_AppNotifications
    (
        [ClientId],
        [DepartmentId],
        [Title],
        [Message],
        [CreatedDate],
        [ExpirationDate],
        [IsActive],
        [Priority],
        [NotificationType],
        [CreatedBy],
        [PropertyId]
    )
    VALUES
    (
        0,
        2454,
        @Title,
        @Message,
        GETDATE(),
        GETDATE(),
        1,
        1,
        'vButler',
        1,
        @PropertyId
    );

    SET @Id = SCOPE_IDENTITY();

    EXEC HotelResWeb_AuditTail_WriteToLog
        'HK_AppNotifications',
        @Id,
        'GP',
        'GPNOTIFY',
        'I',
        @AuditUserId,
        @PropertyId,
        NULL,
        NULL,
        NULL,
        @Id,
        'HousekeepingAppNotificationCreate';
END
GO
