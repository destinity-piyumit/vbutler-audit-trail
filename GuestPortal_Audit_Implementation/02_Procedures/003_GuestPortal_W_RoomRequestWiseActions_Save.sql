USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_RoomRequestWiseActions_Save]
    @ReservationHeaderId INT,
    @RoomRequestId INT,
    @ActionTypeId INT,
    @AdditionalNotes NVARCHAR(250),
    @UserId INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ReservationNo NVARCHAR(50),
            @GroupReservationNo NVARCHAR(50),
            @Notification NVARCHAR(MAX),
            @GuestProfileId INT,
            @PropertyId INT,
            @CreatedDateTime DATETIME = GETDATE(),
            @ActionType NVARCHAR(250),
            @Date DATETIME,
            @Time DATETIME,
            @RequestType NCHAR(5),
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1,
            @RoomRequestWiseActionId INT,
            @AuditProcessCode NVARCHAR(20),
            @ActionInsertSummary NVARCHAR(250),
            @StatusUpdateSummary NVARCHAR(250);

    INSERT INTO dbo.GuestPortal_RoomRequestWiseActions
    (
        ReservationHeaderId,
        RoomRequestId,
        ActionTypeId,
        AdditionalNotes,
        UserId,
        UserName,
        CreatedDateTime
    )
    SELECT
        @ReservationHeaderId,
        @RoomRequestId,
        @ActionTypeId,
        @AdditionalNotes,
        @UserId,
        UserName,
        GETDATE()
    FROM CentralAccessDB..Central_Users WITH (NOLOCK)
    WHERE Id = @UserId;

    SET @RoomRequestWiseActionId = SCOPE_IDENTITY();

    UPDATE dbo.GuestPortal_RoomRequest
    SET ActionTypeId = @ActionTypeId,
        lastUpdatedUserId = @UserId,
        LastUpdatedDateTime = GETDATE()
    WHERE Id = @RoomRequestId
      AND ReservationHeaderId = @ReservationHeaderId;

    IF EXISTS (SELECT 1 FROM ReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT
            @ReservationNo = B.ReservationNo,
            @GroupReservationNo = B.GroupReservationNo,
            @PropertyId = A.PropertyId,
            @RequestType = A.RequestType,
            @ActionType = C.[Name],
            @Date = A.[Date],
            @Time = A.[Time],
            @RoomId = A.RoomId,
            @GuestProfileId = RP.GuestProfileId
        FROM GuestPortal_RoomRequest A WITH (NOLOCK)
        INNER JOIN ReservationHeaders B WITH (NOLOCK)
            ON A.ReservationheaderId = B.Id
        INNER JOIN GuestPortal_RoomRequestActionTypes C WITH (NOLOCK)
            ON C.Id = A.ActionTypeId
        LEFT JOIN ReservationProfiles RP WITH (NOLOCK)
            ON RP.ReservationHeaderId = A.ReservationHeaderId
           AND RP.GuestProfileTypeId = 1
        WHERE B.Id = @ReservationHeaderId
          AND C.Id = @ActionTypeId
          AND A.Id = @RoomRequestId;
    END
    ELSE
    BEGIN
        SELECT
            @ReservationNo = B.ReservationNo,
            @GroupReservationNo = B.GroupReservationNo,
            @PropertyId = A.PropertyId,
            @RequestType = A.RequestType,
            @ActionType = C.[Name],
            @Date = A.[Date],
            @Time = A.[Time],
            @RoomId = A.RoomId,
            @GuestProfileId = RP.GuestProfileId
        FROM GuestPortal_RoomRequest A WITH (NOLOCK)
        INNER JOIN InhouseReservationHeaders B WITH (NOLOCK)
            ON A.ReservationheaderId = B.Id
        INNER JOIN GuestPortal_RoomRequestActionTypes C WITH (NOLOCK)
            ON C.Id = A.ActionTypeId
        LEFT JOIN InhouseReservationProfiles RP WITH (NOLOCK)
            ON RP.ReservationHeaderId = A.ReservationHeaderId
           AND RP.GuestProfileTypeId = 1
        WHERE B.Id = @ReservationHeaderId
          AND C.Id = @ActionTypeId
          AND A.Id = @RoomRequestId;
    END

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId IS NULL OR GuestProfileId = @GuestProfileId)
    ORDER BY Id DESC;

    IF @RequestType = 'R'
    BEGIN
        SET @AuditProcessCode = N'GPROOMREQ';
        SET @ActionInsertSummary = N'RoomRequestActionAdd';
        SET @StatusUpdateSummary = N'RoomRequestStatusUpdate';

        SELECT @Notification = 'Your room request (' + CONVERT(NVARCHAR(10), @Date, 121) + ' - ' + CONVERT(NVARCHAR(05), @Time, 108) + ') has been ' + @ActionType + '. (' + @AdditionalNotes + ').';
    END
    ELSE
    BEGIN
        SET @AuditProcessCode = N'GPLAUNDRY';
        SET @ActionInsertSummary = N'LaundryRequestActionAdd';
        SET @StatusUpdateSummary = N'LaundryRequestStatusUpdate';

        SELECT @Notification = 'Your laundry request (' + CONVERT(NVARCHAR(10), @Date, 121) + ' - ' + CONVERT(NVARCHAR(05), @Time, 108) + ') has been ' + @ActionType + '. (' + @AdditionalNotes + ').';
    END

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
        @AuditProcessCode = @AuditProcessCode;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_RoomRequestWiseActions',
        @RoomRequestWiseActionId,
        'GP',
        @AuditProcessCode,
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @RoomRequestWiseActionId,
        @ActionInsertSummary;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_RoomRequest',
        @RoomRequestId,
        'GP',
        @AuditProcessCode,
        'U',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @RoomRequestId,
        @StatusUpdateSummary;
END
GO
