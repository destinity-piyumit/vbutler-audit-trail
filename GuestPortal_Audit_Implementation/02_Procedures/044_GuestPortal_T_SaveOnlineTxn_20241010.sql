USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_T_SaveOnlineTxn_20241010]
    @FolioNo INT,
    @ReservationHeaderId INT,
    @Uuid NVARCHAR(MAX) = '',
    @PropertyId INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @DocumentNo NVARCHAR(50),
            @FolioHeaderId INT,
            @ReservationNo NVARCHAR(50),
            @RoomId INT,
            @HeaderSnapshotId INT,
            @AuditUserId INT = -1;

    EXEC UpdateNextDocNoWithUpdate 'GPT', 0, @DocumentNo OUTPUT;
    SELECT @ReservationNo = ReservationNo
    FROM ReservationHeaders WITH (NOLOCK)
    WHERE Id = @ReservationHeaderId;

    IF @ReservationNo IS NULL
    BEGIN
        SELECT @ReservationNo = ReservationNo
        FROM InHouseReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;
    END

    INSERT INTO GuestPortal_FolioHeader_Settlements
    (
        [PropertyID],
        [FolioHeaderID],
        [ReservationHeaderID],
        [RoomID],
        [FolioNo],
        [FolioAddress],
        [FolioCompanyName],
        [OriginalRoomID],
        [InvoiceNo],
        [UserID],
        [IsLock],
        [Id],
        [DocumentNo],
        [TxnDateTime],
        [Uuid]
    )
    SELECT
        [PropertyID],
        [FolioHeaderID],
        [ReservationHeaderID],
        [RoomID],
        [FolioNo],
        [FolioAddress],
        [FolioCompanyName],
        [OriginalRoomID],
        [InvoiceNo],
        [UserID],
        [IsLock],
        [Id],
        @DocumentNo,
        GETDATE(),
        @Uuid
    FROM [dbo].[FolioHeader]
    WHERE ReservationHeaderID = @ReservationHeaderId
      AND PropertyID = @PropertyId
      AND FolioNo = @FolioNo;

    SELECT
        @FolioHeaderId = FolioHeaderID,
        @HeaderSnapshotId = Id,
        @RoomId = RoomID
    FROM FolioHeader
    WHERE ReservationHeaderID = @ReservationHeaderId
      AND PropertyID = @PropertyId
      AND FolioNo = @FolioNo;

    INSERT INTO [dbo].[GuestPortal_FolioDetails_Settlements]
    (
        [FolioDetailID],
        [FolioHeaderID],
        [RefDocNo],
        [RoomID],
        [PostingTypeID],
        [ChargeCodeID],
        [ChargeDate],
        [ChargeAmount],
        [Remarks],
        [FolioText],
        [DRCR],
        [TaxGroupID],
        [CurrencyID],
        [ConvertionRate],
        [AmountInFC],
        [RoomTypeID],
        [MealPlanID],
        [UserID],
        [IsComplimentory],
        [RoomCategoryId],
        [IsDirectRoomPosting],
        [RefFolioDetailID],
        [Id],
        [ActualAmount]
    )
    SELECT
        [FolioDetailID],
        [FolioHeaderID],
        [RefDocNo],
        [RoomID],
        [PostingTypeID],
        [ChargeCodeID],
        [ChargeDate],
        [ChargeAmount],
        [Remarks],
        [FolioText],
        [DRCR],
        [TaxGroupID],
        [CurrencyID],
        [ConvertionRate],
        [AmountInFC],
        [RoomTypeID],
        [MealPlanID],
        [UserID],
        [IsComplimentory],
        [RoomCategoryId],
        [IsDirectRoomPosting],
        [RefFolioDetailID],
        [Id],
        [ActualAmount]
    FROM FolioDetails
    WHERE FolioHeaderID = @FolioHeaderId;

    INSERT INTO [dbo].[GuestPortal_FoliowiseTaxDetails_Settlements]
    (
        [FolioTaxID],
        [FolioDetailID],
        [TaxID],
        [Percentage],
        [Amount],
        [TaxName],
        [AccountCode],
        [Date],
        [TxnDateTime],
        [AmountInFC],
        [ConvertionRate],
        [CurrencyId],
        [Id],
        [RefDocNo]
    )
    SELECT
        [FolioTaxID],
        [FolioDetailID],
        [TaxID],
        [Percentage],
        [Amount],
        [TaxName],
        [AccountCode],
        [Date],
        [TxnDateTime],
        [AmountInFC],
        [ConvertionRate],
        [CurrencyId],
        [Id],
        [RefDocNo]
    FROM FoliowiseTaxDetails
    WHERE FolioDetailID IN (SELECT FolioDetailID FROM FolioDetails WHERE FolioHeaderID = @FolioHeaderId);

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_FolioHeader_Settlements',
        @HeaderSnapshotId,
        'GP',
        'GPFOLIO',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @Uuid,
        @RoomId,
        @HeaderSnapshotId,
        'GuestPortalFolioSnapshotCreateLegacy';
END
GO
