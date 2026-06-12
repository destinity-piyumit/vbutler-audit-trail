USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_FeedbackAnswers_Save]
    @Feedback NVARCHAR(MAX),
    @ReservationHeaderId INT,
    @PropertyId INT,
    @GuestRemark NVARCHAR(MAX) = '',
    @GuestProfileId INT
AS
BEGIN
    SET NOCOUNT ON;

    CREATE TABLE #TempGuestPortalResheadres
    (
        ReservationHeaderId INT,
        GuestProfileId INT,
        FirstName NVARCHAR(50),
        LastName NVARCHAR(50),
        [Date] DATETIME,
        [Time] DATETIME,
        Arrival DATETIME,
        Departure DATETIME,
        Email NVARCHAR(MAX)
    );

    DECLARE @RowCount DECIMAL(18,2),
            @BadCommentCount DECIMAL(18,2),
            @BadCommentCountPercentage DECIMAL(18,2),
            @IsEnableRateOnUs BIT,
            @UserId INT = 1,
            @Email NVARCHAR(MAX),
            @Body NVARCHAR(MAX) = 'V-butler guest feedback',
            @Subject NVARCHAR(500),
            @ReservationNo NVARCHAR(50),
            @GuestPortalHeaderId INT,
            @CreateDateTime DATETIME = GETDATE(),
            @RoomId INT,
            @FirstName NVARCHAR(500),
            @LastName NVARCHAR(500),
            @PropertyName NVARCHAR(500),
            @Details NVARCHAR(MAX),
            @PrimaryBackgroundColor NVARCHAR(50),
            @GuestEmail NVARCHAR(MAX),
            @LoopId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    DECLARE @InsertedFeedbackAnswers TABLE (Id INT);

    IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT @ReservationNo = ReservationNo
        FROM InhouseReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;
    END
    ELSE IF EXISTS (SELECT 1 FROM CheckedOutReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT @ReservationNo = ReservationNo
        FROM CheckedOutReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;
    END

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
        LastName
    )
    SELECT
        @ReservationHeaderId,
        @GuestProfileId,
        FirstName,
        LastName
    FROM GuestProfiles_Search WITH (NOLOCK)
    WHERE GuestProfileId = @GuestProfileId;

    CREATE TABLE #TempFeedbackAnswers
    (
        Id INT IDENTITY(1,1) PRIMARY KEY,
        AnswerId INT,
        FeedbackQuestionTypeId INT,
        AdditionalNotes NVARCHAR(MAX)
    );

    INSERT INTO #TempFeedbackAnswers
    (
        AnswerId,
        FeedbackQuestionTypeId,
        AdditionalNotes
    )
    SELECT
        AnswerId,
        FeedbackQuestionTypeId,
        AdditionalNotes
    FROM OPENJSON(@Feedback)
    WITH
    (
        AnswerId INT '$.AnswerId',
        FeedbackQuestionTypeId INT '$.FeedbackQuestionTypeId',
        AdditionalNotes NVARCHAR(MAX) '$.AdditionalNotes'
    );

    INSERT INTO dbo.GuestPortal_FeedbackAnswers
    (
        ReservationHeaderId,
        FeedbackQuestionTypeId,
        AnswerId,
        AdditionalNotes,
        PropertyId,
        CreatedDateTime
    )
    OUTPUT inserted.Id INTO @InsertedFeedbackAnswers(Id)
    SELECT
        @ReservationHeaderId,
        FeedbackQuestionTypeId,
        AnswerId,
        @GuestRemark,
        @PropertyId,
        GETDATE()
    FROM #TempFeedbackAnswers;

    SET @GuestPortalHeaderId = SCOPE_IDENTITY();

    SELECT TOP 1 @RoomId = RoomId
    FROM InHouseReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId;

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId IS NULL OR GuestProfileId = @GuestProfileId)
    ORDER BY Id DESC;

    WHILE EXISTS (SELECT 1 FROM @InsertedFeedbackAnswers)
    BEGIN
        SELECT TOP 1 @LoopId = Id
        FROM @InsertedFeedbackAnswers
        ORDER BY Id;

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_FeedbackAnswers',
            @LoopId,
            'GP',
            'GPFEEDBACK',
            'I',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @LoopId,
            'FeedbackAnswerCreate';

        DELETE FROM @InsertedFeedbackAnswers
        WHERE Id = @LoopId;
    END

    EXEC GuestPortal_A_Notification_Save
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @GuestPortalHeaderId = @GuestPortalHeaderId,
        @Title = '',
        @Description = '',
        @Type = 'Feedback',
        @PropertyId = @PropertyId,
        @CreateDateTime = @CreateDateTime,
        @AuditProcessCode = N'GPFEEDBACK';

    SELECT @Email = FeedbackToMailId
    FROM GuestPortal_EmailSettings WITH (NOLOCK)
    WHERE PropertyId = @PropertyId;

    SELECT @GuestEmail = Username
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE GuestProfileId = @GuestProfileId;

    SELECT
        @FirstName = FirstName,
        @LastName = LastName
    FROM #TempGuestPortalResheadres WITH (NOLOCK);

    SELECT
        @PropertyName = [Name],
        @PrimaryBackgroundColor = PrimaryBackgroundColor
    FROM GuestPortal_PropertySettings
    WHERE Id = @PropertyId;

    SET @Details = 'feedback';
    SET @Subject = 'Thank You for Your Valuable Feedback – ' + ISNULL(@PropertyName, '');

    SELECT @BadCommentCount = SUM(AnswerId) FROM #TempFeedbackAnswers;
    SELECT @RowCount = COUNT(Id) FROM #TempFeedbackAnswers;
    SELECT @BadCommentCountPercentage = (@BadCommentCount / NULLIF(@RowCount, 0));

    SELECT @IsEnableRateOnUs = 0;
    SELECT @IsEnableRateOnUs AS IsEnableRateOnUs;

    DROP TABLE #TempFeedbackAnswers;
    DROP TABLE #TempGuestPortalResheadres;
END
GO
