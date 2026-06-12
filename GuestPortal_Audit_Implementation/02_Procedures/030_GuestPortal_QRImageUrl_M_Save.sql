USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_QRImageUrl_M_Save]
    @ImageUrl NVARCHAR(MAX) = NULL,
    @ReservationHeaderId INT
AS
BEGIN
BEGIN TRY
BEGIN TRANSACTION

    SET NOCOUNT ON;

    DECLARE @PropertyId INT,
            @ReservationNo NVARCHAR(50),
            @RoomId INT,
            @GuestProfileId INT,
            @LoginId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    SELECT TOP 1
        @LoginId = Id,
        @GuestProfileId = GuestProfileId,
        @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    IF EXISTS (SELECT 1 FROM InhouseReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SELECT
            @PropertyId = PropertyId,
            @ReservationNo = ReservationNo
        FROM InhouseReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;

        SELECT TOP 1 @RoomId = RoomId
        FROM InHouseReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END
    ELSE
    BEGIN
        SELECT
            @PropertyId = PropertyId,
            @ReservationNo = ReservationNo
        FROM ReservationHeaders WITH (NOLOCK)
        WHERE Id = @ReservationHeaderId;

        SELECT TOP 1 @RoomId = RoomId
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END

    IF @ImageUrl IS NULL OR @ImageUrl = '300'
    BEGIN
        SET @ImageUrl = 'IMAGES/NOIMAGE.PNG';
    END
    ELSE
    BEGIN
        UPDATE GuestPortal_Logins
        SET QRImage = @ImageUrl
        WHERE ReservationHeaderId = @ReservationHeaderId;

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_Logins',
            @LoginId,
            'GP',
            'GPLOGIN',
            'U',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @LoginId,
            'LoginQRImageUpdate';
    END

    COMMIT TRANSACTION
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION
    DECLARE @Message VARCHAR(500)
    SET @Message = ERROR_MESSAGE()

    INSERT INTO GEN_ErrTable (ErrorNumber,ErrorSeverity,ErrorState,ErrorProcedure,ErrorLine,ErrorMessage,SysDate)
    VALUES (ERROR_NUMBER(),ERROR_SEVERITY(),ERROR_STATE(),ERROR_PROCEDURE(),ERROR_LINE(),ERROR_MESSAGE(),GETDATE())
    RAISERROR(@Message,16,1)
END CATCH
END
GO
