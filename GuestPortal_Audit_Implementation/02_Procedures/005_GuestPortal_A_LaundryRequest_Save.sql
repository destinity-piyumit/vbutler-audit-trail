USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_LaundryRequest_Save]
    @SelectedLaundryItems NVARCHAR(MAX),
    @GrandTotal DECIMAL(18,2),
    @ReservationHeaderId INT,
    @PropertyId INT,
    @GuestPortalHeaderId INT,
    @Date DATETIME
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @AuditUserId INT = -1,
            @GuestPortalLaundryHeaderId INT,
            @DocumentNo NVARCHAR(50),
            @GuestPortalUuid NVARCHAR(MAX),
            @ReservationNo NVARCHAR(50),
            @RoomId INT = 0,
            @LoopId INT;

    DECLARE @InsertedLaundryDetails TABLE (Id INT);

    CREATE TABLE #LaundryHeaders (
        resId VARCHAR(20),
        roomId VARCHAR(20),
        guestProfileId VARCHAR(20),
        guestName VARCHAR(200)
    );

    CREATE TABLE #LaundryItems (
        resId VARCHAR(20),
        roomId VARCHAR(20),
        guestProfileId VARCHAR(20),
        guestName VARCHAR(200),
        itemId INT,
        itemName VARCHAR(200),
        categoryId INT,
        categoryName VARCHAR(100),
        propertyId INT,
        taxGroupId INT,
        currencyCode VARCHAR(10),
        chargeTypeId VARCHAR(10),
        chargeTypeName VARCHAR(200),
        sellingPrice DECIMAL(10,2),
        quantity INT
    );

    INSERT INTO #LaundryHeaders
    SELECT
        resId,
        roomId,
        guestProfileId,
        guestName
    FROM OPENJSON(@SelectedLaundryItems)
    WITH (
        resId VARCHAR(20),
        roomId VARCHAR(20),
        guestProfileId VARCHAR(20),
        guestName VARCHAR(200)
    );

    INSERT INTO #LaundryItems
    (
        itemId,
        itemName,
        categoryId,
        categoryName,
        propertyId,
        taxGroupId,
        currencyCode,
        chargeTypeId,
        chargeTypeName,
        sellingPrice,
        quantity
    )
    SELECT
        itemId,
        itemName,
        categoryId,
        categoryName,
        propertyId,
        taxGroupId,
        currencyCode,
        chargeTypeId,
        chargeTypeName,
        sellingPrice,
        quantity
    FROM OPENJSON(@SelectedLaundryItems, '$.items')
    WITH (
        itemId INT,
        itemName VARCHAR(200),
        categoryId INT,
        categoryName VARCHAR(100),
        propertyId INT,
        taxGroupId INT,
        currencyCode VARCHAR(10),
        chargeTypeId VARCHAR(10),
        chargeTypeName VARCHAR(200),
        sellingPrice DECIMAL(10,2),
        quantity INT
    );

    EXEC UpdateNextDocNoWithUpdate 'GPL', @PropertyId, @DocumentNo OUTPUT;

    SELECT TOP 1
        @RoomId = TRY_CONVERT(INT, roomId)
    FROM #LaundryHeaders;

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

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    IF ISNULL(@GuestPortalUuid, '') = ''
    BEGIN
        SET @GuestPortalUuid = LOWER(CONVERT(NVARCHAR(36), NEWID()));
    END

    INSERT INTO dbo.GuestPortal_LaundryHeaders
    (
        GuestPortalHeaderId,
        ReservationHeaderId,
        RoomId,
        DocumentNo,
        GuestId,
        GuestName,
        [Address],
        PropertyId,
        CreatedUserId,
        CreatedDateTime,
        ChargeDateTime,
        Uuid
    )
    SELECT
        @GuestPortalHeaderId,
        @ReservationHeaderId,
        roomId,
        @DocumentNo,
        guestProfileId,
        guestName,
        '',
        @PropertyId,
        1,
        GETDATE(),
        @Date,
        @GuestPortalUuid
    FROM #LaundryHeaders;

    SET @GuestPortalLaundryHeaderId = SCOPE_IDENTITY();

    INSERT INTO dbo.GuestPortal_LaundryDetails
    (
        GuestPortalLaundryHeaderId,
        LaundryItemCategoryId,
        LaundryItemId,
        ChargeTypeId,
        Quantity,
        UnitPrice,
        Price,
        TaxGroupId,
        Remarks
    )
    OUTPUT inserted.Id INTO @InsertedLaundryDetails(Id)
    SELECT
        @GuestPortalLaundryHeaderId,
        categoryId,
        itemId,
        chargeTypeId,
        quantity,
        sellingPrice,
        sellingPrice * quantity,
        taxGroupId,
        ''
    FROM #LaundryItems;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_LaundryHeaders',
        @GuestPortalLaundryHeaderId,
        'GP',
        'GPLAUNDRY',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @GuestPortalLaundryHeaderId,
        'LaundryHeaderCreate';

    WHILE EXISTS (SELECT 1 FROM @InsertedLaundryDetails)
    BEGIN
        SELECT TOP 1 @LoopId = Id
        FROM @InsertedLaundryDetails
        ORDER BY Id;

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_LaundryDetails',
            @LoopId,
            'GP',
            'GPLAUNDRY',
            'I',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @GuestPortalLaundryHeaderId,
            'LaundryDetailCreate';

        DELETE FROM @InsertedLaundryDetails
        WHERE Id = @LoopId;
    END

    DROP TABLE #LaundryItems;
    DROP TABLE #LaundryHeaders;
END
GO
