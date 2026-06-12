USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_MyStayLogin_Save]
    @Email NVARCHAR(500),
    @Passcode NVARCHAR(50),
    @Uuid NVARCHAR(MAX),
    @GuestProfileId INT,
    @ReservationHeaderId BIGINT = 0,
    @PropertyId INT = 0,
    @IsNeedToSendAccessCode BIT = 1,
    @ChatId NVARCHAR(50) = ''
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Body NVARCHAR(MAX),
            @UserId INT = 1,
            @AuditUserId INT = -1,
            @GuestName NVARCHAR(500),
            @MagicLink NVARCHAR(500),
            @PrimaryBackgroundColor NVARCHAR(50),
            @PrimaryFontColor NVARCHAR(50),
            @PropertyName NVARCHAR(500),
            @PropertyAddress NVARCHAR(500),
            @PropertyEmail NVARCHAR(500),
            @PropertyContactNo NVARCHAR(500),
            @PasscodeInEmail NVARCHAR(50) = @Passcode,
            @GuestProfileSearchedId INT,
            @GuestPortal_LoginsId BIGINT = 0,
            @RoomId INT = 0,
            @ReservationNo NVARCHAR(50),
            @CreateDateTime DATETIME = GETDATE(),
            @GuestPortalNotificationId BIGINT = 0,
            @AuditAction NCHAR(1) = N'I',
            @AuditSummary NVARCHAR(250) = N'LoginCreate',
            @MagicLinkInvitation NVARCHAR(MAX);

    IF ISNULL(@ReservationHeaderId, 0) <= 0
    BEGIN
        SELECT TOP 1
            @ReservationHeaderId = ReservationHeaderId,
            @PropertyId = A.PropertyId,
            @GuestProfileSearchedId = A.GuestProfileId,
            @Uuid = A.Uuid
        FROM GuestPortal_Logins A WITH (NOLOCK)
        WHERE Username = @Email
        ORDER BY A.ReservationHeaderId DESC;
    END

    SELECT @GuestName = ISNULL(FirstName, '') + ' ' + ISNULL(LastName, '')
    FROM GuestProfiles_Search WITH (NOLOCK)
    WHERE GuestProfileId = @GuestProfileId;

    IF NOT EXISTS (
        SELECT 1
        FROM GuestPortal_Logins WITH (NOLOCK)
        WHERE UserName = @Email
          AND ReservationHeaderId = @ReservationHeaderId
    )
    BEGIN
        INSERT INTO GuestPortal_Logins
        (
            ReservationHeaderId,
            Username,
            [Password],
            IsActive,
            Uuid,
            PropertyId,
            CreatedDateTime,
            GuestProfileId
        )
        SELECT
            @ReservationHeaderId,
            @Email,
            @Passcode,
            1,
            @Uuid,
            @PropertyId,
            GETDATE(),
            @GuestProfileId;

        SET @GuestPortal_LoginsId = SCOPE_IDENTITY();
        SET @AuditAction = N'I';
        SET @AuditSummary = N'LoginCreate';
    END
    ELSE
    BEGIN
        UPDATE A
        SET A.[Password] = @Passcode,
            A.CreatedDateTime = GETDATE(),
            A.LastLoginDateTime = GETDATE(),
            A.GuestProfileId = @GuestProfileId
        FROM GuestPortal_Logins A
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND A.UserName = @Email;

        SET @AuditAction = N'U';
        SET @AuditSummary = N'LoginRefresh';
    END

    SELECT
        @Uuid = Uuid,
        @GuestPortal_LoginsId = Id
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE Username = @Email
      AND ReservationHeaderId = @ReservationHeaderId;

    SET @Uuid = LOWER(@Uuid);

    SELECT TOP 1
        @RoomId = RoomId
    FROM InHouseReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId;

    IF ISNULL(@RoomId, 0) = 0
    BEGIN
        SELECT TOP 1
            @RoomId = RoomId
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END

    SELECT
        @PropertyName = Name,
        @PropertyAddress = Address,
        @PropertyEmail = Emails,
        @PropertyContactNo = ContactNos,
        @PrimaryBackgroundColor = PrimaryBackgroundColor,
        @PrimaryFontColor = PrimaryFontColor,
        @MagicLink = LoginPortalUrl + 'login/uuid/' + @Uuid
    FROM GuestPortal_PropertySettings WITH (NOLOCK)
    WHERE Id = @PropertyId;

    IF @IsNeedToSendAccessCode = 0
    BEGIN
        SET @PasscodeInEmail = NULL;
    END

    SET @PropertyEmail = 'reception.newburgh@brownshotels.com';
    SET @PropertyContactNo = '+94 76 346 1920';

    SELECT @Body = '<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width" />
    <title>Guest Portal Login</title>
