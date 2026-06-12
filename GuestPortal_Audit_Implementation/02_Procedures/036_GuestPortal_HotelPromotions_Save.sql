USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_HotelPromotions_Save]
(
    @Id INT = 0,
    @Name NVARCHAR(MAX),
    @Description NVARCHAR(MAX),
    @ImageUrl NVARCHAR(MAX),
    @FromDate DATETIME,
    @ToDate DATETIME,
    @DisplayOrder INT,
    @AltTag NVARCHAR(500) = NULL,
    @Title NVARCHAR(500) = NULL,
    @RedirectUrl NVARCHAR(MAX) = NULL,
    @IsActive BIT,
    @PropertyId INT = NULL,
    @UserId INT = NULL
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @AuditUserId INT = ISNULL(@UserId, -1);

    BEGIN TRY
        BEGIN TRANSACTION

        IF (@Id = 0)
        BEGIN
            INSERT INTO [dbo].[GuestPortal_HotelPromotions]
            (
                [Name],
                [Description],
                [ImageUrl],
                [FromDate],
                [ToDate],
                [DisplayOrder],
                [AltTag],
                [Title],
                [RedirectUrl],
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
                @AltTag,
                @Title,
                @RedirectUrl,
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
                @AuditUserId,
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
            SET
                [Name] = @Name,
                [Description] = @Description,
                [ImageUrl] = ISNULL(@ImageUrl, ImageUrl),
                [FromDate] = @FromDate,
                [ToDate] = @ToDate,
                [DisplayOrder] = @DisplayOrder,
                [AltTag] = @AltTag,
                [Title] = @Title,
                [RedirectUrl] = @RedirectUrl,
                [IsActive] = @IsActive,
                [PropertyId] = @PropertyId
            WHERE [Id] = @Id;

            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestPortal_HotelPromotions',
                @Id,
                'GP',
                'GPPROMO',
                'U',
                @AuditUserId,
                @PropertyId,
                NULL,
                NULL,
                NULL,
                @Id,
                'HotelPromotionUpdate';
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
