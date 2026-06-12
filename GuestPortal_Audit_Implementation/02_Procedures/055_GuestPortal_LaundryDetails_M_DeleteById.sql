USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_LaundryDetails_M_DeleteById]
    @ReservationHeaderId INT,
    @PropertyId INT,
    @GuestPortal_LaundryDetailsId INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ReservationNo NVARCHAR(50),
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250);

    SELECT @ReservationNo = ReservationNo
    FROM ReservationHeaders WITH (NOLOCK)
    WHERE Id = @ReservationHeaderId;

    IF @ReservationNo IS NULL
    BEGIN
        SELECT @ReservationNo = ReservationNo
        FROM InHouseReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;
    END

    SELECT TOP 1 @RoomId = RoomId
    FROM GuestPortal_LaundryDetails WITH (NOLOCK)
    WHERE Id = @GuestPortal_LaundryDetailsId
      AND ReservationHeaderId = @ReservationHeaderId
      AND PropertyId = @PropertyId;

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_LaundryDetails',
        @GuestPortal_LaundryDetailsId,
        'GP',
        'GPLAUNDRY',
        'D',
        -1,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @GuestPortal_LaundryDetailsId,
        'LaundryDetailDelete';

    DELETE FROM GuestPortal_LaundryDetails
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND PropertyId = @PropertyId
      AND Id = @GuestPortal_LaundryDetailsId;
END
GO
