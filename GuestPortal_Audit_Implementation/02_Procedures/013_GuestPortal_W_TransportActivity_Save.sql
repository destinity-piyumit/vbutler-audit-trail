USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_TransportActivity_Save]
     @Id INT,
     @PropertyId INT,
     @UserId INT,
     @AcceptOrReject NCHAR(10),
     @ReservationHeaderId INT,
     @ReservationNo NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE GuestPortal_Transports
    SET Status = @AcceptOrReject
    WHERE Id = @Id;

    DECLARE @CreatedDateTime DATETIME = GETDATE(),
            @GroupReservationNo NVARCHAR(50),
            @Notification NVARCHAR(MAX),
            @AdditionalNotes NVARCHAR(250) = '',
            @ActionType NVARCHAR(50),
            @Date DATETIME,
            @Time DATETIME,
            @GuestProfileId INT,
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    IF EXISTS (SELECT 1 FROM ReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT
            @GroupReservationNo = B.GroupReservationNo,
            @PropertyId = A.PropertyId,
            @Date = A.[Date],
            @Time = A.[Time],
            @ActionType = C.[Name],
            @RoomId = A.RoomId
        FROM GuestPortal_Transports A WITH (NOLOCK)
        INNER JOIN ReservationHeaders B WITH (NOLOCK)
            ON A.ReservationheaderId = B.Id
        INNER JOIN GuestPortal_TransportTypes C WITH (NOLOCK)
            ON C.Id = A.TransportTypeId
        WHERE B.Id = @ReservationHeaderId
          AND A.Id = @Id;
    END
    ELSE
    BEGIN
        SELECT
            @GroupReservationNo = B.GroupReservationNo,
            @PropertyId = A.PropertyId,
            @Date = A.[Date],
            @Time = A.[Time],
            @ActionType = C.[Name],
            @RoomId = A.RoomId
        FROM GuestPortal_Transports A WITH (NOLOCK)
        INNER JOIN InhouseReservationHeaders B WITH (NOLOCK)
            ON A.ReservationheaderId = B.Id
        INNER JOIN GuestPortal_TransportTypes C WITH (NOLOCK)
            ON C.Id = A.TransportTypeId
        WHERE B.Id = @ReservationHeaderId
          AND A.Id = @Id;
    END

    IF (@AcceptOrReject = 'A')
    BEGIN
        SELECT @Notification = 'Your transport request (' + CONVERT(NVARCHAR(10), @Date, 121) + ' - ' + CONVERT(NVARCHAR(05), @Time, 108) + ') has been approved. (' + @ActionType + ').';
    END
    ELSE
    BEGIN
        SELECT @Notification = 'Your transport request (' + CONVERT(NVARCHAR(10), @Date, 121) + ' - ' + CONVERT(NVARCHAR(05), @Time, 108) + ') has been rejected. Please contact hotel for more details.(' + @ActionType + ').';
    END

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    EXEC GuestPortal_A_GuestNotifications_Save
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @GroupReservationNo = @GroupReservationNo,
        @NotificationTypeId = 1,
        @Notification = @Notification,
        @GuestProfileId = @GuestProfileId,
        @PropertyId = @PropertyId,
        @CreatedDateTime = @CreatedDateTime,
        @CreatedUserId = @UserId,
        @AuditProcessCode = N'GPTRANSPORT';

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_Transports',
        @Id,
        'GP',
        'GPTRANSPORT',
        'U',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @Id,
        'TransportStatusUpdate';
END
GO
