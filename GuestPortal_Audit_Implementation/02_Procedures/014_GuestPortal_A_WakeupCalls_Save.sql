USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_WakeupCalls_Save]
    @WakeupTime DATETIME,
    @WakeupDate DATETIME,
    @AdditionalNotes NVARCHAR(500),
    @PropertyId INT,
    @ReservationHeaderId INT,
    @ReservationNo NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id INT,
            @ActionTypeId INT,
            @CreateDateTime DATETIME = GETDATE(),
            @RoomId INT,
            @RoomName NVARCHAR(50),
            @GuestProfileId INT,
            @Body NVARCHAR(MAX),
            @UserId INT = 1,
            @Email NVARCHAR(500),
            @Subject NVARCHAR(500),
            @PropertyName NVARCHAR(500),
            @FirstName NVARCHAR(500),
            @LastName NVARCHAR(500),
            @Details NVARCHAR(MAX),
            @RequestWiseActionId INT,
            @ReservationEmailId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    SELECT TOP 1 @ActionTypeId = Id
    FROM GuestPortal_ActionTypes
    WHERE Code = 'W'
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

    SELECT @GuestProfileId = GuestProfileId
    FROM InHouseReservationProfiles
    WHERE ReservationHeaderId = @ReservationHeaderId;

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
        @WakeupDate,
        @WakeupTime
    FROM GuestProfiles_Search WITH (NOLOCK)
    WHERE GuestProfileId = @GuestProfileId;

    UPDATE B
    SET B.Arrival = A.Arrival,
        B.Departure = A.Departure
    FROM InhouseReservationHeaders A WITH (NOLOCK)
    INNER JOIN #TempGuestPortalResheadres B WITH (NOLOCK)
        ON A.Id = B.ReservationHeaderId
    WHERE A.Id = @ReservationHeaderId;

    SELECT TOP 1 @RoomId = RoomId
    FROM InHouseReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId;

    SELECT @RoomName = [Name]
    FROM RoomDetails WITH (NOLOCK)
    WHERE Id = @RoomId;

    SELECT
        @FirstName = FirstName,
        @LastName = LastName
    FROM #TempGuestPortalResheadres WITH (NOLOCK);

    IF NOT EXISTS
    (
        SELECT 1
        FROM GuestPortal_WakeupCalls
        WHERE CONVERT(NVARCHAR(10), WakeupDate, 121) = CONVERT(NVARCHAR(10), @WakeupDate, 121)
          AND CONVERT(NVARCHAR(5), CAST(WakeupTime AS TIME), 108) = CONVERT(NVARCHAR(5), CAST(@WakeupTime AS TIME), 108)
    )
    BEGIN
        INSERT INTO dbo.GuestPortal_WakeupCalls
        (
            ReservationHeaderId,
            WakeupTime,
            AdditionalNotes,
            PropertyId,
            ActionTypeId,
            WakeupDate,
            CreatedDateTime,
            RoomId,
            RoomNo,
            GuestName
        )
        VALUES
        (
            @ReservationHeaderId,
            @WakeupTime,
            @AdditionalNotes,
            @PropertyId,
            @ActionTypeId,
            @WakeupDate,
            GETDATE(),
            @RoomId,
            @RoomName,
            @FirstName + ' ' + @LastName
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
            'W',
            @ActionTypeId,
            'By Guest',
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
            @Type = 'WakeupCall',
            @PropertyId = @PropertyId,
            @CreateDateTime = @CreateDateTime,
            @AuditProcessCode = N'GPWAKE';

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_WakeupCalls',
            @Id,
            'GP',
            'GPWAKE',
            'I',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @Id,
            'WakeupRequestCreate';

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_RequestWiseActions',
            @RequestWiseActionId,
            'GP',
            'GPWAKE',
            'I',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @RequestWiseActionId,
            'WakeupActionCreate';
    END
    ELSE
    BEGIN
        RAISERROR('Record already exists', 16, 2);
    END

    SELECT @PropertyName = [Name]
    FROM GuestPortal_PropertySettings
    WHERE Id = @PropertyId;

    SELECT @Email = WakeUpCallToMailId
    FROM GuestPortal_EmailSettings WITH (NOLOCK)
    WHERE PropertyId = @PropertyId;

    SET @Subject = 'Wake-Up Call Request for ' + ISNULL(@ReservationNo, '');
    SET @Details = 'wake-up call service';

    SET @Body = '<p>Dear ' + @PropertyName + ' Management Team,</p>
                <p>We hope this message finds you well.</p>
                <p>This is to inform you that a guest with the following details has requested ' + ISNULL(@Details, '') + ' through the vButler portal</p>
                <p style="margin-left:40px;">
                  <strong>Guest Name:</strong> ' + ISNULL(@FirstName, '') + ' ' + ISNULL(@LastName, '') + ' <br>
                  <strong>Reservation Number:</strong> ' + @ReservationNo + ' <br>
                  <strong>Room Number:</strong> ' + ISNULL(@RoomName, '') + ' <br>
                  <strong>Date of Request:</strong> ' + CONVERT(NVARCHAR(10), @WakeupDate, 121) + ' <br>
                  <strong>Preferred Time (if provided):</strong> ' + FORMAT(CONVERT(DATETIME, ISNULL(@WakeupTime, ''), 121), 'hh:mm tt') + '
                </p>
                <p>Please kindly attend to this request at your earliest convenience.</p>
                <p>Thank you.</p>
                <p>&nbsp;</p>';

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
        'vButlerWakeUpCallRequest';

    SET @ReservationEmailId = SCOPE_IDENTITY();

    EXEC HotelResWeb_AuditTail_WriteToLog
        'ReservationEmails',
        @ReservationEmailId,
        'GP',
        'GPWAKE',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @ReservationEmailId,
        'WakeupEmailQueueCreate';

    EXEC GuestPortal_A_GuestNotifications_SendEmail
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @PropertyId = @PropertyId,
        @UserId = @UserId,
        @RequestType = 'W',
        @GuestProfileId = @GuestProfileId,
        @Notification = '';

    DROP TABLE #TempGuestPortalResheadres;
END
GO
