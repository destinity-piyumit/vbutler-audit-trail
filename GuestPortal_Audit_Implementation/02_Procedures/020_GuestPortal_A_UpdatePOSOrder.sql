USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_UpdatePOSOrder]
    @OrderResponse NVARCHAR(MAX),
    @DocumentNo NVARCHAR(50)
AS
BEGIN
    DECLARE @OrderNo NVARCHAR(50),
            @PropertyId INT,
            @ReservationNo NVARCHAR(50),
            @ReservationHeaderId INT,
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @OrderHeaderId INT,
            @AuditUserId INT = -1;

    SELECT *
    INTO #TempOrderResponse
    FROM OPENJSON(@OrderResponse)
    WITH
    (
        Message NVARCHAR(50) '$.message',
        OrderNo NVARCHAR(50) '$.OrderNo'
    );

    SELECT @OrderNo = OrderNo FROM #TempOrderResponse;

    UPDATE dbo.GuestPortal_POSOrderHeader
    SET POSOrderNo = @OrderNo,
        OrderResponse = @OrderResponse
    WHERE DocumentNo = @DocumentNo;

    SELECT TOP 1
        @OrderHeaderId = Id,
        @PropertyId = PropertyId,
        @ReservationNo = ReservationNo,
        @ReservationHeaderId = ReservationHeaderId
    FROM GuestPortal_POSOrderHeader WITH (NOLOCK)
    WHERE DocumentNo = @DocumentNo;

    SELECT TOP 1 @RoomId = RoomId
    FROM InHouseReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId;

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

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
        'POSOrderResponseUpdate';

    DROP TABLE #TempOrderResponse;
END
GO
