USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_A_Sharer_DeleteById]
    @ReservationHeaderId INT,
    @GuestProfileId INT,
    @PropertyId INT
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

    IF @ReservationNo IS NULL
    BEGIN
        SELECT @ReservationNo = ReservationNo
        FROM CheckedOutReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;
    END

    SELECT TOP 1 @RoomId = RoomId
    FROM ReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY ReservationDate DESC;

    IF @RoomId IS NULL
    BEGIN
        SELECT TOP 1 @RoomId = RoomId
        FROM InHouseReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
        ORDER BY ReservationDate DESC;
    END

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    IF EXISTS (
        SELECT 1
        FROM ReservationProfiles RP WITH (NOLOCK)
        WHERE RP.GuestProfileId = @GuestProfileId
          AND ReservationHeaderId = @ReservationHeaderId
          AND PropertyId = @PropertyId
          AND GuestProfileTypeId = 2
    )
    BEGIN
        EXEC HotelResWeb_AuditTail_WriteToLog
            'ReservationProfiles',
            @ReservationHeaderId,
            'GP',
            'GPPROFILE',
            'D',
            -1,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @GuestProfileId,
            'ReservationSharerDelete';

        DELETE FROM ReservationProfiles
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND GuestProfileId = @GuestProfileId
          AND GuestProfileTypeId = 2
          AND PropertyId = @PropertyId;
    END
    ELSE IF EXISTS (
        SELECT 1
        FROM InHouseReservationProfiles RP WITH (NOLOCK)
        WHERE RP.GuestProfileId = @GuestProfileId
          AND ReservationHeaderId = @ReservationHeaderId
          AND PropertyId = @PropertyId
          AND GuestProfileTypeId = 2
    )
    BEGIN
        EXEC HotelResWeb_AuditTail_WriteToLog
            'InHouseReservationProfiles',
            @ReservationHeaderId,
            'GP',
            'GPPROFILE',
            'D',
            -1,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @GuestProfileId,
            'InHouseSharerDelete';

        DELETE FROM InHouseReservationProfiles
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND GuestProfileId = @GuestProfileId
          AND GuestProfileTypeId = 2
          AND PropertyId = @PropertyId;
    END
    ELSE IF EXISTS (
        SELECT 1
        FROM CheckedOutReservationProfiles RP WITH (NOLOCK)
        WHERE RP.GuestProfileId = @GuestProfileId
          AND ReservationHeaderId = @ReservationHeaderId
          AND PropertyId = @PropertyId
          AND GuestProfileTypeId = 2
    )
    BEGIN
        EXEC HotelResWeb_AuditTail_WriteToLog
            'CheckedOutReservationProfiles',
            @ReservationHeaderId,
            'GP',
            'GPPROFILE',
            'D',
            -1,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @GuestProfileId,
            'CheckedOutSharerDelete';

        DELETE FROM CheckedOutReservationProfiles
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND GuestProfileId = @GuestProfileId
          AND GuestProfileTypeId = 2
          AND PropertyId = @PropertyId;
    END
    ELSE
    BEGIN
        RAISERROR('Can not remove main guest',16,1)
    END
END
GO
