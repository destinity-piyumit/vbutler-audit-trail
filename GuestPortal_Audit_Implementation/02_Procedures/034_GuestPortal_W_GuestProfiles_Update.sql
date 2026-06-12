USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_GuestProfiles_Update]
    @GuestProfileId INT,
    @Email NVARCHAR(500),
    @ReservationHeaderId INT,
    @UserId INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @PropertyId INT,
            @ReservationNo NVARCHAR(50),
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @LoginLogId BIGINT,
            @LoginId INT;

    SELECT TOP 1
        @PropertyId = PropertyId,
        @ReservationHeaderId = ReservationHeaderId,
        @GuestPortalUuid = Uuid,
        @LoginId = Id
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE GuestProfileId = @GuestProfileId
    ORDER BY Id DESC;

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
    FROM ReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY ReservationDate DESC;

    IF @RoomId IS NULL
    BEGIN
        SELECT TOP 1 @RoomId = RoomId
        FROM InhouseReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
        ORDER BY ReservationDate DESC;
    END

    IF EXISTS (SELECT 1 FROM GuestPortal_Logins WITH (NOLOCK) WHERE GuestProfileId = @GuestProfileId)
    BEGIN
        INSERT INTO [dbo].[GuestPortal_Logins_Logs]
        (
            [ReservationHeaderId],
            [OldUsername],
            [NewUsername],
            [GuestProfileId],
            [CreatedDateTime],
            [UserId]
        )
        SELECT
            ReservationHeaderId,
            Username,
            @Email,
            @GuestProfileId,
            GETDATE(),
            @UserId
        FROM GuestPortal_Logins
        WHERE GuestProfileId = @GuestProfileId;

        SET @LoginLogId = SCOPE_IDENTITY();

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_Logins_Logs',
            @LoginLogId,
            'GP',
            'GPPROFILE',
            'I',
            @UserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @GuestProfileId,
            'GuestPortalLoginEmailChangeLog';

        UPDATE A
        SET A.Username = @Email
        FROM GuestPortal_Logins A
        WHERE GuestProfileId = @GuestProfileId;

        SELECT TOP 1 @LoginId = Id
        FROM GuestPortal_Logins WITH (NOLOCK)
        WHERE GuestProfileId = @GuestProfileId
        ORDER BY Id DESC;

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_Logins',
            @LoginId,
            'GP',
            'GPPROFILE',
            'U',
            @UserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @GuestProfileId,
            'GuestPortalLoginEmailUpdate';
    END
END
GO
