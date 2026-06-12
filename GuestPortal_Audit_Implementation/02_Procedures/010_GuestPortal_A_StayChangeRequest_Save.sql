USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_StayChangeRequest_Save]
     @ReservationHeaderId INT,
     @Remark NVARCHAR(250),
     @ActualArrivalDate DATETIME,
     @ActualDepartureDate DATETIME,
     @ChangedArrivalDate DATETIME = '1753-01-01',
     @ChangedDepartureDate DATETIME = '9999-12-31',
     @StayChangeReasonId INT,
     @PropertyId INT,
     @ReservationNo NVARCHAR(50),
     @MealPlanId INT,
     @RoomCategoryId INT,
     @RoomTypeId INT,
     @ArrivalFor INT,
     @DepartureAfter INT,
     @NoOfAdults INT,
     @NoOfKids INT,
     @NoOfInfants INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @GuestPortalHeaderId INT,
            @CreateDateTime DATETIME = GETDATE(),
            @ActionTypeId INT,
            @GuestProfileId INT,
            @RoomId INT,
            @RoomName NVARCHAR(50),
            @Body NVARCHAR(MAX),
            @UserId INT = 1,
            @Email NVARCHAR(500),
            @PropertyName NVARCHAR(500),
            @FirstName NVARCHAR(500),
            @LastName NVARCHAR(500),
            @Details NVARCHAR(MAX),
            @Subject NVARCHAR(500),
            @RequestWiseActionId INT,
            @ReservationEmailId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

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
        @ChangedArrivalDate,
        @ChangedArrivalDate
    FROM GuestProfiles_Search WITH (NOLOCK)
    WHERE GuestProfileId = @GuestProfileId;

    UPDATE #TempGuestPortalResheadres
    SET Arrival = A.Arrival,
        Departure = A.Departure
    FROM InhouseReservationHeaders A WITH (NOLOCK)
    WHERE Id = @ReservationHeaderId;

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
    WHERE Code = 'S'
      AND Name = 'Pending';

    INSERT INTO dbo.GuestPortal_StayChangeRequest
    (
        ReservationHeaderId,
        Remark,
        ActualArrivalDate,
        ActualDepartureDate,
        ChangedArrivalDate,
        ChangedDepartureDate,
        TxnDatetime,
        StayChangeReasonId,
        PropertyId,
        CreatedDateTime,
        ActionTypeId,
        MealPlanId,
        RoomCategoryId,
        RoomTypeId,
        ArrivalFor,
        DepartureAfter,
        NoOfAdults,
        NoOfKids,
        NoOfInfants,
        RoomId,
        RoomNo,
        GuestName
    )
    VALUES
    (
        @ReservationHeaderId,
        @Remark,
        @ActualArrivalDate,
        @ActualDepartureDate,
        @ChangedArrivalDate,
        @ChangedDepartureDate,
        GETDATE(),
        @StayChangeReasonId,
        @PropertyId,
        GETDATE(),
        @ActionTypeId,
        @MealPlanId,
        @RoomCategoryId,
        @RoomTypeId,
        @ArrivalFor,
        @DepartureAfter,
        @NoOfAdults,
        @NoOfKids,
        @NoOfInfants,
        @RoomId,
        @RoomName,
        @FirstName + ' ' + @LastName
    );

    SET @GuestPortalHeaderId = SCOPE_IDENTITY();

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
        @GuestPortalHeaderId,
        'S',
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
        @GuestPortalHeaderId = @GuestPortalHeaderId,
        @Title = @Remark,
        @Description = @Remark,
        @Type = 'StayChange',
        @PropertyId = @PropertyId,
        @CreateDateTime = @CreateDateTime,
        @AuditProcessCode = N'GPSTAY';

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_StayChangeRequest',
        @GuestPortalHeaderId,
        'GP',
        'GPSTAY',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @GuestPortalHeaderId,
        'StayChangeRequestCreate';

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_RequestWiseActions',
        @RequestWiseActionId,
        'GP',
        'GPSTAY',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @RequestWiseActionId,
        'StayChangeActionCreate';

    SELECT @PropertyName = [Name]
    FROM GuestPortal_PropertySettings
    WHERE Id = @PropertyId;

    SELECT @Email = ChangeStayToMailId
    FROM GuestPortal_EmailSettings WITH (NOLOCK)
    WHERE PropertyId = @PropertyId;

    SET @Subject = 'Stay Change Request for ' + ISNULL(@ReservationNo, '');
    SET @Details = 'stay change service';

    SET @Body = '<p>Dear ' + @PropertyName + ' Management Team,</p>
                <p>We hope this message finds you well.</p>
                <p>This is to inform you that a guest with the following details has requested ' + ISNULL(@Details, '') + ' through the vButler portal</p>
                <p style="margin-left:40px;">
                  <strong>Guest Name:</strong> ' + ISNULL(@FirstName, '') + ' ' + ISNULL(@LastName, '') + ' <br>
                  <strong>Reservation Number:</strong> ' + @ReservationNo + ' <br>
                  <strong>Room Number:</strong> ' + ISNULL(@RoomName, '') + ' <br>
                  <strong>Date of Request:</strong> ' + CONVERT(NVARCHAR(10), @ChangedArrivalDate, 121) + ' <br>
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
        'vButlerChangeStayRequest';

    SET @ReservationEmailId = SCOPE_IDENTITY();

    EXEC HotelResWeb_AuditTail_WriteToLog
        'ReservationEmails',
        @ReservationEmailId,
        'GP',
        'GPSTAY',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @ReservationEmailId,
        'StayChangeEmailQueueCreate';

    EXEC GuestPortal_A_GuestNotifications_SendEmail
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @PropertyId = @PropertyId,
        @UserId = @UserId,
        @RequestType = 'S',
        @GuestProfileId = @GuestProfileId,
        @Notification = '';

    DROP TABLE #TempGuestPortalResheadres;
END
GO
