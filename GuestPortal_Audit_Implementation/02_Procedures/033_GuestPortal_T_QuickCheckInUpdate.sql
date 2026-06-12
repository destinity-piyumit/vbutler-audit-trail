USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_T_QuickCheckInUpdate]
    @ReservationHeaderId INT,
    @qCheckIns NVARCHAR(MAX),
    @CheckInRemark NVARCHAR(50),
    @UserId INT,
    @PropertyId INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id BIGINT,
            @ReservationNo NVARCHAR(50),
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250);

    SET @CheckInRemark = 'vButler Self CheckIn';

    INSERT INTO GuestPortal_QuickCheckInUpdate_Params
    (
        ReservationHeaderId,
        qCheckIns,
        CheckInRemark,
        UserId,
        PropertyId,
        CreatedDateTime
    )
    VALUES
    (
        @ReservationHeaderId,
        @qCheckIns,
        @CheckInRemark,
        @UserId,
        @PropertyId,
        GETDATE()
    );

    SET @Id = SCOPE_IDENTITY();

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

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_QuickCheckInUpdate_Params',
        @Id,
        'GP',
        'GPCHECKIN',
        'I',
        @UserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @Id,
        'QuickCheckInPayloadSave';

    EXEC Reservation_T_QuickCheckInUpdate
        @qCheckIns = @qCheckIns,
        @CheckInRemark = @CheckInRemark,
        @UserId = @UserId,
        @PropertyId = @PropertyId;
END
GO
