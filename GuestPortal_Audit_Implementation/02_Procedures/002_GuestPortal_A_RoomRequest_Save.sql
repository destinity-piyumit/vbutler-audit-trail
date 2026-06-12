USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_RoomRequest_Save]
    @ReservationHeaderId INT,
    @Date DATETIME,
    @Time DATETIME,
    @RequestType NVARCHAR(50),
    @AdditionalNotes NVARCHAR(MAX),
    @PropertyId INT,
    @Type NVARCHAR(50),
    @ReservationNo NVARCHAR(50),
    @RequestTypeId INT,
    @SelectedLaundryItems NVARCHAR(MAX),
    @GrandTotal DECIMAL(18,2)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @GuestPortalHeaderId INT,
            @CreateDateTime DATETIME = GETDATE(),
            @GuestProfileId INT,
            @RoomId INT,
            @RoomName NVARCHAR(50),
            @Body NVARCHAR(MAX),
            @UserId INT = 1,
            @AuditUserId INT = -1,
            @Email NVARCHAR(500),
            @Subject NVARCHAR(500),
            @PropertyName NVARCHAR(500),
            @FirstName NVARCHAR(500),
            @LastName NVARCHAR(500),
            @Details NVARCHAR(MAX),
            @GuestPortalUuid NVARCHAR(250),
            @RoomRequestId INT,
            @ActionTypeId INT,
            @RequestWiseActionId INT,
            @AuditProcessCode NVARCHAR(20),
            @RequestCreateSummary NVARCHAR(250),
            @RequestActionSummary NVARCHAR(250);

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
        @Date,
        @Time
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

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    SELECT
        @FirstName = FirstName,
        @LastName = LastName
    FROM #TempGuestPortalResheadres WITH (NOLOCK);

    IF @RequestType = 'R'
    BEGIN
        SET @AuditProcessCode = N'GPROOMREQ';
        SET @RequestCreateSummary = N'RoomRequestCreate';
        SET @RequestActionSummary = N'RoomRequestActionCreate';

        SELECT TOP 1 @ActionTypeId = Id
        FROM GuestPortal_ActionTypes
        WHERE Code = 'R'
          AND Name = 'Pending';

        INSERT INTO dbo.GuestPortal_RoomRequest
        (
            ReservationHeaderId,
            PropertyId,
            [Date],
            [Time],
            RequestTypeId,
            RequestType,
            AdditionalNotes,
            [Type],
            ActionTypeId,
            CreatedDateTime,
            RoomId,
            RoomNo,
            GuestName
        )
        VALUES
        (
            @ReservationHeaderId,
            @PropertyId,
            @Date,
            @Time,
            @RequestTypeId,
            @RequestType,
            @AdditionalNotes,
            @Type,
            @ActionTypeId,
            GETDATE(),
            @RoomId,
            @RoomName,
            @FirstName + ' ' + @LastName
        );

        SET @RoomRequestId = SCOPE_IDENTITY();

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
            @RoomRequestId,
            'R',
            @ActionTypeId,
            'By Guest',
            1,
            'Guest',
            GETDATE()
        );
    END
    ELSE
    BEGIN
        SET @AuditProcessCode = N'GPLAUNDRY';
        SET @RequestCreateSummary = N'LaundryRequestCreate';
        SET @RequestActionSummary = N'LaundryRequestActionCreate';

        SELECT TOP 1 @ActionTypeId = Id
        FROM GuestPortal_ActionTypes
        WHERE Code = 'L'
          AND Name = 'Pending';

        INSERT INTO dbo.GuestPortal_RoomRequest
        (
            ReservationHeaderId,
            PropertyId,
            [Date],
            [Time],
            RequestTypeId,
            RequestType,
            AdditionalNotes,
            [Type],
            ActionTypeId,
            CreatedDateTime,
            RoomId,
            RoomNo,
            GuestName
        )
        VALUES
        (
            @ReservationHeaderId,
            @PropertyId,
            @Date,
            @Time,
            @RequestTypeId,
            @RequestType,
            @AdditionalNotes,
            @Type,
            @ActionTypeId,
            GETDATE(),
            @RoomId,
            @RoomName,
            @FirstName + ' ' + @LastName
        );

        SET @RoomRequestId = SCOPE_IDENTITY();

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
            @RoomRequestId,
            'L',
            @ActionTypeId,
            'By Guest',
            1,
            'Guest',
            GETDATE()
        );

        EXEC GuestPortal_A_LaundryRequest_Save
             @SelectedLaundryItems = @SelectedLaundryItems,
             @GrandTotal = @GrandTotal,
             @ReservationHeaderId = @ReservationHeaderId,
             @PropertyId = @PropertyId,
             @GuestPortalHeaderId = @RoomRequestId,
             @Date = @Date;
    END

    SET @RequestWiseActionId = SCOPE_IDENTITY();
    SET @GuestPortalHeaderId = @RoomRequestId;

    IF @RequestType = 'R'
    BEGIN
        EXEC GuestPortal_A_Notification_Save
            @ReservationHeaderId = @ReservationHeaderId,
            @ReservationNo = @ReservationNo,
            @GuestPortalHeaderId = @GuestPortalHeaderId,
            @Title = @AdditionalNotes,
            @Description = '',
            @Type = 'RoomMakeup',
            @PropertyId = @PropertyId,
            @CreateDateTime = @CreateDateTime,
            @AuditProcessCode = @AuditProcessCode;
    END
    ELSE
    BEGIN
        EXEC GuestPortal_A_Notification_Save
            @ReservationHeaderId = @ReservationHeaderId,
            @ReservationNo = @ReservationNo,
            @GuestPortalHeaderId = @GuestPortalHeaderId,
            @Title = @AdditionalNotes,
            @Description = '',
            @Type = 'Laundry',
            @PropertyId = @PropertyId,
            @CreateDateTime = @CreateDateTime,
            @AuditProcessCode = @AuditProcessCode;
    END

    SELECT @PropertyName = [Name]
    FROM GuestPortal_PropertySettings
    WHERE Id = @PropertyId;

    IF @RequestType = 'R'
    BEGIN
        SET @Subject = 'Room Makeup Request for ' + ISNULL(@ReservationNo, '');
        SET @Details = 'room makeup service';
    END
    ELSE
    BEGIN
        SET @Subject = 'Laundry Pickup Request for ' + ISNULL(@ReservationNo, '');
        SET @Details = 'laundry pickup service';
    END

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

    SELECT @Email = RoomRequestToMailId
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
        'vButlerRoomRequest';

    EXEC GuestPortal_A_GuestNotifications_SendEmail
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @PropertyId = @PropertyId,
        @UserId = @UserId,
        @RequestType = @RequestType,
        @GuestProfileId = @GuestProfileId,
        @Notification = '';

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_RoomRequest',
        @RoomRequestId,
        'GP',
        @AuditProcessCode,
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @RoomRequestId,
        @RequestCreateSummary;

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
        @RequestActionSummary;

    DROP TABLE #TempGuestPortalResheadres;
END
GO
