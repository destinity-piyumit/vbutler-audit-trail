USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_Logins_Save]
    @ReservationHeaderId INT,
    @Username NVARCHAR(50),
    @Password NVARCHAR(50),
    @GuestName NVARCHAR(250),
    @PropertyId INT,
    @UserId INT,
    @Email NVARCHAR(250),
    @GuestProfileId INT = 0
AS
BEGIN
    DECLARE @IsActive BIT = 1,
            @Id INT;

    IF NOT EXISTS (SELECT 1 FROM GuestPortal_Logins WHERE ReservationHeaderId = @ReservationHeaderId AND Username = @Email)
    BEGIN
        INSERT INTO [dbo].[GuestPortal_Logins]
        (
            [ReservationHeaderId],
            [Username],
            [Password],
            [GuestProfileId],
            [IsActive],
            [PropertyId]
        )
        VALUES
        (
            @ReservationHeaderId,
            @Email,
            @Password,
            @GuestProfileId,
            @IsActive,
            @PropertyId
        );

        SELECT @Id = SCOPE_IDENTITY();

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_Logins',
            @Id,
            'GP',
            'GPLOGIN',
            'I',
            @UserId,
            @PropertyId,
            NULL,
            NULL,
            NULL,
            @ReservationHeaderId,
            'GuestPortalLoginCreate';
    END
    ELSE
    BEGIN
        RAISERROR ('The username you entered is already in use for the Guest Portal',16,1);
    END
END
GO
