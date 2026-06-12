USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_Save_VButlerInvitationToDeliver]
    @DocumentParams NVARCHAR(MAX),
    @PropertyId INT,
    @UserId INT
AS
BEGIN
    DECLARE @DocumentTypeId INT,
            @SendingMethodId INT,
            @Subject NVARCHAR(500),
            @TargetAddress NVARCHAR(1000),
            @ReservationHeaderId INT,
            @ReservationType NVARCHAR(50),
            @ReservationTypeCode NVARCHAR(1),
            @GuestProfileId INT,
            @ReservationNo NVARCHAR(50),
            @HotelDate DATE,
            @Body NVARCHAR(500),
            @InvitationId INT,
            @GuestProfileSearchId BIGINT,
            @RoomId INT;

    SELECT @HotelDate = CurrentDate
    FROM FOSettings WITH (NOLOCK)
    WHERE PropertyId = @PropertyId;

    SELECT
        @DocumentTypeId = 0,
        @SendingMethodId = TRY_CAST(JSON_VALUE(@DocumentParams, '$.SendingMethodId') AS INT),
        @Subject = COALESCE(JSON_VALUE(@DocumentParams, '$.Body'), JSON_VALUE(@DocumentParams, '$.Subject')),
        @Body = COALESCE(JSON_VALUE(@DocumentParams, '$.Body'), JSON_VALUE(@DocumentParams, '$.MsgBody')),
        @TargetAddress = JSON_VALUE(@DocumentParams, '$.TargetAddress'),
        @ReservationHeaderId = TRY_CAST(JSON_VALUE(@DocumentParams, '$.ReservationHeaderId') AS INT),
        @ReservationType = JSON_VALUE(@DocumentParams, '$.ReservationType');

    SET @ReservationTypeCode = 'V';

    SELECT TOP (1)
        @GuestProfileId = X.GuestProfileId,
        @ReservationNo = X.ReservationNo
    FROM
    (
        SELECT RP.GuestProfileId, RH.ReservationNo, 1 AS Priority
        FROM InhouseReservationHeaders RH WITH (NOLOCK)
        LEFT JOIN InHouseReservationProfiles RP WITH (NOLOCK)
            ON RP.ReservationHeaderId = RH.Id
           AND RP.GuestProfileTypeId = 1
        WHERE RH.Id = @ReservationHeaderId

        UNION ALL

        SELECT RP.GuestProfileId, RH.ReservationNo, 2 AS Priority
        FROM CheckedOutReservationHeaders RH WITH (NOLOCK)
        LEFT JOIN CheckedOutReservationProfiles RP WITH (NOLOCK)
            ON RP.ReservationHeaderId = RH.Id
           AND RP.GuestProfileTypeId = 1
        WHERE RH.Id = @ReservationHeaderId

        UNION ALL

        SELECT RP.GuestProfileId, RH.ReservationNo, 3 AS Priority
        FROM ReservationHeaders RH WITH (NOLOCK)
        LEFT JOIN ReservationProfiles RP WITH (NOLOCK)
            ON RP.ReservationHeaderId = RH.Id
           AND RP.GuestProfileTypeId = 1
        WHERE RH.Id = @ReservationHeaderId
    ) X
    ORDER BY X.Priority;

    SELECT TOP 1 @RoomId = RoomId
    FROM ReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY ReservationDate DESC;

    IF @RoomId IS NULL
    BEGIN
        SELECT TOP 1 @RoomId = RoomId
        FROM InhouseReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
        ORDER BY ReservationDate DESC;
    END

    DECLARE @EmailMethodId INT,
            @WhatsAppMethodId INT,
            @EmailId NVARCHAR(MAX),
            @WhatsAppNo NVARCHAR(MAX);

    SELECT @EmailMethodId = Id
    FROM HKDocumentSendingMethods WITH (NOLOCK)
    WHERE IsEmail = 1
      AND Id = @SendingMethodId;

    SELECT @WhatsAppMethodId = Id
    FROM HKDocumentSendingMethods WITH (NOLOCK)
    WHERE IsWhatsApp = 1
      AND Id = @SendingMethodId;

    IF (@SendingMethodId = @EmailMethodId)
    BEGIN
        SET @EmailId = @TargetAddress;
        SET @WhatsAppNo = '';
    END
    ELSE IF (@SendingMethodId = @WhatsAppMethodId)
    BEGIN
        SET @EmailId = '';
        SET @WhatsAppNo = @TargetAddress;
    END

    INSERT INTO [dbo].[GuestPortal_VButlerInvitations]
    (
        [UserId],
        [ReservationHeaderId],
        [GuestProfileId],
        [EmailId],
        [WhatsAppNo],
        [DocumentType],
        [Subject],
        [FileAttachedURL],
        [Body],
        [IsSent],
        [ReservationType],
        [ReportPath],
        [IsAttachmentExist],
        [HotelDate],
        [SendingMethodId],
        [PropertyId],
        [FullReportPath],
        [CreatedDateTime]
    )
    SELECT
        @UserId,
        @ReservationHeaderId,
        @GuestProfileId,
        @EmailId,
        @WhatsAppNo,
        @DocumentTypeId,
        'V Butler Invitation - ' + @Subject,
        '',
        @Body,
        0,
        @ReservationTypeCode,
        '',
        0,
        @HotelDate,
        @SendingMethodId,
        @PropertyId,
        '',
        GETDATE();

    SET @InvitationId = SCOPE_IDENTITY();

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_VButlerInvitations',
        @InvitationId,
        'GP',
        'GPNOTIFY',
        'I',
        @UserId,
        @PropertyId,
        @ReservationNo,
        NULL,
        @RoomId,
        @GuestProfileId,
        'VButlerInvitationCreate';

    DECLARE @uuid NVARCHAR(MAX) = NEWID(),
            @Passcode NVARCHAR(10) = LEFT(REPLACE(NEWID(), '-', ''), 6);

    IF NOT EXISTS (SELECT 1 FROM GuestProfiles_Search WHERE GuestProfileId = @GuestProfileId)
    BEGIN
        INSERT INTO GuestProfiles_Search
        (
            GuestProfileId,
            [SalutationId],
            [CountryId],
            [NationalityId],
            [FirstName],
            [LastName],
            [MiddleName],
            [PassportNo],
            Email,
            ContactNo,
            HomeAddress,
            BillingAddress,
            GenderId,
            DOB
        )
        SELECT
            Id,
            [SalutationId],
            [CountryId],
            [NationalityId],
            [FirstName],
            [LastName],
            [MiddleName],
            [PassportNo],
            (SELECT Value FROM GuestProfileWiseCommunicationDetails WITH (NOLOCK) WHERE GuestProfileId = A.Id AND CommunicationTypeId = 2),
            (SELECT Value FROM GuestProfileWiseCommunicationDetails WITH (NOLOCK) WHERE GuestProfileId = A.Id AND CommunicationTypeId = 3),
            ISNULL(A.[HomeAddress], 'N/A'),
            ISNULL(A.[BillingAddress], 'N/A'),
            ISNULL(A.[GenderId], 0),
            ISNULL(A.DOB, '1900-01-01')
        FROM GuestProfiles A WITH (NOLOCK)
        WHERE A.Id = @GuestProfileId;

        SET @GuestProfileSearchId = SCOPE_IDENTITY();

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestProfiles_Search',
            @GuestProfileSearchId,
            'GP',
            'GPPROFILE',
            'I',
            @UserId,
            @PropertyId,
            @ReservationNo,
            NULL,
            @RoomId,
            @GuestProfileId,
            'GuestProfileSearchCreate';
    END

    SET @EmailId = @TargetAddress;

    EXEC GuestPortal_A_MyStayLogin_Save
        @Email = @EmailId,
        @Passcode = @Passcode,
        @Uuid = @uuid,
        @GuestProfileId = @GuestProfileId,
        @ReservationHeaderId = @ReservationHeaderId,
        @PropertyId = @PropertyId,
        @IsNeedToSendAccessCode = 0,
        @ChatId = @TargetAddress;

    IF EXISTS (SELECT 1 FROM GuestPortal_Logins WITH (NOLOCK) WHERE ReservationHeaderId = @ReservationHeaderId)
    BEGIN
        EXEC RabbitMQ_GuestRoomChange
            @ReservationHeaderId = @ReservationHeaderId,
            @PropertyId = @PropertyId;
    END
END
GO
