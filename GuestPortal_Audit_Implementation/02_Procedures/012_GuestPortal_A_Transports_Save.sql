USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_Transports_Save]
    @ReservationHeaderId INT,
    @Date DATETIME,
    @Time DATETIME,
    @TransportTypeId INT,
    @AdditionalNotes NVARCHAR(250),
    @PropertyId INT,
    @ReservationNo NVARCHAR(50),
    @AirportName NVARCHAR(250),
    @AirlineName NVARCHAR(250),
    @FlightNo NVARCHAR(50),
    @FlightEstimatedTime DATETIME,
    @NoOfPessengers INT
AS
BEGIN
    DECLARE @Id INT,
            @CreateDateTime DATETIME = GETDATE(),
            @ActionTypeId INT,
            @Body NVARCHAR(MAX),
            @UserId INT = 1,
            @Email NVARCHAR(500),
            @Subject NVARCHAR(500),
            @PropertyName NVARCHAR(500),
            @FirstName NVARCHAR(500),
            @LastName NVARCHAR(500),
            @Details NVARCHAR(MAX),
            @RoomId INT = 0,
            @RoomName NVARCHAR(50),
            @GuestProfileId INT,
            @RequestWiseActionId INT,
            @ReservationEmailId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    SELECT TOP 1 @ActionTypeId = Id
    FROM GuestPortal_ActionTypes
    WHERE Code = 'T'
      AND Name = 'Pending';

    CREATE TABLE #TempGuestPortalResheadres
    (
        ReservationHeaderId INT,
        GuestProfileId INT,
        FirstName NVARCHAR(50),
        LastName NVARCHAR(50),
        [Date] DATETIME,
        [Time] DATETIME,
        Arrival DATETIME,
        Departure DATETIME
    );

    IF EXISTS (SELECT 1 FROM InHouseReservationProfiles WITH (NOLOCK) WHERE ReservationHeaderId = @ReservationHeaderId)
    BEGIN
        SELECT @GuestProfileId = GuestProfileId
        FROM InHouseReservationProfiles
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END
    ELSE IF EXISTS (SELECT 1 FROM ReservationProfiles WITH (NOLOCK) WHERE ReservationHeaderId = @ReservationHeaderId)
    BEGIN
        SELECT @GuestProfileId = GuestProfileId
        FROM ReservationProfiles
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END
    ELSE
    BEGIN
        SELECT @GuestProfileId = GuestProfileId
        FROM CheckedoutReservationProfiles
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END

    INSERT INTO #TempGuestPortalResheadres
    (
        ReservationHeaderId,
        GuestProfileId,
        FirstName,
        LastName,
        [Date],
        [Time]
    )
    SELECT
        @ReservationHeaderId,
        @GuestProfileId,
        FirstName,
        LastName,
        @Date,
        @Time
    FROM GuestProfiles_Search WITH (NOLOCK)
    WHERE GuestProfileId = @GuestProfileId;

    IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        UPDATE B
        SET B.Arrival = A.Arrival,
            B.Departure = A.Departure
        FROM InhouseReservationHeaders A WITH (NOLOCK)
        INNER JOIN #TempGuestPortalResheadres B WITH (NOLOCK)
            ON A.Id = B.ReservationHeaderId
        WHERE A.Id = @ReservationHeaderId;

        SELECT TOP 1 @RoomId = RoomId
        FROM InhouseReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END
    ELSE IF EXISTS (SELECT 1 FROM ReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        UPDATE B
        SET B.Arrival = A.Arrival,
            B.Departure = A.Departure
        FROM ReservationHeaders A WITH (NOLOCK)
        INNER JOIN #TempGuestPortalResheadres B WITH (NOLOCK)
            ON A.Id = B.ReservationHeaderId
        WHERE A.Id = @ReservationHeaderId;

        SELECT TOP 1 @RoomId = ISNULL(RoomId, 0)
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END
    ELSE
    BEGIN
        UPDATE B
        SET B.Arrival = A.Arrival,
            B.Departure = A.Departure
        FROM CheckedOutReservationHeaders A WITH (NOLOCK)
        INNER JOIN #TempGuestPortalResheadres B WITH (NOLOCK)
            ON A.Id = B.ReservationHeaderId
        WHERE A.Id = @ReservationHeaderId;

        SELECT TOP 1 @RoomId = RoomId
        FROM CheckedOutReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END

    IF @RoomId < 0
    BEGIN
        SET @RoomId = 0;
    END

    IF @RoomId > 0
    BEGIN
        SELECT @RoomName = [Name]
        FROM RoomDetails WITH (NOLOCK)
        WHERE Id = @RoomId;
    END
    ELSE
    BEGIN
        SET @RoomName = 'N/A';
    END

    SELECT
        @FirstName = FirstName,
        @LastName = LastName
    FROM #TempGuestPortalResheadres WITH (NOLOCK);

    INSERT INTO dbo.GuestPortal_Transports
    (
        ReservationHeaderId,
        [Date],
        [Time],
        TransportTypeId,
        AdditionalNotes,
        PropertyId,
        CreatedDateTime,
        ActionTypeId,
        AirportName,
        AirlineName,
        FlightNo,
        Passenger,
        EstimatedDateTime,
        RoomId,
        RoomNo,
        GuestName
    )
    VALUES
    (
        @ReservationHeaderId,
        @Date,
        @Time,
        @TransportTypeId,
        @AdditionalNotes,
        @PropertyId,
        GETDATE(),
        @ActionTypeId,
        @AirportName,
        @AirlineName,
        @FlightNo,
        @NoOfPessengers,
        @FlightEstimatedTime,
        @RoomId,
        @RoomName,
        @LastName + ' ' + @LastName
    );

    SET @Id = SCOPE_IDENTITY();

    INSERT INTO dbo.GuestPortal_RequestWiseActions
    (
        ReservationHeaderId,
        RequestId,
        RequestTypeCode,
        ActionTypeId,
        AdditionalNotes,
        UserId,
        UserName,
        CreatedDateTime
    )
    VALUES
    (
        @ReservationHeaderId,
        @Id,
        'T',
        @ActionTypeId,
        @AdditionalNotes,
        1,
        'Guest',
        GETDATE()
    );

    SET @RequestWiseActionId = SCOPE_IDENTITY();

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId IS NULL OR GuestProfileId = @GuestProfileId)
    ORDER BY Id DESC;

    EXEC GuestPortal_A_Notification_Save
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @GuestPortalHeaderId = @Id,
        @Title = @AdditionalNotes,
        @Description = '',
        @Type = 'Transport',
        @PropertyId = @PropertyId,
        @CreateDateTime = @CreateDateTime,
        @AuditProcessCode = N'GPTRANSPORT';

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_Transports',
        @Id,
        'GP',
        'GPTRANSPORT',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @Id,
        'TransportRequestCreate';

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_RequestWiseActions',
        @RequestWiseActionId,
        'GP',
        'GPTRANSPORT',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @RequestWiseActionId,
        'TransportActionCreate';

    SELECT @PropertyName = [Name]
    FROM GuestPortal_PropertySettings
    WHERE Id = @PropertyId;

    SET @Subject = 'Transport Request for ' + ISNULL(@ReservationNo, '');
    SET @Details = 'transport service';

    SET @Body = '<p>Dear ' + @PropertyName + ' Management Team,</p>
                <p>We hope this message finds you well.</p>
                <p>This is to inform you that a guest with the following details has requested ' + ISNULL(@Details, '') + ' through the vButler portal</p>
                <p style="margin-left:40px;">
                  <strong>Guest Name:</strong> ' + ISNULL(@FirstName, '') + ' ' + ISNULL(@LastName, '') + ' <br>
                  <strong>Reservation Number:</strong> ' + @ReservationNo + ' <br>
                  <strong>Room Number:</strong> ' + ISNULL(@RoomName, '') + ' <br>
                  <strong>Date of Request:</strong> ' + CONVERT(NVARCHAR(10), @Date, 121) + ' <br>
                  <strong>Preferred Time (if provided):</strong> ' + FORMAT(CONVERT(DATETIME, ISNULL(@Time, ''), 121), 'hh:mm tt') + '
                </p>
                <p>Please kindly attend to this request at your earliest convenience.</p>
                <p>Thank you.</p>
                <p>&nbsp;</p>';

    SELECT @Email = TransportRequestToMailId
    FROM GuestPortal_EmailSettings WITH (NOLOCK)
    WHERE PropertyId = @PropertyId;

    INSERT INTO dbo.ReservationEmails
    (
        UserId,
        ReservationHeaderId,
        EmailId,
        EmailTypeId,
        Subject,
        SentDateTime,
        PropertyId,
        FileAttachedURL,
        Body,
        ReservationType,
        ReportPath,
        IsAttachmentExist,
        EmailType
    )
    SELECT
        @UserId,
        @ReservationHeaderId,
        @Email,
        1,
        @Subject,
        GETDATE(),
        @PropertyId,
        '',
        @Body,
        'R',
        '',
        0,
        'vButlerTransportRequest';

    SET @ReservationEmailId = SCOPE_IDENTITY();

    EXEC HotelResWeb_AuditTail_WriteToLog
        'ReservationEmails',
        @ReservationEmailId,
        'GP',
        'GPTRANSPORT',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @ReservationEmailId,
        'TransportEmailQueueCreate';

    EXEC GuestPortal_A_GuestNotifications_SendEmail
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @PropertyId = @PropertyId,
        @UserId = @UserId,
        @RequestType = 'T',
        @GuestProfileId = @GuestProfileId,
        @Notification = '';

    DROP TABLE #TempGuestPortalResheadres;
END
GO
