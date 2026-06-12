USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_RequestWiseActions_Save]
    @ReservationHeaderId INT,
    @RequestId INT,
    @RequestTypeCode NCHAR(10),
    @ActionTypeId INT,
    @AdditionalNotes NVARCHAR(250),
    @UserId INT,
    @GuestRemark NVARCHAR(250),
    @PropertyId INT = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ReservationNo NVARCHAR(50),
            @GroupReservationNo NVARCHAR(50),
            @Notification NVARCHAR(MAX),
            @GuestProfileId INT,
            @CreatedDateTime DATETIME = GETDATE(),
            @ActionType NVARCHAR(250),
            @Date DATETIME,
            @Time DATETIME,
            @RequestType NCHAR(5),
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1,
            @RequestWiseActionId INT,
            @AuditProcessCode NVARCHAR(20),
            @TargetTable NVARCHAR(128),
            @ActionSummary NVARCHAR(250),
            @StatusSummary NVARCHAR(250);

    INSERT INTO dbo.GuestPortal_RequestWiseActions
    (
        ReservationHeaderId,
        RequestId,
        RequestTypeCode,
        ActionTypeId,
        AdditionalNotes,
        UserId,
        UserName,
        CreatedDateTime,
        GuestRemark
    )
    SELECT
        @ReservationHeaderId,
        @RequestId,
        @RequestTypeCode,
        @ActionTypeId,
        @AdditionalNotes,
        @UserId,
        UserName,
        GETDATE(),
        @GuestRemark
    FROM CentralAccessDB..Central_Users WITH (NOLOCK)
    WHERE Id = @UserId;

    SET @RequestWiseActionId = SCOPE_IDENTITY();

    IF @RequestTypeCode = 'R'
    BEGIN
        SET @AuditProcessCode = N'GPROOMREQ';
        SET @TargetTable = N'GuestPortal_RoomRequest';
        SET @ActionSummary = N'RoomRequestActionAdd';
        SET @StatusSummary = N'RoomRequestStatusUpdate';

        UPDATE GuestPortal_RoomRequest
        SET ActionTypeId = @ActionTypeId,
            lastUpdatedUserId = @UserId,
            LastUpdatedDateTime = GETDATE()
        WHERE Id = @RequestId
          AND ReservationHeaderId = @ReservationHeaderId;

        UPDATE GuestPortal_Notifications
        SET IsRead = 1
        WHERE GuestPortalHeaderId = @RequestId
          AND Type = 'RoomMakeup'
          AND PropertyId = @PropertyId;

        IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WHERE Id = @ReservationHeaderId)
        BEGIN
            SELECT
                @ReservationNo = B.ReservationNo,
                @GroupReservationNo = B.GroupReservationNo,
                @PropertyId = A.PropertyId,
                @RequestType = 'R',
                @ActionType = C.[Name],
                @Date = A.[Date],
                @Time = A.[Time],
                @RoomId = A.RoomId,
                @GuestProfileId = RP.GuestProfileId
            FROM GuestPortal_RoomRequest A WITH (NOLOCK)
            INNER JOIN InhouseReservationHeaders B WITH (NOLOCK)
                ON A.ReservationheaderId = B.Id
            INNER JOIN GuestPortal_ActionTypes C WITH (NOLOCK)
                ON C.Id = A.ActionTypeId
            LEFT JOIN InhouseReservationProfiles RP WITH (NOLOCK)
                ON RP.ReservationHeaderId = A.ReservationHeaderId
               AND RP.GuestProfileTypeId = 1
            WHERE B.Id = @ReservationHeaderId
              AND C.Id = @ActionTypeId
              AND A.Id = @RequestId;
        END
        ELSE
        BEGIN
            SELECT
                @ReservationNo = B.ReservationNo,
                @GroupReservationNo = B.GroupReservationNo,
                @PropertyId = A.PropertyId,
                @RequestType = 'R',
                @ActionType = C.[Name],
                @Date = A.[Date],
                @Time = A.[Time],
                @RoomId = A.RoomId,
                @GuestProfileId = RP.GuestProfileId
            FROM GuestPortal_RoomRequest A WITH (NOLOCK)
            INNER JOIN ReservationHeaders B WITH (NOLOCK)
                ON A.ReservationheaderId = B.Id
            INNER JOIN GuestPortal_ActionTypes C WITH (NOLOCK)
                ON C.Id = A.ActionTypeId
            LEFT JOIN ReservationProfiles RP WITH (NOLOCK)
                ON RP.ReservationHeaderId = A.ReservationHeaderId
               AND RP.GuestProfileTypeId = 1
            WHERE B.Id = @ReservationHeaderId
              AND C.Id = @ActionTypeId
              AND A.Id = @RequestId;
        END
    END
    ELSE IF @RequestTypeCode = 'l'
    BEGIN
        SET @AuditProcessCode = N'GPLAUNDRY';
        SET @TargetTable = N'GuestPortal_RoomRequest';
        SET @ActionSummary = N'LaundryRequestActionAdd';
        SET @StatusSummary = N'LaundryRequestStatusUpdate';

        UPDATE GuestPortal_RoomRequest
        SET ActionTypeId = @ActionTypeId,
            lastUpdatedUserId = @UserId,
            LastUpdatedDateTime = GETDATE()
        WHERE Id = @RequestId
          AND ReservationHeaderId = @ReservationHeaderId;

        UPDATE GuestPortal_Notifications
        SET IsRead = 1
        WHERE GuestPortalHeaderId = @RequestId
          AND Type = 'Laundry'
          AND PropertyId = @PropertyId;

        SELECT
            @ReservationNo = B.ReservationNo,
            @GroupReservationNo = B.GroupReservationNo,
            @PropertyId = A.PropertyId,
            @RequestType = 'L',
            @ActionType = C.[Name],
            @Date = A.[Date],
            @Time = A.[Time],
            @RoomId = A.RoomId,
            @GuestProfileId = RP.GuestProfileId
        FROM GuestPortal_RoomRequest A WITH (NOLOCK)
        INNER JOIN InhouseReservationHeaders B WITH (NOLOCK)
            ON A.ReservationheaderId = B.Id
        INNER JOIN GuestPortal_ActionTypes C WITH (NOLOCK)
            ON C.Id = A.ActionTypeId
        LEFT JOIN InhouseReservationProfiles RP WITH (NOLOCK)
            ON RP.ReservationHeaderId = A.ReservationHeaderId
           AND RP.GuestProfileTypeId = 1
        WHERE B.Id = @ReservationHeaderId
          AND C.Id = @ActionTypeId
          AND A.Id = @RequestId;
    END
    ELSE IF @RequestTypeCode = 'C'
    BEGIN
        SET @AuditProcessCode = N'GPCOMPLAINT';
        SET @TargetTable = N'GuestPortal_GuestComplaints';
        SET @ActionSummary = N'ComplaintActionAdd';
        SET @StatusSummary = N'ComplaintStatusUpdate';

        UPDATE GuestPortal_GuestComplaints
        SET ActionTypeId = @ActionTypeId,
            lastUpdatedUserId = @UserId,
            LastUpdatedDateTime = GETDATE()
        WHERE Id = @RequestId
          AND ReservationHeaderId = @ReservationHeaderId;

        UPDATE GuestPortal_Notifications
        SET IsRead = 1
        WHERE GuestPortalHeaderId = @RequestId
          AND Type = 'Complaint'
          AND PropertyId = @PropertyId;

        IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
        BEGIN
            SELECT
                @ReservationNo = B.ReservationNo,
                @GroupReservationNo = B.GroupReservationNo,
                @PropertyId = A.PropertyId,
                @RequestType = 'C',
                @ActionType = D.[Name],
                @Date = A.CreatedDateTime,
                @RoomId = A.RoomId,
                @GuestProfileId = RP.GuestProfileId
            FROM GuestPortal_GuestComplaints A WITH (NOLOCK)
            INNER JOIN InhouseReservationHeaders B WITH (NOLOCK)
                ON A.ReservationheaderId = B.Id
            INNER JOIN GuestPortal_RequestTypes C WITH (NOLOCK)
                ON C.Id = A.ComplaintTypeId
            INNER JOIN GuestPortal_ActionTypes D WITH (NOLOCK)
                ON D.Id = A.ActionTypeId
            LEFT JOIN InhouseReservationProfiles RP WITH (NOLOCK)
                ON RP.ReservationHeaderId = A.ReservationHeaderId
               AND RP.GuestProfileTypeId = 1
            WHERE B.Id = @ReservationHeaderId
              AND A.Id = @RequestId
              AND D.Id = @ActionTypeId;
        END
        ELSE
        BEGIN
            SELECT
                @ReservationNo = B.ReservationNo,
                @GroupReservationNo = B.GroupReservationNo,
                @PropertyId = A.PropertyId,
                @RequestType = 'C',
                @ActionType = D.[Name],
                @Date = A.CreatedDateTime,
                @RoomId = A.RoomId,
                @GuestProfileId = RP.GuestProfileId
            FROM GuestPortal_GuestComplaints A WITH (NOLOCK)
            INNER JOIN CheckedOutReservationHeaders B WITH (NOLOCK)
                ON A.ReservationheaderId = B.Id
            INNER JOIN GuestPortal_RequestTypes C WITH (NOLOCK)
                ON C.Id = A.ComplaintTypeId
            INNER JOIN GuestPortal_ActionTypes D WITH (NOLOCK)
                ON D.Id = A.ActionTypeId
            LEFT JOIN CheckedOutReservationProfiles RP WITH (NOLOCK)
                ON RP.ReservationHeaderId = A.ReservationHeaderId
               AND RP.GuestProfileTypeId = 1
            WHERE B.Id = @ReservationHeaderId
              AND A.Id = @RequestId
              AND D.Id = @ActionTypeId;
        END
    END
    ELSE IF @RequestTypeCode = 'E'
    BEGIN
        SET @AuditProcessCode = N'GPSERVICE';
        SET @TargetTable = N'GuestPortal_GuestComplaints';
        SET @ActionSummary = N'ServiceActionAdd';
        SET @StatusSummary = N'ServiceStatusUpdate';

        UPDATE GuestPortal_GuestComplaints
        SET ActionTypeId = @ActionTypeId,
            lastUpdatedUserId = @UserId,
            LastUpdatedDateTime = GETDATE()
        WHERE Id = @RequestId
          AND ReservationHeaderId = @ReservationHeaderId;

        UPDATE GuestPortal_Notifications
        SET IsRead = 1
        WHERE GuestPortalHeaderId = @RequestId
          AND Type = 'Service'
          AND PropertyId = @PropertyId;

        IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
        BEGIN
            SELECT
                @ReservationNo = B.ReservationNo,
                @GroupReservationNo = B.GroupReservationNo,
                @PropertyId = A.PropertyId,
                @RequestType = 'E',
                @ActionType = D.[Name],
                @Date = A.CreatedDateTime,
                @RoomId = A.RoomId,
                @GuestProfileId = RP.GuestProfileId
            FROM GuestPortal_GuestComplaints A WITH (NOLOCK)
            INNER JOIN InhouseReservationHeaders B WITH (NOLOCK)
                ON A.ReservationheaderId = B.Id
            INNER JOIN GuestPortal_RequestTypes C WITH (NOLOCK)
                ON C.Id = A.ComplaintTypeId
            INNER JOIN GuestPortal_ActionTypes D WITH (NOLOCK)
                ON D.Id = A.ActionTypeId
            LEFT JOIN InhouseReservationProfiles RP WITH (NOLOCK)
                ON RP.ReservationHeaderId = A.ReservationHeaderId
               AND RP.GuestProfileTypeId = 1
            WHERE B.Id = @ReservationHeaderId
              AND A.Id = @RequestId
              AND D.Id = @ActionTypeId;
        END
        ELSE
        BEGIN
            SELECT
                @ReservationNo = B.ReservationNo,
                @GroupReservationNo = B.GroupReservationNo,
                @PropertyId = A.PropertyId,
                @RequestType = 'E',
                @ActionType = D.[Name],
                @Date = A.CreatedDateTime,
                @RoomId = A.RoomId,
                @GuestProfileId = RP.GuestProfileId
            FROM GuestPortal_GuestComplaints A WITH (NOLOCK)
            INNER JOIN CheckedOutReservationHeaders B WITH (NOLOCK)
                ON A.ReservationheaderId = B.Id
            INNER JOIN GuestPortal_RequestTypes C WITH (NOLOCK)
                ON C.Id = A.ComplaintTypeId
            INNER JOIN GuestPortal_ActionTypes D WITH (NOLOCK)
                ON D.Id = A.ActionTypeId
            LEFT JOIN CheckedOutReservationProfiles RP WITH (NOLOCK)
                ON RP.ReservationHeaderId = A.ReservationHeaderId
               AND RP.GuestProfileTypeId = 1
            WHERE B.Id = @ReservationHeaderId
              AND A.Id = @RequestId
              AND D.Id = @ActionTypeId;
        END
    END
    ELSE IF @RequestTypeCode = 'S'
    BEGIN
        SET @AuditProcessCode = N'GPSTAY';
        SET @TargetTable = N'GuestPortal_StayChangeRequest';
        SET @ActionSummary = N'StayChangeActionAdd';
        SET @StatusSummary = N'StayChangeStatusUpdate';

        UPDATE GuestPortal_StayChangeRequest
        SET ActionTypeId = @ActionTypeId,
            lastUpdatedUserId = @UserId,
            LastUpdatedDateTime = GETDATE()
        WHERE Id = @RequestId
          AND ReservationHeaderId = @ReservationHeaderId;

        UPDATE GuestPortal_Notifications
        SET IsRead = 1
        WHERE GuestPortalHeaderId = @RequestId
          AND Type = 'StayChange'
          AND PropertyId = @PropertyId;

        IF EXISTS (SELECT 1 FROM ReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
        BEGIN
            SELECT
                @ReservationNo = B.ReservationNo,
                @GroupReservationNo = B.GroupReservationNo,
                @PropertyId = A.PropertyId,
                @RequestType = 'S',
                @ActionType = D.[Name],
                @Date = A.ChangedArrivalDate,
                @RoomId = A.RoomId,
                @GuestProfileId = RP.GuestProfileId
            FROM GuestPortal_StayChangeRequest A WITH (NOLOCK)
            INNER JOIN ReservationHeaders B WITH (NOLOCK)
                ON A.ReservationheaderId = B.Id
            INNER JOIN StayChangeReasons C WITH (NOLOCK)
                ON C.Id = A.StayChangeReasonId
            INNER JOIN GuestPortal_ActionTypes D WITH (NOLOCK)
                ON D.Id = A.ActionTypeId
            LEFT JOIN ReservationProfiles RP WITH (NOLOCK)
                ON RP.ReservationHeaderId = A.ReservationHeaderId
               AND RP.GuestProfileTypeId = 1
            WHERE B.Id = @ReservationHeaderId
              AND A.Id = @RequestId
              AND D.Id = @ActionTypeId;
        END
        ELSE
        BEGIN
            SELECT
                @ReservationNo = B.ReservationNo,
                @GroupReservationNo = B.GroupReservationNo,
                @PropertyId = A.PropertyId,
                @RequestType = 'S',
                @ActionType = D.[Name],
                @Date = A.ChangedArrivalDate,
                @RoomId = A.RoomId,
                @GuestProfileId = RP.GuestProfileId
            FROM GuestPortal_StayChangeRequest A WITH (NOLOCK)
            INNER JOIN InhouseReservationHeaders B WITH (NOLOCK)
                ON A.ReservationheaderId = B.Id
            INNER JOIN StayChangeReasons C WITH (NOLOCK)
                ON C.Id = A.StayChangeReasonId
            INNER JOIN GuestPortal_ActionTypes D WITH (NOLOCK)
                ON D.Id = A.ActionTypeId
            LEFT JOIN InhouseReservationProfiles RP WITH (NOLOCK)
                ON RP.ReservationHeaderId = A.ReservationHeaderId
               AND RP.GuestProfileTypeId = 1
            WHERE B.Id = @ReservationHeaderId
              AND A.Id = @RequestId
              AND D.Id = @ActionTypeId;
        END
    END
    ELSE IF @RequestTypeCode = 'T'
    BEGIN
        SET @AuditProcessCode = N'GPTRANSPORT';
        SET @TargetTable = N'GuestPortal_Transports';
        SET @ActionSummary = N'TransportActionAdd';
        SET @StatusSummary = N'TransportStatusUpdate';

        UPDATE GuestPortal_Transports
        SET ActionTypeId = @ActionTypeId,
            lastUpdatedUserId = @UserId,
            LastUpdatedDateTime = GETDATE()
        WHERE Id = @RequestId
          AND ReservationHeaderId = @ReservationHeaderId;

        UPDATE GuestPortal_Notifications
        SET IsRead = 1
        WHERE GuestPortalHeaderId = @RequestId
          AND Type = 'Transport'
          AND PropertyId = @PropertyId;

        IF EXISTS (SELECT 1 FROM ReservationHeaders WHERE Id = @ReservationHeaderId)
        BEGIN
            SELECT
                @ReservationNo = B.ReservationNo,
                @GroupReservationNo = B.GroupReservationNo,
                @PropertyId = A.PropertyId,
                @RequestType = 'T',
                @ActionType = C.[Name],
                @Date = A.[Date],
                @Time = A.[Time],
                @RoomId = A.RoomId,
                @GuestProfileId = RP.GuestProfileId
            FROM GuestPortal_Transports A WITH (NOLOCK)
            INNER JOIN ReservationHeaders B WITH (NOLOCK)
                ON A.ReservationheaderId = B.Id
            INNER JOIN GuestPortal_ActionTypes C WITH (NOLOCK)
                ON C.Id = A.ActionTypeId
            LEFT JOIN ReservationProfiles RP WITH (NOLOCK)
                ON RP.ReservationHeaderId = A.ReservationHeaderId
               AND RP.GuestProfileTypeId = 1
            WHERE B.Id = @ReservationHeaderId
              AND C.Id = @ActionTypeId
              AND A.Id = @RequestId;
        END
        ELSE IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WHERE Id = @ReservationHeaderId)
        BEGIN
            SELECT
                @ReservationNo = B.ReservationNo,
                @GroupReservationNo = B.GroupReservationNo,
                @PropertyId = A.PropertyId,
                @RequestType = 'T',
                @ActionType = C.[Name],
                @Date = A.[Date],
                @Time = A.[Time],
                @RoomId = A.RoomId,
                @GuestProfileId = RP.GuestProfileId
            FROM GuestPortal_Transports A WITH (NOLOCK)
            INNER JOIN InhouseReservationHeaders B WITH (NOLOCK)
                ON A.ReservationheaderId = B.Id
            INNER JOIN GuestPortal_ActionTypes C WITH (NOLOCK)
                ON C.Id = A.ActionTypeId
            LEFT JOIN InhouseReservationProfiles RP WITH (NOLOCK)
                ON RP.ReservationHeaderId = A.ReservationHeaderId
               AND RP.GuestProfileTypeId = 1
            WHERE B.Id = @ReservationHeaderId
              AND C.Id = @ActionTypeId
              AND A.Id = @RequestId;
        END
        ELSE
        BEGIN
            SELECT
                @ReservationNo = B.ReservationNo,
                @GroupReservationNo = B.GroupReservationNo,
                @PropertyId = A.PropertyId,
                @RequestType = 'T',
                @ActionType = C.[Name],
                @Date = A.[Date],
                @Time = A.[Time],
                @RoomId = A.RoomId,
                @GuestProfileId = RP.GuestProfileId
            FROM GuestPortal_Transports A WITH (NOLOCK)
            INNER JOIN CheckedOutReservationHeaders B WITH (NOLOCK)
                ON A.ReservationheaderId = B.Id
            INNER JOIN GuestPortal_ActionTypes C WITH (NOLOCK)
                ON C.Id = A.ActionTypeId
            LEFT JOIN CheckedOutReservationProfiles RP WITH (NOLOCK)
                ON RP.ReservationHeaderId = A.ReservationHeaderId
               AND RP.GuestProfileTypeId = 1
            WHERE B.Id = @ReservationHeaderId
              AND C.Id = @ActionTypeId
              AND A.Id = @RequestId;
        END
    END
    ELSE IF @RequestTypeCode = 'W'
    BEGIN
        SET @AuditProcessCode = N'GPWAKE';
        SET @TargetTable = N'GuestPortal_WakeupCalls';
        SET @ActionSummary = N'WakeupActionAdd';
        SET @StatusSummary = N'WakeupStatusUpdate';

        UPDATE GuestPortal_WakeupCalls
        SET ActionTypeId = @ActionTypeId,
            LastUpdatedUserId = @UserId,
            LastUpdatedDateTime = GETDATE()
        WHERE Id = @RequestId
          AND ReservationHeaderId = @ReservationHeaderId;

        UPDATE GuestPortal_Notifications
        SET IsRead = 1
        WHERE GuestPortalHeaderId = @RequestId
          AND Type = 'WakeupCall'
          AND PropertyId = @PropertyId;

        SELECT
            @ReservationNo = B.ReservationNo,
            @GroupReservationNo = B.GroupReservationNo,
            @PropertyId = B.PropertyId,
            @RequestType = 'W',
            @ActionType = C.[Name],
            @Date = A.WakeupTime,
            @Time = A.WakeupTime,
            @RoomId = A.RoomId,
            @GuestProfileId = RP.GuestProfileId
        FROM GuestPortal_WakeupCalls A WITH (NOLOCK)
        INNER JOIN InhouseReservationHeaders B WITH (NOLOCK)
            ON A.ReservationheaderId = B.Id
        INNER JOIN GuestPortal_ActionTypes C WITH (NOLOCK)
            ON C.Id = A.ActionTypeId
        LEFT JOIN InhouseReservationProfiles RP WITH (NOLOCK)
            ON RP.ReservationHeaderId = A.ReservationHeaderId
           AND RP.GuestProfileTypeId = 1
        WHERE B.Id = @ReservationHeaderId
          AND C.Id = @ActionTypeId
          AND A.Id = @RequestId;
    END

    IF @RequestType = 'R'
    BEGIN
        SELECT @Notification = 'Your room request on ' + CONVERT(NVARCHAR(10), ISNULL(@Date, ''), 121) +
                               ' at ' + CONVERT(NVARCHAR(05), ISNULL(@Time, ''), 108) +
                               ' has been ' + ISNULL(@ActionType, '') + '. Thank you for your patience.';
    END
    ELSE IF @RequestType = 'L'
    BEGIN
        SELECT @Notification = 'Your laundry request made on ' + CONVERT(NVARCHAR(10), ISNULL(@Date, ''), 121) +
                               ' at ' + CONVERT(NVARCHAR(05), ISNULL(@Time, ''), 108) +
                               ' has been ' + ISNULL(@ActionType, '') + '. We appreciate your understanding.';
    END
    ELSE IF @RequestType = 'C'
    BEGIN
        SELECT @Notification = 'We value your feedback. Your complaint has been ' + ISNULL(@ActionType, '') +
                               '. Our team is committed to ensuring your comfort.';
    END
    ELSE IF @RequestType = 'S'
    BEGIN
        SELECT @Notification = 'Your stay change request dated ' + CONVERT(NVARCHAR(10), ISNULL(@Date, ''), 121) +
                               ' at ' + CONVERT(NVARCHAR(05), ISNULL(@Time, ''), 108) +
                               ' has been ' + ISNULL(@ActionType, '') + '. We look forward to making your stay pleasant.';
    END
    ELSE IF @RequestType = 'T'
    BEGIN
        SELECT @Notification = 'Your transport arrangement for ' + CONVERT(NVARCHAR(10), ISNULL(@Date, ''), 121) +
                               ' at ' + CONVERT(NVARCHAR(05), ISNULL(@Time, ''), 108) +
                               ' has been ' + ISNULL(@ActionType, '') + '. Safe travels and thank you for choosing us.';
    END
    ELSE IF @RequestType = 'W'
    BEGIN
        SELECT @Notification = 'Your wake-up call scheduled for ' + CONVERT(NVARCHAR(10), ISNULL(@Date, ''), 121) +
                               ' at ' + CONVERT(NVARCHAR(05), ISNULL(@Time, ''), 108) +
                               ' has been ' + ISNULL(@ActionType, '') + '. We wish you a refreshing start to your day.';
    END
    ELSE IF @RequestType = 'E'
    BEGIN
        SELECT @Notification = 'Your experience request has been ' + ISNULL(@ActionType, '') +
                               '. We hope you enjoy this special experience with us.';
    END

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId IS NULL OR GuestProfileId = @GuestProfileId)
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
        @AuditProcessCode = @AuditProcessCode;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_RequestWiseActions',
        @RequestWiseActionId,
        'GP',
        @AuditProcessCode,
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @RequestWiseActionId,
        @ActionSummary;

    EXEC HotelResWeb_AuditTail_WriteToLog
        @TargetTable,
        @RequestId,
        'GP',
        @AuditProcessCode,
        'U',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @RequestId,
        @StatusSummary;

    EXEC GuestPortal_W_GuestNotifications_SendEmail
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @PropertyId = @PropertyId,
        @UserId = @UserId,
        @RequestType = @RequestType,
        @GuestProfileId = @GuestProfileId,
        @Notification = @Notification,
        @ActionType = @ActionType,
        @Date = @Date,
        @Time = @Time,
        @GuestRemark = @GuestRemark;
END
GO
