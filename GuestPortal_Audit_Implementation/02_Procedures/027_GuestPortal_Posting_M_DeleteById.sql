USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_Posting_M_DeleteById]
    @Id INT,
    @PropertyId INT,
    @ReservationHeaderId INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @ReservationNo NVARCHAR(50),
            @RoomId INT,
            @GuestProfileId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT @ReservationNo = ReservationNo
        FROM InhouseReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;

        SELECT TOP 1 @RoomId = RoomId
        FROM InHouseReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;

        SELECT TOP 1 @GuestProfileId = GuestProfileId
        FROM InhouseReservationProfiles WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND GuestProfileTypeId = 1;
    END
    ELSE
    BEGIN
        SELECT @ReservationNo = ReservationNo
        FROM ReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;

        SELECT TOP 1 @RoomId = RoomId
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;

        SELECT TOP 1 @GuestProfileId = GuestProfileId
        FROM ReservationProfiles WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND GuestProfileTypeId = 1;
    END

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
      AND (@GuestProfileId IS NULL OR GuestProfileId = @GuestProfileId)
    ORDER BY Id DESC;

    DELETE FROM GuestPortal_Posting
    WHERE PropertyId = @PropertyId
      AND ReservationHeaderId = @ReservationHeaderId
      AND Id = @Id;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_Posting',
        @Id,
        'GP',
        'GPPAY',
        'D',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @Id,
        'GuestPostingDelete';
END
GO
