USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_GuestNotification_WhatsApp_Update]
    @Status NVARCHAR(MAX),
    @ReservationHeaderId INT,
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @PropertyId INT,
            @ReservationNo NVARCHAR(50),
            @RoomId INT,
            @GuestProfileId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    SELECT
        @PropertyId = PropertyId,
        @ReservationNo = ReservationNo,
        @RoomId = RoomId
    FROM GuestPortal_Notifications WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND Id = @Id;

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
    SET IsWhatsAppSent = 1,
        WhatsAppSentDateTime = GETDATE(),
        WhatsAppSentStatus = @Status
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND Id = @Id;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_Notifications',
        @Id,
        'GP',
        'GPNOTIFY',
        'U',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @Id,
        'NotificationWhatsAppStatusUpdate';
END
GO
