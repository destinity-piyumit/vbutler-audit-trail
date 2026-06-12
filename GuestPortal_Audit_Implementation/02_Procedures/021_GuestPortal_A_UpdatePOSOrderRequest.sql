USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_UpdatePOSOrderRequest]
    @RequestBody NVARCHAR(MAX),
    @ReservationHeaderId INT,
    @PropertyId INT,
    @DocumentNo NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @OrderHeaderId INT,
            @ReservationNo NVARCHAR(50),
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    UPDATE GuestPortal_POSOrderHeader
    SET OrderRequest = @RequestBody
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND DocumentNo = @DocumentNo
      AND PropertyId = @PropertyId;

    SELECT TOP 1
        @OrderHeaderId = Id,
        @ReservationNo = ReservationNo
    FROM GuestPortal_POSOrderHeader WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND DocumentNo = @DocumentNo
      AND PropertyId = @PropertyId;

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
        'POSOrderRequestUpdate';
END
GO
