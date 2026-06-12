USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_HotelPromotion_Delete]
    @Id INT,
    @PropertyId INT
AS
BEGIN
    SET NOCOUNT ON;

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

        DELETE FROM [dbo].[GuestPortal_HotelPromotions]
        WHERE Id = @Id
          AND PropertyId = @PropertyId;

        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION
        THROW
    END CATCH
END
GO
