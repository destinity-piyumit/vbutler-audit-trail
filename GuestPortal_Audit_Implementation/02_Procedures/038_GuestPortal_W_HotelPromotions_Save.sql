USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_HotelPromotions_Save]
    @Id INT,
    @Name NVARCHAR(500),
    @Description NVARCHAR(MAX),
    @ImageUrl NVARCHAR(MAX),
    @DisplayOrder INT,
    @IsActive BIT,
    @PropertyId INT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @FromDate DATETIME = '2025-04-11',
            @ToDate DATETIME = '2025-04-11';

    BEGIN TRY
        IF @Id = 0
        BEGIN
            INSERT INTO GuestPortal_HotelPromotions
            (
                [Name],
                [Description],
                [ImageUrl],
                [FromDate],
                [ToDate],
                [DisplayOrder],
                [IsActive],
                [PropertyId]
            )
            VALUES
            (
                @Name,
                @Description,
                @ImageUrl,
                @FromDate,
                @ToDate,
                @DisplayOrder,
                @IsActive,
                @PropertyId
            );

            SET @Id = SCOPE_IDENTITY();

            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestPortal_HotelPromotions',
                @Id,
                'GP',
                'GPPROMO',
                'I',
                -1,
                @PropertyId,
                NULL,
                NULL,
                NULL,
                @Id,
                'HotelPromotionCreate';
        END
        ELSE
        BEGIN
            UPDATE [dbo].[GuestPortal_HotelPromotions]
            SET [Name] = @Name,
                [Description] = @Description,
                [ImageUrl] = @ImageUrl,
                [FromDate] = @FromDate,
                [ToDate] = @ToDate,
                [DisplayOrder] = @DisplayOrder,
                [IsActive] = @IsActive
            WHERE Id = @Id
              AND PropertyId = @PropertyId;

            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestPortal_HotelPromotions',
                @Id,
                'GP',
                'GPPROMO',
                'U',
                -1,
                @PropertyId,
                NULL,
                NULL,
                NULL,
                @Id,
                'HotelPromotionUpdate';
        END
    END TRY
    BEGIN CATCH
        DECLARE @Message VARCHAR(500)
        SET @Message = ERROR_MESSAGE()

        INSERT INTO GEN_ErrTable (ErrorNumber, ErrorSeverity, ErrorState, ErrorProcedure, ErrorLine, ErrorMessage, SysDate)
        VALUES (ERROR_NUMBER(), ERROR_SEVERITY(), ERROR_STATE(), ERROR_PROCEDURE(), ERROR_LINE(), ERROR_MESSAGE(), GETDATE())

        INSERT INTO GuestPortal_ErrorLogs (ErrorSource, Error, Date)
        VALUES (ERROR_PROCEDURE(), ERROR_MESSAGE(), GETDATE())

        RAISERROR(@Message, 16, 1)
    END CATCH
END
GO
