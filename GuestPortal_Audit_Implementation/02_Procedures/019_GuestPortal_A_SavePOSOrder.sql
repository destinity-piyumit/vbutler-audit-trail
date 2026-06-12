USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_SavePOSOrder]
    @OrderList NVARCHAR(MAX),
    @GuestId INT,
    @ReservationHeaderId INT,
    @PropertyId INT,
    @ReservationNo NVARCHAR(50),
    @UserId INT = 1
AS
BEGIN
    DECLARE @DocumentNo NVARCHAR(50),
            @OrderNo NVARCHAR(50),
            @Id INT,
            @Type NVARCHAR(10) = 'P',
            @RequestTypeId INT,
            @CreateDateTime DATETIME = GETDATE(),
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1,
            @LoopId INT;

    DECLARE @InsertedPOSDetails TABLE (Id INT);

    IF NOT EXISTS (SELECT 1 FROM sys.tables WHERE name = 'GuestPortal_GuestPortal_A_SavePOSOrder_Para')
    BEGIN
        SELECT *
        INTO GuestPortal_GuestPortal_A_SavePOSOrder_Para
        FROM
        (
            SELECT
                @OrderList AS OrderList,
                @GuestId AS GuestId,
                @ReservationHeaderId AS ReservationHeaderId,
                @PropertyId AS PropertyId,
                @ReservationNo AS ReservationNo,
                @UserId AS UserId,
                GETDATE() AS TxnDate
        ) AS X;
    END
    ELSE
    BEGIN
        INSERT INTO GuestPortal_GuestPortal_A_SavePOSOrder_Para
        VALUES (@OrderList, @GuestId, @ReservationHeaderId, @PropertyId, @ReservationNo, @UserId, GETDATE());
    END

    EXEC UpdateNextDocNoWithUpdate 'GPOS', @PropertyId, @DocumentNo OUTPUT;

    CREATE TABLE #TempOrderDetails
    (
        ItemId NVARCHAR(50),
        Price DECIMAL(18,10),
        Quantity INT,
        Name NVARCHAR(MAX)
    );

    INSERT INTO #TempOrderDetails
    (
        ItemId,
        Price,
        Quantity,
        Name
    )
    SELECT
        ItemId,
        Price,
        Quantity,
        Name
    FROM OPENJSON(@OrderList, '$.ItemDetails')
    WITH
    (
        ItemId NVARCHAR(50) '$.MenuItemID',
        Price DECIMAL(18,10) '$.Rate',
        Quantity INT '$.Quantity',
        Name NVARCHAR(MAX) '$.Name'
    );

    SELECT @RequestTypeId = Id
    FROM GuestPortal_RequestTypes WITH (NOLOCK)
    WHERE Code = @Type;

    INSERT INTO dbo.GuestPortal_POSOrderHeader
    (
        GuestId,
        ReservationHeaderId,
        ReservationNo,
        DocumentNo,
        PropertyId,
        TxnDateTime,
        TxnUserId,
        POSOrderNo,
        RequestTypeId
    )
    SELECT
        @GuestId,
        @ReservationHeaderId,
        @ReservationNo,
        @DocumentNo,
        @PropertyId,
        GETDATE(),
        @UserId,
        @OrderNo,
        @RequestTypeId;

    SET @Id = SCOPE_IDENTITY();

    INSERT INTO dbo.GuestPortal_POSOrderDetail
    (
        OrderHeaderId,
        ItemId,
        Name,
        Price,
        Quantity
    )
    OUTPUT inserted.Id INTO @InsertedPOSDetails(Id)
    SELECT
        @Id,
        ItemId,
        Name,
        Price,
        Quantity
    FROM #TempOrderDetails WITH (NOLOCK);

    SELECT TOP 1 @RoomId = RoomId
    FROM InHouseReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId;

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestId IS NULL OR GuestProfileId = @GuestId)
    ORDER BY Id DESC;

    EXEC GuestPortal_A_Notification_Save
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @GuestPortalHeaderId = 0,
        @Title = '',
        @Description = '',
        @Type = 'POS',
        @PropertyId = @PropertyId,
        @CreateDateTime = @CreateDateTime,
        @AuditProcessCode = N'GPPOS';

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_POSOrderHeader',
        @Id,
        'GP',
        'GPPOS',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @Id,
        'POSOrderCreate';

    WHILE EXISTS (SELECT 1 FROM @InsertedPOSDetails)
    BEGIN
        SELECT TOP 1 @LoopId = Id
        FROM @InsertedPOSDetails
        ORDER BY Id;

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_POSOrderDetail',
            @LoopId,
            'GP',
            'GPPOS',
            'I',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @Id,
            'POSOrderDetailCreate';

        DELETE FROM @InsertedPOSDetails
        WHERE Id = @LoopId;
    END

    DROP TABLE #TempOrderDetails;

    SELECT @DocumentNo AS DocumentNo;
END
GO
