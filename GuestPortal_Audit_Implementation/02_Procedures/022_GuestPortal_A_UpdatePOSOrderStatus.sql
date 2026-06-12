USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_UpdatePOSOrderStatus]
    @UpdatePOSOrderStatusJson NVARCHAR(MAX)
AS
BEGIN
    SELECT *
    INTO #Temp_UpdatePOSOrderStatus
    FROM OPENJSON(@UpdatePOSOrderStatusJson)
    WITH
    (
        DocumentNo NVARCHAR(50) '$.DocumentNo',
        [Status] NVARCHAR(50) '$.Status',
        PropertyId INT '$.PropertyId',
        OrderStatusDateTime DATETIME '$.OrderStatusDateTime'
    );

    DECLARE @DocumentNo NVARCHAR(50),
            @Status NVARCHAR(500),
            @PropertyId INT,
            @OrderStatusDateTime DATETIME,
            @ReservationNo NVARCHAR(50),
            @ReservationHeaderId INT,
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @OrderHeaderId INT,
            @StatusId INT,
            @AuditUserId INT = -1;

    SELECT
        @DocumentNo = DocumentNo,
        @Status = [Status],
        @PropertyId = PropertyId,
        @OrderStatusDateTime = OrderStatusDateTime
    FROM #Temp_UpdatePOSOrderStatus;

    INSERT INTO dbo.GuestPortal_POSOrderHeaderWiseStatuses
    (
        DocumentNo,
        [Status],
        StatusCreatedDateTime,
        PropertyId,
        CreatedDateTime
    )
    VALUES
    (
        @DocumentNo,
        @Status,
        @OrderStatusDateTime,
        @PropertyId,
        GETDATE()
    );

    SET @StatusId = SCOPE_IDENTITY();

    IF EXISTS (SELECT 1 FROM GuestPortal_POSOrderHeader WHERE POSOrderNo = @DocumentNo)
    BEGIN
        UPDATE A
        SET [Status] = @Status,
            StatusCreatedDateTime = @OrderStatusDateTime
        FROM GuestPortal_POSOrderHeader A
        WHERE A.POSOrderNo = @DocumentNo
          AND PropertyId = @PropertyId;
    END
    ELSE
    BEGIN
        RAISERROR('POS Order No not found. Please check the document number.', 16, 1);
        RETURN;
    END

    SELECT TOP 1
        @OrderHeaderId = Id,
        @ReservationNo = ReservationNo,
        @ReservationHeaderId = ReservationHeaderId
    FROM GuestPortal_POSOrderHeader WITH (NOLOCK)
    WHERE POSOrderNo = @DocumentNo
      AND PropertyId = @PropertyId;

    SELECT TOP 1 @RoomId = RoomId
    FROM InHouseReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId;

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_POSOrderHeaderWiseStatuses',
        @StatusId,
        'GP',
        'GPPOS',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @StatusId,
        'POSOrderStatusCreate';

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_POSOrderHeader',
        @OrderHeaderId,
        'GP',
        'GPPOS',
        'U',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @OrderHeaderId,
        'POSOrderStatusUpdate';

    DROP TABLE #Temp_UpdatePOSOrderStatus;
END
GO
