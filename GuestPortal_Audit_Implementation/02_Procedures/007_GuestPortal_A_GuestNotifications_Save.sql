USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_GuestNotifications_Save]
    @ReservationHeaderId INT,
    @ReservationNo NVARCHAR(50),
    @GroupReservationNo NVARCHAR(50),
    @NotificationTypeId INT,
    @Notification NVARCHAR(MAX),
    @GuestProfileId INT,
    @PropertyId INT,
    @CreatedDateTime DATETIME,
    @CreatedUserId INT,
    @DetailHTML NVARCHAR(MAX) = '',
    @AuditProcessCode NVARCHAR(20) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @GuestNotificationId BIGINT,
            @RoomId INT,
            @HotelDate DATE,
            @GuestPortalUuid NVARCHAR(250),
            @AuditSummary NVARCHAR(250),
            @AuditUserId INT = -1;

    IF ISNULL(@AuditProcessCode, '') = ''
    BEGIN
        SET @AuditProcessCode = N'GPNOTIFY';
    END

    SET @AuditSummary = CASE @AuditProcessCode
        WHEN N'GPROOMREQ' THEN N'RoomRequestGuestNotification'
        WHEN N'GPLAUNDRY' THEN N'LaundryGuestNotification'
        ELSE N'GuestNotification'
    END;

    SELECT @HotelDate = CurrentDate
    FROM FOSettings WITH (NOLOCK)
    WHERE PropertyId = @PropertyId;

    IF EXISTS (SELECT 1 FROM ReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT TOP 1 @RoomId = RoomId
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND ReservationDate = @HotelDate;
    END
    ELSE IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT TOP 1 @RoomId = RoomId
        FROM InhouseReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND ReservationDate = @HotelDate;
    END
    ELSE
    BEGIN
        SELECT TOP 1 @RoomId = RoomId
        FROM CheckedOutReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND ReservationDate = @HotelDate;
    END

    INSERT INTO dbo.GuestPortal_GuestNotifications
    (
        ReservationHeaderId,
        ReservationNo,
        GroupReservationNo,
        NotificationTypeId,
        Notification,
        GuestProfileId,
        PropertyId,
        CreatedDateTime,
        CreatedUserId,
        DetailHTML
    )
    VALUES
    (
        @ReservationHeaderId,
        @ReservationNo,
        @GroupReservationNo,
        @NotificationTypeId,
        @Notification,
        @GuestProfileId,
        @PropertyId,
        @CreatedDateTime,
        @CreatedUserId,
        @DetailHTML
    );

    SET @GuestNotificationId = SCOPE_IDENTITY();

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId IS NULL OR GuestProfileId = @GuestProfileId)
    ORDER BY Id DESC;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_GuestNotifications',
        @GuestNotificationId,
        'GP',
        @AuditProcessCode,
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @GuestNotificationId,
        @AuditSummary;
END
GO
