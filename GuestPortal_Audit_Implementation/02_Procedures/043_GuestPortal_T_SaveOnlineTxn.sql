USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_T_SaveOnlineTxn]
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
            @Amount DECIMAL(18,10),
            @ChargeAmount DECIMAL(18,10),
            @TaxAmount DECIMAL(18,10),
            @RoomId INT,
            @HeaderSnapshotId INT,
            @AuditUserId INT = -1;

    SELECT @ReservationNo = ReservationNo
    FROM InhouseReservationHeaders WITH (NOLOCK)
    WHERE Id = @ReservationHeaderId;

    DECLARE @Attempts INT;
    SELECT @Attempts = COUNT(*)
    FROM GuestPortal_FolioHeader_Settlements WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND PropertyId = @PropertyId;

    SET @Attempts = ISNULL(@Attempts, 0) + 1;
    SET @DocumentNo = @ReservationNo + '_MS_' + CONVERT(NVARCHAR(50), @Attempts);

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
        [ActualAmount],
        [DocumentNo]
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
        [ActualAmount],
        @DocumentNo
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
        [RefDocNo],
        [DocumentNo]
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
        [RefDocNo],
        @DocumentNo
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
        'GuestPortalFolioSnapshotCreate';

    SELECT @ChargeAmount = SUM(AmountInFC)
    FROM GuestPortal_FolioDetails_Settlements
    WHERE FolioHeaderID = @FolioHeaderID
      AND DocumentNo = @DocumentNo;

    SELECT @TaxAmount = SUM(AmountInFC)
    FROM GuestPortal_FoliowiseTaxDetails_Settlements
    WHERE FolioDetailID IN (SELECT FolioDetailID FROM GuestPortal_FolioDetails_Settlements WHERE FolioHeaderID = @FolioHeaderID AND DocumentNo = @DocumentNo)
      AND DocumentNo = @DocumentNo;

    SET @Amount = @ChargeAmount + @TaxAmount;

    SELECT @Amount AS Amount, @DocumentNo AS OrderNo;
END
GO