</head>
<body style="margin:0; padding:0; width:100%; text-align:center; background-color:#f2f2f2; color:#383333; font-size:15px;">
    <div style="max-width:650px; margin:40px auto; background-color:#f2f2f2; padding:50px; border-radius:15px;">
        <div style="background-color:#ffffff; padding:30px; border-radius:15px;">
            <table align="center" cellpadding="0" cellspacing="0" style="max-width:600px; width:100%; text-align:left; border-collapse:collapse;">
                <tr>
                    <td style="padding:0 30px;">
                        <p>Dear ' + ISNULL(@GuestName, '') + ',</p>
                    </td>
                </tr>
                <tr>
                    <td style="padding:0 30px;">
                      <p>Welcome to <b>' + @PropertyName + '</b>! <br/><br/>We’re delighted to have you with us and look forward to making your stay a truly memorable experience.</p>
                    </td>
                </tr>' +
                ISNULL('
                <tr>
                    <td style="padding:0 30px;">
                        <p>You can log in securely using the details below.<br/><br/><strong>Your one-time login code:</strong></p>
                    </td>
                </tr>
                <tr>
                    <td style="padding:0 30px; font-size:30px; font-weight:800; letter-spacing:2px;">
                        <p style="margin:3px 0;">' + @PasscodeInEmail + '</p>
                    </td>
                </tr><tr>
                    <td style="padding:10px 30px;">
                        <p style="margin:12px 0; font-size:14px; text-align:left; color:#888;">— OR —</p>
                    </td>
                </tr>', '') +
                '<tr>
                    <td style="padding:0 30px;">
                        <p><strong>You may access your portal directly using the secure magic link below:</strong></p>
                        <p>
                            <a href="' + @MagicLink + '"
                               style="color:#ffff; background-color:' + @PrimaryBackgroundColor + '; color:' + @PrimaryFontColor + ' text-decoration:none; font-weight:600; border-radius:10px; padding:15px 30px; display:inline-block; line-height:1.2;">
                               Access Guest Portal
                            </a>
                        </p>
                    </td>
                </tr>
                <tr>
                    <td style="padding:0 30px;">
                        <p style="font-size:13px; color:#666;">For your security, please do not share this code or link with anyone.</p>
                    </td>
                </tr>
                <tr>
                    <td style="padding:10px 30px 30px;">
                        <p>Warm regards,</p>
                        <p><strong>' + @PropertyName + '</strong><br/>
                        ' + @PropertyAddress + '<br/>
                        ' + @PropertyEmail + '<br/>
                        ' + @PropertyContactNo + '</p>
                    </td>
                </tr>
            </table>
        </div>
    </div>
</body>
</html>';

    SET @MagicLinkInvitation =
        N'🌟 Welcome to Brown’s Hotels! 🌟' + CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10) +
        N'Dear ' + @GuestName + N',' + CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10) +
        N'We’re delighted to have you with us. Please use the link below to access your vButler guest portal, where you can view your stay details and make service requests easily.' +
        CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10) +
        N'🔗 Welcome Link:' + CHAR(13) + CHAR(10) +
        @MagicLink + CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10) +
        N'If you need any assistance, our team is always happy to help.' + CHAR(13) + CHAR(10) +
        N'Wishing you a pleasant and comfortable stay!' + CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10) +
        N'Warm regards,' + CHAR(13) + CHAR(10) +
        N'Brown’s Hotels Team' + CHAR(13) + CHAR(10) + CHAR(13) + CHAR(10) +
        N'_Please confirm whether you’d like to enable this link:_' + CHAR(13) + CHAR(10) +
        N'_[Yes] or [No]_';

    IF EXISTS (SELECT 1 FROM ReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT @ReservationNo = ReservationNo
        FROM ReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;
    END
    ELSE
    BEGIN
        SELECT @ReservationNo = ReservationNo
        FROM InhouseReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;
    END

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
        0,
        '',
        '',
        '',
        @PropertyId,
        @CreateDateTime,
        @RoomId,
        '',
        '',
        @GuestName,
        0,
        @ChatId,
        @MagicLinkInvitation
    );

    SET @GuestPortalNotificationId = SCOPE_IDENTITY();

    IF @Email IS NOT NULL
       AND LEN(@Email) > 5
       AND @Email LIKE '%_@_%._%'
    BEGIN
        DECLARE @EmailSubject NVARCHAR(250);
        SET @EmailSubject = 'Guest Portal Access, Easily Access Your Stay Details [' + @PropertyName + ']';

        EXEC GuestPortal_A_SendEmail
            @Email = @Email,
            @Subject = @EmailSubject,
            @Body = @Body;
    END

    EXEC GuestPortal_A_Login_PreArrivalSendEmail
        @PropertyId = @PropertyId,
        @ReservationHeaderId_GP_Invitation = @ReservationHeaderId,
        @Username = @Email;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_Logins',
        @GuestPortal_LoginsId,
        'GP',
        'GPLOGIN',
        @AuditAction,
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @Uuid,
        @RoomId,
        @GuestPortal_LoginsId,
        @AuditSummary;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_Notifications',
        @GuestPortalNotificationId,
        'GP',
        'GPNOTIFY',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @Uuid,
        @RoomId,
        @GuestPortalNotificationId,
        'MagicLinkNotification';
END
GO
