USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_VisitPlaces_Save]
(
    @Id INT = 0,
    @Name NVARCHAR(MAX),
    @Description NVARCHAR(MAX),
    @ImageUrl NVARCHAR(MAX),
    @DisplayOrder INT,
    @GoogleMapUrl NVARCHAR(MAX) = NULL,
    @Duration NVARCHAR(500) = NULL,
    @Distance NVARCHAR(500) = NULL,
    @IsActive BIT,
    @PropertyId INT = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        BEGIN TRANSACTION

        IF (@Id = 0)
        BEGIN
            INSERT INTO [dbo].[GuestPortal_VisitPlaces]
            (
                [Name],
                [Description],
                [ImageUrl],
                GoogleMapUrl,
                Duration,
                Distance,
                [IsActive],
                [PropertyId],
                DisplayOrder
            )
            VALUES
            (
                @Name,
                @Description,
                @ImageUrl,
                @GoogleMapUrl,
                @Duration,
                @Distance,
                @IsActive,
                @PropertyId,
                @DisplayOrder
            );

            SET @Id = SCOPE_IDENTITY();

            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestPortal_VisitPlaces',
                @Id,
                'GP',
                'GPVISIT',
                'I',
                -1,
                @PropertyId,
                NULL,
                NULL,
                NULL,
                @Id,
                'VisitPlaceCreate';
        END
        ELSE
        BEGIN
            UPDATE [dbo].[GuestPortal_VisitPlaces]
            SET [Name] = @Name,
                [Description] = @Description,
                [ImageUrl] = ISNULL(@ImageUrl, ImageUrl),
                GoogleMapUrl = @GoogleMapUrl,
                Duration = @Duration,
                [DisplayOrder] = @DisplayOrder,
                Distance = @Distance,
                [IsActive] = @IsActive,
                [PropertyId] = @PropertyId
            WHERE [Id] = @Id;

            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestPortal_VisitPlaces',
                @Id,
                'GP',
                'GPVISIT',
                'U',
                -1,
                @PropertyId,
                NULL,
                NULL,
                NULL,
                @Id,
                'VisitPlaceUpdate';
        END

        COMMIT TRANSACTION
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION
        DECLARE @Message VARCHAR(500)
        SET @Message = ERROR_MESSAGE()

        INSERT INTO GEN_ErrTable (ErrorNumber, ErrorSeverity, ErrorState, ErrorProcedure, ErrorLine, ErrorMessage, SysDate)
        VALUES (ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_PROCEDURE(), ERROR_LINE(), ERROR_MESSAGE(), GETDATE())

        RAISERROR(@Message, 16, 1)
    END CATCH
END
GO
