USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_VisitPlaces_Delete]
    @Id INT = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @PropertyId INT;

    SELECT @PropertyId = PropertyId
    FROM GuestPortal_VisitPlaces WITH (NOLOCK)
    WHERE Id = @Id;

    BEGIN TRY
        BEGIN TRANSACTION

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_VisitPlaces',
            @Id,
            'GP',
            'GPVISIT',
            'D',
            -1,
            @PropertyId,
            NULL,
            NULL,
            NULL,
            @Id,
            'VisitPlaceDelete';

        DELETE FROM GuestPortal_VisitPlaces
        WHERE Id = @Id;

        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO
