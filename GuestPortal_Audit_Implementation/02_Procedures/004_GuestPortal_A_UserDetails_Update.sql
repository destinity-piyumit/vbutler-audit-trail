USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_UserDetails_Update]
    @ReservationHeaderId INT,
    @GuestProfileId INT,
    @ReservationNo NVARCHAR(50),
    @FirstName NVARCHAR(50),
    @LastName NVARCHAR(50),
    @PhoneNo NVARCHAR(50),
    @PassportNIC NVARCHAR(50),
    @NationalityId INT,
    @DOB DATETIME,
    @SalutationId INT,
    @Address NVARCHAR(50),
    @CountryId INT,
    @Email NVARCHAR(50),
    @PassportImageUrl NVARCHAR(MAX),
    @SignatureImageUrl NVARCHAR(MAX) = '',
    @PropertyId INT,
    @Allergies NVARCHAR(MAX),
    @MealPreferences NVARCHAR(MAX),
    @GuestDocuments NVARCHAR(MAX)
AS
BEGIN
    DECLARE @AuditUserId INT = -1,
            @BaseURL NVARCHAR(MAX) = 'https://vbutler.brownshotels.com/attachment/',
            @CompanyId INT,
            @RateCodeHeaderId INT,
            @ReservationProfileId INT,
            @RoomId INT = 0,
            @GuestPortalUuid NVARCHAR(250),
            @UserDetailsUpdateParamId BIGINT = 0,
            @EmailCommId INT = NULL,
            @PhoneCommId INT = NULL,
            @LoopId BIGINT;

    DECLARE @InsertedGuestPortalDocuments TABLE (Id BIGINT);
    DECLARE @InsertedReservationDocuments TABLE (Id BIGINT);
    DECLARE @InsertedPortalAllergies TABLE (Id BIGINT);
    DECLARE @InsertedProfileAllergies TABLE (Id BIGINT);
    DECLARE @InsertedPortalMealPreferences TABLE (Id BIGINT);
    DECLARE @InsertedCommunicationDetails TABLE (Id BIGINT);

    INSERT INTO dbo.GuestPortal_A_UserDetails_Update_Params
    (
        ReservationHeaderId,
        GuestProfileId,
        ReservationNo,
        FirstName,
        LastName,
        PhoneNo,
        PassportNIC,
        NationalityId,
        DOB,
        SalutationId,
        [Address],
        CountryId,
        Email,
        PassportImageUrl,
        SignatureImageUrl,
        PropertyId,
        Allergies,
        MealPreferences,
        GuestDocuments,
        CreatedDateTime
    )
    VALUES
    (
        @ReservationHeaderId,
        @GuestProfileId,
        @ReservationNo,
        @FirstName,
        @LastName,
        @PhoneNo,
        @PassportNIC,
        @NationalityId,
        @DOB,
        @SalutationId,
        @Address,
        @CountryId,
        @Email,
        @PassportImageUrl,
        @SignatureImageUrl,
        @PropertyId,
        @Allergies,
        @MealPreferences,
        @GuestDocuments,
        GETDATE()
    );

    SET @UserDetailsUpdateParamId = SCOPE_IDENTITY();

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId = 0 OR GuestProfileId = @GuestProfileId)
    ORDER BY Id DESC;

    SELECT TOP 1 @RoomId = RoomId
    FROM InHouseReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId;

    IF ISNULL(@RoomId, 0) = 0
    BEGIN
        SELECT TOP 1 @RoomId = RoomId
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END

    BEGIN TRY
        BEGIN TRANSACTION;

        SET NOCOUNT ON;
        SET @SignatureImageUrl = 'https://vbutler.brownshotels.com/attachments/' + @SignatureImageUrl;

        IF NOT (@Email LIKE '%_@_%._%')
        BEGIN
            RAISERROR('Invalid Mail Address.', 16, 1);
        END

        CREATE TABLE #TempGuestAllergies
        (
            Id INT
        );

        CREATE TABLE #TempGuestMealPreferences
        (
            Id INT
        );

        CREATE TABLE #TempGuestDocuments
        (
            ReservationHeaderId INT,
            GuestProfileId INT,
            DocumentProcessId INT,
            DocumentProcessWiseDocumentId INT,
            DocumentUrl NVARCHAR(MAX),
            FolderName NVARCHAR(500),
            ReservationNo NVARCHAR(50)
        );

        INSERT INTO #TempGuestAllergies (Id)
        SELECT Id
        FROM OPENJSON(@Allergies)
        WITH (Id INT '$.Id');

        INSERT INTO #TempGuestMealPreferences (Id)
        SELECT Id
        FROM OPENJSON(@MealPreferences)
        WITH (Id INT '$.Id');

        INSERT INTO #TempGuestDocuments
        (
            ReservationHeaderId,
            GuestProfileId,
            DocumentProcessId,
            DocumentProcessWiseDocumentId,
            DocumentUrl,
            FolderName,
            ReservationNo
        )
        SELECT
            ReservationHeaderId,
            @GuestProfileId,
            DocumentProcessId,
            DocumentProcessWiseDocumentId,
            DocumentUrl,
            FolderName,
            ReservationNo
        FROM OPENJSON(@GuestDocuments)
        WITH
        (
            ReservationHeaderId INT '$.ReservationHeaderId',
            GuestProfileId INT '$.GuestProfileId',
            DocumentProcessId INT '$.DocumentProcessId',
            DocumentProcessWiseDocumentId INT '$.DocumentProcessWiseDocumentId',
            DocumentUrl NVARCHAR(MAX) '$.DocumentUrl',
            FolderName NVARCHAR(500) '$.FolderName',
            ReservationNo NVARCHAR(50) '$.ReservationNo'
        );

        INSERT INTO dbo.GuestPortal_Documents
        (
            ReservationHeaderId,
            GuestProfileId,
            DocumentProcessId,
            DocumentProcessWiseDocumentId,
            DocumentUrl,
            CreatedDateTime,
            Remark,
            PropertyId
        )
        OUTPUT inserted.Id INTO @InsertedGuestPortalDocuments(Id)
        SELECT
            ReservationHeaderId,
            @GuestProfileId,
            DocumentProcessId,
            DocumentProcessWiseDocumentId,
            DocumentUrl,
            GETDATE(),
            '',
            @PropertyId
        FROM #TempGuestDocuments;

        DELETE FROM dbo.ReservationDocument
        WHERE GuestProfileId = @GuestProfileId
          AND DocumentProcessWiseDocumentId IN (
              SELECT DocumentProcessWiseDocumentId
              FROM #TempGuestDocuments
          );

        INSERT INTO dbo.ReservationDocument
        (
            ReservationHeaderId,
            GuestProfileId,
            DocumentProcessId,
            DocumentProcessWiseDocumentId,
            DocumentUrl,
            CreatedUserId,
            CreatedDateTime,
            Remark,
            PropertyId
        )
        OUTPUT inserted.Id INTO @InsertedReservationDocuments(Id)
        SELECT
            ReservationHeaderId,
            @GuestProfileId,
            DocumentProcessId,
            DocumentProcessWiseDocumentId,
            'https://vbutler.brownshotels.com/attachments/' + DocumentUrl,
            1,
            GETDATE(),
            '',
            @PropertyId
        FROM #TempGuestDocuments;

        DELETE FROM dbo.GuestPortal_GuestProfileWiseAllergies
        WHERE GuestProfileId = @GuestProfileId;

        DELETE FROM dbo.GuestProfileWiseAllergies
        WHERE GuestProfileId = @GuestProfileId;

        IF EXISTS (SELECT 1 FROM #TempGuestAllergies WITH (NOLOCK))
        BEGIN
            INSERT INTO dbo.GuestPortal_GuestProfileWiseAllergies
            (
                ReservationHeaderId,
                GuestProfileId,
                AllergyId,
                CreatedDateTime
            )
            OUTPUT inserted.Id INTO @InsertedPortalAllergies(Id)
            SELECT
                @ReservationHeaderId,
                @GuestProfileId,
                Id,
                GETDATE()
            FROM #TempGuestAllergies;

            INSERT INTO dbo.GuestProfileWiseAllergies
            (
                GuestProfileId,
                AllergyId,
                AllergyName,
                TxnDateTime,
                Uuid,
                ReservationHeaderId
            )
            OUTPUT inserted.Id INTO @InsertedProfileAllergies(Id)
            SELECT
                @GuestProfileId,
                A.Id,
                B.Name,
                GETDATE(),
                NEWID(),
                @ReservationHeaderId
            FROM #TempGuestAllergies A
            INNER JOIN GuestPortal_Allergies B
                ON A.Id = B.Id;
        END

        DELETE FROM dbo.GuestPortal_GuestProfileWiseMealPreferences
        WHERE GuestProfileId = @GuestProfileId;

        IF EXISTS (SELECT 1 FROM #TempGuestMealPreferences WITH (NOLOCK))
        BEGIN
            INSERT INTO dbo.GuestPortal_GuestProfileWiseMealPreferences
            (
                ReservationHeaderId,
                GuestProfileId,
                MealPreferenceId,
                CreatedDateTime
            )
            OUTPUT inserted.Id INTO @InsertedPortalMealPreferences(Id)
            SELECT
                @ReservationHeaderId,
                @GuestProfileId,
                Id,
                GETDATE()
            FROM #TempGuestMealPreferences;
        END

        IF @GuestProfileId > 0
        BEGIN
            UPDATE GP
            SET GP.FirstName = @FirstName,
                GP.LastName = @LastName,
                GP.IdNum = @PassportNIC,
                GP.PassportNo = @PassportNIC,
                GP.SalutationId = @SalutationId,
                GP.CountryId = @CountryId,
                GP.NationalityId = @NationalityId,
                GP.DOB = @DOB,
                GP.HomeAddress = @Address,
                GP.GuestSignature = @SignatureImageUrl,
                GP.BillingAddress = @Address,
                GP.LastEditedUserId = 1,
                GP.LastEditedDateTime = GETDATE()
            FROM dbo.GuestProfiles GP
            WHERE GP.Id = @GuestProfileId;

            UPDATE dbo.GuestProfileWiseCommunicationDetails
            SET [Value] = @Email
            WHERE GuestProfileId = @GuestProfileId
              AND CommunicationTypeId = 2;

            SELECT TOP 1 @EmailCommId = Id
            FROM dbo.GuestProfileWiseCommunicationDetails WITH (NOLOCK)
            WHERE GuestProfileId = @GuestProfileId
              AND CommunicationTypeId = 2
            ORDER BY Id DESC;

            UPDATE dbo.GuestProfileWiseCommunicationDetails
            SET [Value] = @PhoneNo
            WHERE GuestProfileId = @GuestProfileId
              AND CommunicationTypeId = 3;

            SELECT TOP 1 @PhoneCommId = Id
            FROM dbo.GuestProfileWiseCommunicationDetails WITH (NOLOCK)
            WHERE GuestProfileId = @GuestProfileId
              AND CommunicationTypeId = 3
            ORDER BY Id DESC;

            UPDATE GPS
            SET GPS.FirstName = @FirstName,
                GPS.LastName = @LastName,
                GPS.PassportNo = @PassportNIC,
                GPS.Email = @Email,
                GPS.ContactNo = @PhoneNo,
                GPS.DOB = @DOB,
                GPS.CountryId = @CountryId,
                GPS.NationalityId = @NationalityId,
                GPS.SalutationId = @SalutationId,
                GPS.HomeAddress = ISNULL(@Address, '')
            FROM GuestProfiles_Search GPS
            WHERE GuestProfileId = @GuestProfileId;

            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestProfiles',
                @GuestProfileId,
                'GP',
                'GPPROFILE',
                'U',
                @AuditUserId,
                @PropertyId,
                @ReservationNo,
                @GuestPortalUuid,
                @RoomId,
                @GuestProfileId,
                'GuestProfileUpdate';

            IF @EmailCommId IS NOT NULL
            BEGIN
                EXEC HotelResWeb_AuditTail_WriteToLog
                    'GuestProfileWiseCommunicationDetails',
                    @EmailCommId,
                    'GP',
                    'GPPROFILE',
                    'U',
                    @AuditUserId,
                    @PropertyId,
                    @ReservationNo,
                    @GuestPortalUuid,
                    @RoomId,
                    @GuestProfileId,
                    'GuestEmailUpdate';
            END

            IF @PhoneCommId IS NOT NULL
            BEGIN
                EXEC HotelResWeb_AuditTail_WriteToLog
                    'GuestProfileWiseCommunicationDetails',
                    @PhoneCommId,
                    'GP',
                    'GPPROFILE',
                    'U',
                    @AuditUserId,
                    @PropertyId,
                    @ReservationNo,
                    @GuestPortalUuid,
                    @RoomId,
                    @GuestProfileId,
                    'GuestPhoneUpdate';
            END
        END
        ELSE
        BEGIN
            INSERT INTO dbo.GuestProfiles
            (
                FirstName,
                LastName,
                DOB,
                HomeAddress,
                BillingAddress,
                IdNum,
                PassportNo,
                IsActive,
                SalutationId,
                CountryId,
                NationalityId,
                CreatedUserId,
                CreatedDateTime,
                LastEditedUserId,
                LastEditedDateTime,
                GroupId,
                GuestSignature
            )
            VALUES
            (
                @FirstName,
                @LastName,
                @DOB,
                @Address,
                @Address,
                @PassportNIC,
                @PassportNIC,
                1,
                @SalutationId,
                @CountryId,
                @NationalityId,
                1,
                GETDATE(),
                1,
                GETDATE(),
                1,
                @SignatureImageUrl
            );

            SET @GuestProfileId = SCOPE_IDENTITY();

            INSERT INTO dbo.GuestProfileWiseCommunicationDetails
            (
                GuestProfileId,
                CommunicationTypeId,
                [Value],
                IsPrefered,
                CreatedUserId,
                CreatedDateTime,
                LastEditedUserId,
                LastEditedDateTime
            )
            OUTPUT inserted.Id INTO @InsertedCommunicationDetails(Id)
            SELECT
                @GuestProfileId,
                2,
                @Email,
                1,
                1,
                GETDATE(),
                1,
                GETDATE();

            INSERT INTO dbo.GuestProfileWiseCommunicationDetails
            (
                GuestProfileId,
                CommunicationTypeId,
                [Value],
                IsPrefered,
                CreatedUserId,
                CreatedDateTime,
                LastEditedUserId,
                LastEditedDateTime
            )
            OUTPUT inserted.Id INTO @InsertedCommunicationDetails(Id)
            SELECT
                @GuestProfileId,
                3,
                @PhoneNo,
                1,
                1,
                GETDATE(),
                1,
                GETDATE();

            EXEC UpdateNextDocNoWithUpdate 'RP', 0, @ReservationProfileId OUTPUT;

            IF EXISTS (SELECT 1 FROM ReservationProfiles WITH (NOLOCK) WHERE ReservationHeaderId = @ReservationHeaderId)
            BEGIN
                SELECT
                    @CompanyId = MarketId,
                    @RateCodeHeaderId = RateCodeHeaderId
                FROM ReservationHeaders WITH (NOLOCK)
                WHERE Id = @ReservationHeaderId;

                INSERT INTO dbo.ReservationProfiles
                (
                    Id,
                    ReservationHeaderId,
                    GuestProfileId,
                    GuestProfileTypeId,
                    PropertyId
                )
                SELECT
                    @ReservationProfileId,
                    @ReservationHeaderId,
                    @GuestProfileId,
                    2,
                    @PropertyId;

                EXEC HotelResWeb_AuditTail_WriteToLog
                    'ReservationProfiles',
                    @ReservationProfileId,
                    'GP',
                    'GPPROFILE',
                    'I',
                    @AuditUserId,
                    @PropertyId,
                    @ReservationNo,
                    @GuestPortalUuid,
                    @RoomId,
                    @ReservationProfileId,
                    'ReservationProfileCreate';
            END
            ELSE
            BEGIN
                SELECT
                    @CompanyId = MarketId,
                    @RateCodeHeaderId = RateCodeHeaderId
                FROM InhouseReservationHeaders WITH (NOLOCK)
                WHERE Id = @ReservationHeaderId;

                INSERT INTO dbo.InHouseReservationProfiles
                (
                    Id,
                    ReservationHeaderId,
                    GuestProfileId,
                    GuestProfileTypeId,
                    PropertyId
                )
                SELECT
                    @ReservationProfileId,
                    @ReservationHeaderId,
                    @GuestProfileId,
                    2,
                    @PropertyId;

                EXEC HotelResWeb_AuditTail_WriteToLog
                    'InHouseReservationProfiles',
                    @ReservationProfileId,
                    'GP',
                    'GPPROFILE',
                    'I',
                    @AuditUserId,
                    @PropertyId,
                    @ReservationNo,
                    @GuestPortalUuid,
                    @RoomId,
                    @ReservationProfileId,
                    'InHouseReservationProfileCreate';
            END

            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestProfiles',
                @GuestProfileId,
                'GP',
                'GPPROFILE',
                'I',
                @AuditUserId,
                @PropertyId,
                @ReservationNo,
                @GuestPortalUuid,
                @RoomId,
                @GuestProfileId,
                'GuestProfileCreate';
        END

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_A_UserDetails_Update_Params',
            @UserDetailsUpdateParamId,
            'GP',
            'GPPROFILE',
            'I',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @UserDetailsUpdateParamId,
            'UserDetailsUpdatePayload';

        WHILE EXISTS (SELECT 1 FROM @InsertedGuestPortalDocuments)
        BEGIN
            SELECT TOP 1 @LoopId = Id FROM @InsertedGuestPortalDocuments ORDER BY Id;
            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestPortal_Documents',
                @LoopId,
                'GP',
                'GPPROFILE',
                'I',
                @AuditUserId,
                @PropertyId,
                @ReservationNo,
                @GuestPortalUuid,
                @RoomId,
                @GuestProfileId,
                'GuestDocumentCreate';
            DELETE FROM @InsertedGuestPortalDocuments WHERE Id = @LoopId;
        END

        WHILE EXISTS (SELECT 1 FROM @InsertedReservationDocuments)
        BEGIN
            SELECT TOP 1 @LoopId = Id FROM @InsertedReservationDocuments ORDER BY Id;
            EXEC HotelResWeb_AuditTail_WriteToLog
                'ReservationDocument',
                @LoopId,
                'GP',
                'GPPROFILE',
                'I',
                @AuditUserId,
                @PropertyId,
                @ReservationNo,
                @GuestPortalUuid,
                @RoomId,
                @GuestProfileId,
                'ReservationDocumentCreate';
            DELETE FROM @InsertedReservationDocuments WHERE Id = @LoopId;
        END

        WHILE EXISTS (SELECT 1 FROM @InsertedPortalAllergies)
        BEGIN
            SELECT TOP 1 @LoopId = Id FROM @InsertedPortalAllergies ORDER BY Id;
            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestPortal_GuestProfileWiseAllergies',
                @LoopId,
                'GP',
                'GPPROFILE',
                'I',
                @AuditUserId,
                @PropertyId,
                @ReservationNo,
                @GuestPortalUuid,
                @RoomId,
                @GuestProfileId,
                'PortalAllergyCreate';
            DELETE FROM @InsertedPortalAllergies WHERE Id = @LoopId;
        END

        WHILE EXISTS (SELECT 1 FROM @InsertedProfileAllergies)
        BEGIN
            SELECT TOP 1 @LoopId = Id FROM @InsertedProfileAllergies ORDER BY Id;
            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestProfileWiseAllergies',
                @LoopId,
                'GP',
                'GPPROFILE',
                'I',
                @AuditUserId,
                @PropertyId,
                @ReservationNo,
                @GuestPortalUuid,
                @RoomId,
                @GuestProfileId,
                'GuestAllergyCreate';
            DELETE FROM @InsertedProfileAllergies WHERE Id = @LoopId;
        END

        WHILE EXISTS (SELECT 1 FROM @InsertedPortalMealPreferences)
        BEGIN
            SELECT TOP 1 @LoopId = Id FROM @InsertedPortalMealPreferences ORDER BY Id;
            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestPortal_GuestProfileWiseMealPreferences',
                @LoopId,
                'GP',
                'GPPROFILE',
                'I',
                @AuditUserId,
                @PropertyId,
                @ReservationNo,
                @GuestPortalUuid,
                @RoomId,
                @GuestProfileId,
                'PortalMealPreferenceCreate';
            DELETE FROM @InsertedPortalMealPreferences WHERE Id = @LoopId;
        END

        WHILE EXISTS (SELECT 1 FROM @InsertedCommunicationDetails)
        BEGIN
            SELECT TOP 1 @LoopId = Id FROM @InsertedCommunicationDetails ORDER BY Id;
            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestProfileWiseCommunicationDetails',
                @LoopId,
                'GP',
                'GPPROFILE',
                'I',
                @AuditUserId,
                @PropertyId,
                @ReservationNo,
                @GuestPortalUuid,
                @RoomId,
                @GuestProfileId,
                'GuestCommunicationCreate';
            DELETE FROM @InsertedCommunicationDetails WHERE Id = @LoopId;
        END

        DROP TABLE #TempGuestAllergies;
        DROP TABLE #TempGuestMealPreferences;
        DROP TABLE #TempGuestDocuments;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;

        DECLARE @Message VARCHAR(500);
        SET @Message = ERROR_MESSAGE();

        INSERT INTO GEN_ErrTable
        (
            ErrorNumber,
            ErrorSeverity,
            ErrorState,
            ErrorProcedure,
            ErrorLine,
            ErrorMessage,
            SysDate
        )
        VALUES
        (
            ERROR_NUMBER(),
            ERROR_SEVERITY(),
            ERROR_STATE(),
            ERROR_PROCEDURE(),
            ERROR_LINE(),
            ERROR_MESSAGE(),
            GETDATE()
        );

        RAISERROR(@Message, 16, 1);
    END CATCH;
END
GO
