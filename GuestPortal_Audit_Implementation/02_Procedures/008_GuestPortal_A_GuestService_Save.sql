USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_GuestService_Save]
    @ReservationHeaderId INT,
    @ComplaintTypeId INT,
    @AdditionalNotes NVARCHAR(MAX),
    @RoomNo NVARCHAR(50),
    @PropertyId INT,
    @Code VARCHAR(5),
    @ComplaintType NVARCHAR(MAX) = '',
    @ReservationNo NVARCHAR(50) = '',
    @RequestedDate DATETIME,
    @RequestedTime DATETIME
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ComplaintId INT,
            @ActionTypeId INT,
            @CreateDateTime DATETIME = GETDATE(),
            @Type NVARCHAR(100),
            @AuditProcessCode NVARCHAR(20),
            @CreateSummary NVARCHAR(250),
            @ActionSummary NVARCHAR(250),
            @EmailSummary NVARCHAR(250),
            @SmsSummary NVARCHAR(250),
            @Body NVARCHAR(MAX),
            @UserId INT = 1,
            @Email NVARCHAR(500),
            @Subject NVARCHAR(500),
            @PropertyName NVARCHAR(500),
            @FirstName NVARCHAR(500),
            @LastName NVARCHAR(500),
            @Details NVARCHAR(MAX),
            @GuestProfileId INT,
            @RoomId INT,
            @RoomName NVARCHAR(50),
            @RequestWiseActionId INT,
            @ReservationEmailId INT,
            @ReservationSmsId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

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
        GETDATE(),
        GETDATE()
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

    SELECT TOP 1 @ActionTypeId = Id
    FROM GuestPortal_ActionTypes
    WHERE Code = @Code
      AND Name = 'Pending';

    INSERT INTO dbo.GuestPortal_GuestComplaints
    (
        ReservationHeaderId,
        ComplaintTypeId,
        AdditionalNotes,
        RoomNo,
        PropertyId,
        RequestType,
        ActionTypeId,
        CreatedDateTime,
        ComplaintType,
        RequestedDate,
        RequestedTime,
        RoomId,
        GuestName
    )
    VALUES
    (
        @ReservationHeaderId,
        @ComplaintTypeId,
        @AdditionalNotes,
        @RoomNo,
        @PropertyId,
        @Code,
        @ActionTypeId,
        GETDATE(),
        @ComplaintType,
        @RequestedDate,
        @RequestedTime,
        @RoomId,
        @FirstName + ' ' + @LastName
    );

    SET @ComplaintId = SCOPE_IDENTITY();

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
        @ComplaintId,
        @Code,
        @ActionTypeId,
        'By Guest',
        1,
        'Guest',
        GETDATE()
    );

    SET @RequestWiseActionId = SCOPE_IDENTITY();

    IF @Code = 'C'
    BEGIN
        SET @Type = 'Complaint';
        SET @AuditProcessCode = N'GPCOMPLAINT';
        SET @CreateSummary = N'ComplaintCreate';
        SET @ActionSummary = N'ComplaintActionCreate';
        SET @EmailSummary = N'ComplaintEmailQueueCreate';
        SET @SmsSummary = N'ComplaintSmsQueueCreate';
    END
    ELSE
    BEGIN
        SET @Type = 'Service';
        SET @AuditProcessCode = N'GPSERVICE';
        SET @CreateSummary = N'ServiceCreate';
        SET @ActionSummary = N'ServiceActionCreate';
        SET @EmailSummary = N'ServiceEmailQueueCreate';
        SET @SmsSummary = N'ServiceSmsQueueCreate';
    END

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId IS NULL OR GuestProfileId = @GuestProfileId)
    ORDER BY Id DESC;

    EXEC GuestPortal_A_Notification_Save
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @GuestPortalHeaderId = @ComplaintId,
        @Title = @AdditionalNotes,
        @Description = @AdditionalNotes,
        @Type = @Type,
        @PropertyId = @PropertyId,
        @CreateDateTime = @CreateDateTime,
        @AuditProcessCode = @AuditProcessCode;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_GuestComplaints',
        @ComplaintId,
        'GP',
        @AuditProcessCode,
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @ComplaintId,
        @CreateSummary;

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

    SELECT @PropertyName = [Name]
    FROM GuestPortal_PropertySettings
    WHERE Id = @PropertyId;

    SET @Subject = 'Guest Complaint Request for ' + ISNULL(@ReservationNo, '');

    SET @Body = '<p>Dear ' + @PropertyName + ' Management Team,</p>
                <p>We hope this message finds you well.</p>
                <p>This is to inform you that a guest with the following details has requested ' + ISNULL(@Details, '') + ' through the vButler portal</p>
                <p style="margin-left:40px;">
                  <strong>Guest Name:</strong> ' + ISNULL(@FirstName, '') + ' ' + ISNULL(@LastName, '') + ' <br>
                  <strong>Reservation Number:</strong> ' + @ReservationNo + ' <br>
                  <strong>Room Number:</strong> ' + ISNULL(@RoomName, '') + ' <br>
                  <strong>Date of Request:</strong> ' + CONVERT(NVARCHAR(10), GETDATE(), 121) + ' <br>
                </p>
                <p>Please kindly attend to this request at your earliest convenience.</p>
                <p>Thank you.</p>
                <p>&nbsp;</p>';

    IF @Code = 'E'
    BEGIN
        SELECT @Email = ComplaintToMailId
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
            'vButlerComplaintRequest';

        SET @ReservationEmailId = SCOPE_IDENTITY();

        EXEC HotelResWeb_AuditTail_WriteToLog
            'ReservationEmails',
            @ReservationEmailId,
            'GP',
            @AuditProcessCode,
            'I',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @ReservationEmailId,
            @EmailSummary;

        INSERT INTO ReservationSMSes
        (
            ReservationHeaderId,
            SMSType,
            MobileNumber,
            [Message],
            UserId,
            PropertyId,
            TxnDateTime
        )
        SELECT
            @ReservationHeaderId,
            'GP',
            TRIM(PhoneNumber),
            '' + [Description] + ' have been sent to the ' + Department + ' from reservation ' + ISNULL(@ReservationNo, '') + '.',
            @UserId,
            @PropertyId,
            GETDATE()
        FROM GuestPortal_ProcessWiseEmailSMSSettings
        WHERE PropertyId = @PropertyId
          AND ProcessCode = 'GPC_FO';

        SET @ReservationSmsId = SCOPE_IDENTITY();

        IF ISNULL(@ReservationSmsId, 0) > 0
        BEGIN
            EXEC HotelResWeb_AuditTail_WriteToLog
                'ReservationSMSes',
                @ReservationSmsId,
                'GP',
                @AuditProcessCode,
                'I',
                @AuditUserId,
                @PropertyId,
                @ReservationNo,
                @GuestPortalUuid,
                @RoomId,
                @ReservationSmsId,
                @SmsSummary;
        END
    END

    EXEC GuestPortal_A_GuestNotifications_SendEmail
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @PropertyId = @PropertyId,
        @UserId = @UserId,
        @RequestType = @Code,
        @GuestProfileId = @GuestProfileId,
        @Notification = '';

    DROP TABLE #TempGuestPortalResheadres;
END
GO
