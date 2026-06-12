USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_Posting_Save]
     @ChargeDate DATETIME,
     @BillTypeId INT,
     @CurrencyId INT,
     @Amount DECIMAL(18,2),
     @Remarks NVARCHAR(100),
     @TaxGroupId INT,
     @PostingCategoryId INT,
     @ChargeCodeId INT,
     @PropertyId INT,
     @ReservationHeaderId INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @PostingId INT,
            @ReservationNo NVARCHAR(50),
            @RoomId INT,
            @GuestProfileId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    INSERT INTO dbo.GuestPortal_Posting
    (
        ReservationHeaderId,
        ChargeDate,
        PostingId,
        PostingCategoryId,
        ChargeCodeId,
        CurrencyId,
        RoomId,
        RoomCode,
        Amount,
        AmountFC,
        ConvertionRate,
        InhousePaymentAmount,
        IsBillToRoom,
        Remarks,
        FolioText,
        TaxGroupId,
        IsPickedUp,
        PropertyId,
        CreatedDateTime,
        IsRead,
        ReadUserId,
        ReadDateTime
    )
    VALUES
    (
        @ReservationHeaderId,
        @ChargeDate,
        @BillTypeId,
        @PostingCategoryId,
        @ChargeCodeId,
        @CurrencyId,
        -1,
        '',
        @Amount,
        0,
        0,
        0,
        0,
        @Remarks,
        '',
        @TaxGroupId,
        0,
        @PropertyId,
        GETDATE(),
        0,
        '',
        GETDATE()
    );

    SET @PostingId = SCOPE_IDENTITY();

    IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT @ReservationNo = ReservationNo
        FROM InhouseReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;

        SELECT TOP 1 @RoomId = RoomId
        FROM InHouseReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;

        SELECT TOP 1 @GuestProfileId = GuestProfileId
        FROM InhouseReservationProfiles WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND GuestProfileTypeId = 1;
    END
    ELSE
    BEGIN
        SELECT @ReservationNo = ReservationNo
        FROM ReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;

        SELECT TOP 1 @RoomId = RoomId
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;

        SELECT TOP 1 @GuestProfileId = GuestProfileId
        FROM ReservationProfiles WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND GuestProfileTypeId = 1;
    END

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId IS NULL OR GuestProfileId = @GuestProfileId)
    ORDER BY Id DESC;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_Posting',
        @PostingId,
        'GP',
        'GPPAY',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @PostingId,
        'GuestPostingCreate';
END
GO
