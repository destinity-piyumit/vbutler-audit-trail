USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_Preferences_SingleR_Update]
    @IsRead BIT,
    @PropertyId INT,
    @UserId INT,
    @GuestPortalHeaderId INT,
    @Id INT
AS
BEGIN
BEGIN TRY
    BEGIN TRANSACTION

    DECLARE @ReservationHeaderId INT,
            @ReservationNo NVARCHAR(50),
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1,
            @TargetTable NVARCHAR(128) = N'',
            @TargetId INT = @GuestPortalHeaderId,
            @Summary NVARCHAR(250) = N'NotificationReadUpdate';

    SELECT
        @ReservationHeaderId = ReservationHeaderId,
        @ReservationNo = ReservationNo,
        @RoomId = RoomId
    FROM GuestPortal_Notifications WITH (NOLOCK)
    WHERE Id = @Id
      AND GuestPortalHeaderId = @GuestPortalHeaderId
      AND PropertyId = @PropertyId;

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    UPDATE dbo.GuestPortal_Notifications
    SET IsRead = @IsRead
    WHERE PropertyId = @PropertyId
      AND Id = @Id
      AND GuestPortalHeaderId = @GuestPortalHeaderId;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_Notifications',
        @Id,
        'GP',
        'GPNOTIFY',
        'U',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @Id,
        @Summary;

    IF EXISTS (SELECT 1 FROM GuestPortal_Preferences WITH (NOLOCK) WHERE Id = @GuestPortalHeaderId AND PropertyId = @PropertyId)
    BEGIN
        SET @TargetTable = N'GuestPortal_Preferences';
        SET @Summary = N'PreferenceReadUpdate';

        UPDATE dbo.GuestPortal_Preferences
        SET IsRead = @IsRead
        WHERE PropertyId = @PropertyId
          AND Id = @GuestPortalHeaderId;
    END
    ELSE IF EXISTS (SELECT 1 FROM GuestPortal_LaundryDetails WITH (NOLOCK) WHERE Id = @GuestPortalHeaderId AND PropertyId = @PropertyId)
    BEGIN
        SET @TargetTable = N'GuestPortal_LaundryDetails';
        SET @Summary = N'LaundryDetailReadUpdate';

        UPDATE dbo.GuestPortal_LaundryDetails
        SET IsRead = @IsRead
        WHERE PropertyId = @PropertyId
          AND Id = @GuestPortalHeaderId;
    END
    ELSE IF EXISTS (SELECT 1 FROM GuestPortal_Posting WITH (NOLOCK) WHERE Id = @GuestPortalHeaderId AND PropertyId = @PropertyId)
    BEGIN
        SET @TargetTable = N'GuestPortal_Posting';
        SET @Summary = N'PostingReadUpdate';

        UPDATE dbo.GuestPortal_Posting
        SET IsRead = @IsRead
        WHERE PropertyId = @PropertyId
          AND Id = @GuestPortalHeaderId;
    END
    ELSE IF EXISTS (SELECT 1 FROM GuestPortal_StayChangeRequest WITH (NOLOCK) WHERE Id = @GuestPortalHeaderId AND PropertyId = @PropertyId)
    BEGIN
        SET @TargetTable = N'GuestPortal_StayChangeRequest';
        SET @Summary = N'StayChangeReadUpdate';

        UPDATE dbo.GuestPortal_StayChangeRequest
        SET IsRead = @IsRead
        WHERE PropertyId = @PropertyId
          AND Id = @GuestPortalHeaderId;
    END

    IF @TargetTable <> N''
    BEGIN
        EXEC HotelResWeb_AuditTail_WriteToLog
            @TargetTable,
            @TargetId,
            'GP',
            'GPNOTIFY',
            'U',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @TargetId,
            @Summary;
    END

    COMMIT TRANSACTION
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION
    DECLARE @Message VARCHAR(500)
    SET @Message = ERROR_MESSAGE()
    INSERT INTO GEN_ErrTable (ErrorNumber, ErrorSeverity, ErrorState, ErrorProcedure, ErrorLine, ErrorMessage, SysDate)
    VALUES (ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_PROCEDURE(), ERROR_LINE(), ERROR_MESSAGE(), GETDATE())

    RAISERROR(@Message,16,1)
END CATCH
END
GO
