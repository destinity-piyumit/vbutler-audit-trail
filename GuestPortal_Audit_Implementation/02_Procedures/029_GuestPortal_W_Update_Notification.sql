USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_Update_Notification]
    @PropertyId INT,
    @Id NVARCHAR(MAX)
AS
BEGIN
    DECLARE @NotificationId INT,
            @ReservationNo NVARCHAR(50),
            @ReservationHeaderId INT,
            @RoomId INT,
            @GuestProfileId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    SELECT TOP 1
        @NotificationId = Id,
        @ReservationNo = ReservationNo,
        @ReservationHeaderId = ReservationHeaderId,
        @RoomId = RoomId
    FROM GuestPortal_Notifications WITH (NOLOCK)
    WHERE Uuid = @Id
      AND PropertyId = @PropertyId;

    SELECT TOP 1 @GuestProfileId = GuestProfileId
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId IS NULL OR GuestProfileId = @GuestProfileId)
    ORDER BY Id DESC;

    UPDATE GuestPortal_Notifications
    SET IsRead = 1
    WHERE Uuid = @Id
      AND PropertyId = @PropertyId;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_Notifications',
        @NotificationId,
        'GP',
        'GPNOTIFY',
        'U',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @NotificationId,
        'NotificationReadByUuid';
END
GO
