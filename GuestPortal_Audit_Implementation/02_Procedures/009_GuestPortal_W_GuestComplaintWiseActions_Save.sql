USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_GuestComplaintWiseActions_Save]
    @ReservationHeaderId INT,
    @ComplaintId INT,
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
            @ComplaintType NVARCHAR(250),
            @RequestType NVARCHAR(10),
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1,
            @ComplaintWiseActionId INT,
            @AuditProcessCode NVARCHAR(20),
            @NotificationSummary NVARCHAR(250),
            @ActionSummary NVARCHAR(250),
            @StatusSummary NVARCHAR(250);

    INSERT INTO dbo.GuestPortal_GuestComplaintWiseActions
    (
        ReservationHeaderId,
        ComplaintId,
        ActionTypeId,
        AdditionalNotes,
        UserId,
        UserName,
        CreatedDateTime
    )
    SELECT
        @ReservationHeaderId,
        @ComplaintId,
        @ActionTypeId,
        @AdditionalNotes,
        @UserId,
        UserName,
        GETDATE()
    FROM CentralAccessDB..Central_Users WITH (NOLOCK)
    WHERE Id = @UserId;

    SET @ComplaintWiseActionId = SCOPE_IDENTITY();

    UPDATE GuestPortal_GuestComplaints
    SET ActionTypeId = @ActionTypeId,
        lastUpdatedUserId = @UserId,
        LastUpdatedDateTime = GETDATE()
    WHERE Id = @ComplaintId
      AND ReservationHeaderId = @ReservationHeaderId;

    IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT
            @ReservationNo = B.ReservationNo,
            @GroupReservationNo = B.GroupReservationNo,
            @PropertyId = A.PropertyId,
            @ComplaintType = C.[Complaint],
            @ActionType = D.[Name],
            @RequestType = A.RequestType,
            @RoomId = A.RoomId
        FROM GuestPortal_GuestComplaints A WITH (NOLOCK)
        INNER JOIN InhouseReservationHeaders B WITH (NOLOCK)
            ON A.ReservationheaderId = B.Id
        INNER JOIN GuestPortal_GuestComplaintTypes C WITH (NOLOCK)
            ON C.Id = A.ComplaintTypeId
        INNER JOIN GuestPortal_GuestComplaintActionTypes D WITH (NOLOCK)
            ON D.Id = A.ActionTypeId
        WHERE B.Id = @ReservationHeaderId
          AND A.Id = @ComplaintId
          AND D.Id = @ActionTypeId;
    END
    ELSE
    BEGIN
        SELECT
            @ReservationNo = B.ReservationNo,
            @GroupReservationNo = B.GroupReservationNo,
            @PropertyId = A.PropertyId,
            @ComplaintType = C.[Complaint],
            @ActionType = D.[Name],
            @RequestType = A.RequestType,
            @RoomId = A.RoomId
        FROM GuestPortal_GuestComplaints A WITH (NOLOCK)
        INNER JOIN CheckedOutReservationHeaders B WITH (NOLOCK)
            ON A.ReservationheaderId = B.Id
        INNER JOIN GuestPortal_GuestComplaintTypes C WITH (NOLOCK)
            ON C.Id = A.ComplaintTypeId
        INNER JOIN GuestPortal_GuestComplaintActionTypes D WITH (NOLOCK)
            ON D.Id = A.ActionTypeId
        WHERE B.Id = @ReservationHeaderId
          AND A.Id = @ComplaintId
          AND D.Id = @ActionTypeId;
    END

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId IS NULL OR GuestProfileId = @GuestProfileId)
    ORDER BY Id DESC;

    IF @RequestType = 'C'
    BEGIN
        SET @AuditProcessCode = N'GPCOMPLAINT';
        SET @NotificationSummary = N'ComplaintGuestNotification';
        SET @ActionSummary = N'ComplaintActionAdd';
        SET @StatusSummary = N'ComplaintStatusUpdate';
        SELECT @Notification = 'Your complaint has been ' + @ActionType + ' - ' + @AdditionalNotes + '. (' + @ComplaintType + ').';
    END
    ELSE
    BEGIN
        SET @AuditProcessCode = N'GPSERVICE';
        SET @NotificationSummary = N'ServiceGuestNotification';
        SET @ActionSummary = N'ServiceActionAdd';
        SET @StatusSummary = N'ServiceStatusUpdate';
        SELECT @Notification = 'Your service request has been ' + @ActionType + ' - ' + @AdditionalNotes + '. (' + @ComplaintType + ').';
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
        'GuestPortal_GuestComplaintWiseActions',
        @ComplaintWiseActionId,
        'GP',
        @AuditProcessCode,
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @ComplaintWiseActionId,
        @ActionSummary;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_GuestComplaints',
        @ComplaintId,
        'GP',
        @AuditProcessCode,
        'U',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @ComplaintId,
        @StatusSummary;
END
GO
