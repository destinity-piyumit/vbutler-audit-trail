USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_Notification_Save]
    @ReservationHeaderId INT,
    @ReservationNo NVARCHAR(50),
    @GuestPortalHeaderId INT,
    @Title NVARCHAR(500),
    @Description NVARCHAR(500),
    @Type NVARCHAR(50),
    @PropertyId INT,
    @CreateDateTime DATETIME,
    @AuditProcessCode NVARCHAR(20) = NULL
AS
BEGIN
    DECLARE @HotelDate DATE,
            @RoomId INT,
            @TypeCode NVARCHAR(50),
            @WhatsAppMsgText NVARCHAR(MAX),
            @RoomNo NVARCHAR(50),
            @GuestProfileId INT,
            @GuestName NVARCHAR(MAX),
            @DepartmentId INT,
            @WhatsAppGroupId NVARCHAR(500),
            @DepartmentName NVARCHAR(250),
            @Request NVARCHAR(250),
            @GuestPortalUuid NVARCHAR(250),
            @NotificationId BIGINT,
            @AuditSummary NVARCHAR(250),
            @AuditUserId INT = -1;

    SELECT @HotelDate = CurrentDate
    FROM FOSettings WITH (NOLOCK)
    WHERE PropertyId = @PropertyId;

    IF EXISTS (SELECT 1 FROM ReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT @RoomId = RoomId
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND ReservationDate = @HotelDate;

        SELECT @GuestProfileId = GuestProfileId
        FROM ReservationProfiles WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND PropertyId = @PropertyId
          AND GuestProfileTypeId = 1;
    END
    ELSE IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT @RoomId = RoomId
        FROM InhouseReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND ReservationDate = @HotelDate;

        SELECT @GuestProfileId = GuestProfileId
        FROM InhouseReservationProfiles WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND PropertyId = @PropertyId
          AND GuestProfileTypeId = 1;
    END
    ELSE
    BEGIN
        SELECT @RoomId = RoomId
        FROM CheckedOutReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND ReservationDate = @HotelDate;

        SELECT @GuestProfileId = GuestProfileId
        FROM CheckedOutReservationProfiles WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND PropertyId = @PropertyId
          AND GuestProfileTypeId = 1;
    END

    SELECT @RoomNo = [Name]
    FROM RoomDetails WITH (NOLOCK)
    WHERE Id = @RoomId
      AND PropertyId = @PropertyId;

    SELECT @GuestName = FirstName + ' ' + LastName
    FROM GuestProfiles_Search WITH (NOLOCK)
    WHERE GuestProfileId = @GuestProfileId;

    SET @RoomNo = ISNULL(@RoomNo, 'N/A');
    SET @GuestName = ISNULL(@GuestName, 'N/A');

    IF @Type = 'Complaint'
    BEGIN
        SET @TypeCode = 'C';
        SET @Request = 'Complaint';
    END
    ELSE IF @Type = 'Feedback'
    BEGIN
        SET @TypeCode = 'F';
        SET @Request = 'Feedback';
    END
    ELSE IF @Type = 'Laundry'
    BEGIN
        SET @TypeCode = 'L';
        SET @Request = 'Laundry Request';
    END
    ELSE IF @Type = 'RoomMakeup'
    BEGIN
        SET @TypeCode = 'R';
        SET @Request = 'Room Makeup Request';
    END
    ELSE IF @Type = 'Service'
    BEGIN
        SET @TypeCode = 'E';
        SET @Request = 'Service Request';
    END
    ELSE IF @Type = 'StayChange'
    BEGIN
        SET @TypeCode = 'S';
        SET @Request = 'Stay Change Request';
    END
    ELSE IF @Type = 'Transport'
    BEGIN
        SET @TypeCode = 'T';
        SET @Request = 'Transport Request';
    END
    ELSE IF @Type = 'WakeupCall'
    BEGIN
        SET @TypeCode = 'W';
        SET @Request = 'WakeupCall Request';
    END
    ELSE IF @Type = 'POS'
    BEGIN
        SET @TypeCode = 'P';
        SET @Request = 'POS Order Request';
    END

    IF ISNULL(@AuditProcessCode, '') = ''
    BEGIN
        SET @AuditProcessCode = CASE
            WHEN @Type = 'RoomMakeup' THEN 'GPROOMREQ'
            WHEN @Type = 'Laundry' THEN 'GPLAUNDRY'
            ELSE 'GPNOTIFY'
        END;
    END

    SET @AuditSummary = CASE
        WHEN @Type = 'RoomMakeup' THEN 'RoomRequestDepartmentNotification'
        WHEN @Type = 'Laundry' THEN 'LaundryDepartmentNotification'
        ELSE ISNULL(@Type, 'GuestPortal') + 'Notification'
    END;

    SELECT TOP 1 @DepartmentId = DepartmentId
    FROM GuestPortal_RequestTypes WITH (NOLOCK)
    WHERE Code = @TypeCode
      AND IsActive = 1;

    SELECT
        @WhatsAppGroupId = WhatsAppGroupId,
        @DepartmentName = Name
    FROM Departments WITH (NOLOCK)
    WHERE Id = @DepartmentId
      AND PropertyId = @PropertyId;

    SET @WhatsAppMsgText = N'🚨🚨🚨🚨🚨🚨

Hi ' + ISNULL(@DepartmentName, '') + N' ,

Immediate Attention Needed
*' + ISNULL(@Request, '') + '*

Reservation No: ' + ISNULL(@ReservationNo, '') + N'
Room No: ' + ISNULL(@RoomNo, '') + N'
Guest Name: ' + ISNULL(@GuestName, '') + N'

Please login to the system and attend to this request at your earliest convenience.
Thank you! 🙏';

    INSERT INTO dbo.GuestPortal_Notifications
    (
        ReservationHeaderId,
        ReservationNo,
        GuestPortalHeaderId,
        Title,
        Description,
        [Type],
        PropertyId,
        CreateDateTime,
        RoomId,
        TypeCode,
        RoomNo,
        GuestName,
        DepartmentId,
        DepartmentChatId,
        WhatsAppMsgText
    )
    VALUES
    (
        @ReservationHeaderId,
        @ReservationNo,
        @GuestPortalHeaderId,
        @Title,
        @Title,
        @Type,
        @PropertyId,
        @CreateDateTime,
        @RoomId,
        @TypeCode,
        @RoomNo,
        @GuestName,
        @DepartmentId,
        @WhatsAppGroupId,
        @WhatsAppMsgText
    );

    SET @NotificationId = SCOPE_IDENTITY();

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId IS NULL OR GuestProfileId = @GuestProfileId)
    ORDER BY Id DESC;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_Notifications',
        @NotificationId,
        'GP',
        @AuditProcessCode,
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @NotificationId,
        @AuditSummary;
END
GO
