USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_HotelPromotions_Delete]
    @Id INT = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @PropertyId INT;

    SELECT @PropertyId = PropertyId
    FROM GuestPortal_HotelPromotions WITH (NOLOCK)
    WHERE Id = @Id;

    BEGIN TRY
        BEGIN TRANSACTION

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_HotelPromotions',
            @Id,
            'GP',
            'GPPROMO',
            'D',
            -1,
            @PropertyId,
            NULL,
            NULL,
            NULL,
            @Id,
            'HotelPromotionDelete';

        DELETE FROM GuestPortal_HotelPromotions
        WHERE Id = @Id;

        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO
