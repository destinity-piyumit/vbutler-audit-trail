USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_WakeupCalls_Delete]
    @Id INT,
    @PropertyId INT,
    @ReservationHeaderId INT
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
    FROM GuestPortal_WakeupCalls WITH (NOLOCK)
    WHERE Id = @Id
      AND ReservationHeaderId = @ReservationHeaderId
      AND PropertyId = @PropertyId;

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_WakeupCalls',
        @Id,
        'GP',
        'GPWAKE',
        'D',
        -1,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @Id,
        'WakeupCallDelete';

    DELETE FROM [dbo].[GuestPortal_WakeupCalls]
    WHERE Id = @Id
      AND ReservationHeaderId = @ReservationHeaderId
      AND PropertyId = @PropertyId;
END
GO
