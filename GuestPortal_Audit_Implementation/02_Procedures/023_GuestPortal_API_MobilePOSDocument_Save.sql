USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_API_MobilePOSDocument_Save]
    @ReservationNo NVARCHAR(50),
    @PropertyId INT,
    @DocumentUrl NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ReservationHeaderId INT,
            @GuestProfileId INT,
            @DocumentProcessId INT = 3,
            @DocumentProcessWiseDocumentId INT = 7,
            @CleanUrl NVARCHAR(MAX),
            @Outlet NVARCHAR(50),
            @MobilePOSDocumentId BIGINT,
            @ReservationDocumentId INT,
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    INSERT INTO dbo.GuestPortal_MobilePOSDocuments
    (
        ReservationNo,
        DocumentUrl,
        PropertyId,
        CreatedDateTime
    )
    VALUES
    (
        @ReservationNo,
        @DocumentUrl,
        @PropertyId,
        GETDATE()
    );

    SET @MobilePOSDocumentId = SCOPE_IDENTITY();

    SELECT @Outlet = Outlet
    FROM dbo.GuestPortal_MobilePOSSendDocument_Logs WITH (NOLOCK)
    WHERE DocumentUrl = @DocumentUrl;

    IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WITH (NOLOCK) WHERE ReservationNo = @ReservationNo)
    BEGIN
        SELECT @ReservationHeaderId = Id
        FROM InhouseReservationHeaders WITH (NOLOCK)
        WHERE ReservationNo = @ReservationNo;

        SELECT @GuestProfileId = GuestProfileId
        FROM InhouseReservationProfiles
        WHERE ReservationHeaderId = @ReservationHeaderId;

        SELECT TOP 1 @RoomId = RoomId
        FROM InHouseReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END
    ELSE
    BEGIN
        SELECT @ReservationHeaderId = Id
        FROM ReservationHeaders WITH (NOLOCK)
        WHERE ReservationNo = @ReservationNo;

        SELECT @GuestProfileId = GuestProfileId
        FROM ReservationProfiles
        WHERE ReservationHeaderId = @ReservationHeaderId;

        SELECT TOP 1 @RoomId = RoomId
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_MobilePOSDocuments',
        @MobilePOSDocumentId,
        'GP',
        'GPAPI',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @MobilePOSDocumentId,
        'MobilePOSDocumentCreate';

    IF LEN(@DocumentUrl) > 10
    BEGIN
        IF CHARINDEX('Uploads', @DocumentUrl) > 0
        BEGIN
            SET @CleanUrl = SUBSTRING(@DocumentUrl, CHARINDEX('Uploads', @DocumentUrl), LEN(@DocumentUrl));
        END
        ELSE
        BEGIN
            SET @CleanUrl = @DocumentUrl;
        END

        SET @CleanUrl = REPLACE(@CleanUrl, '\', '/');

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
        SELECT
            @ReservationHeaderId,
            @GuestProfileId,
            @DocumentProcessId,
            @DocumentProcessWiseDocumentId,
            'https://vbutler.brownshotels.com/' + @CleanUrl,
            1,
            GETDATE(),
            @Outlet + ' - Mobile POS',
            @PropertyId;

        SET @ReservationDocumentId = SCOPE_IDENTITY();

        EXEC HotelResWeb_AuditTail_WriteToLog
            'ReservationDocument',
            @ReservationDocumentId,
            'GP',
            'GPAPI',
            'I',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @ReservationDocumentId,
            'MobilePOSReservationDocumentCreate';
    END
END
GO
