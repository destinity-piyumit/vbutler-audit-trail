USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_FeedbackQuestionTypes_M_Save]
(
    @Id INT,
    @Name NVARCHAR(100),
    @Description NVARCHAR(100),
    @DisplayOrder INT,
    @UserId INT,
    @Operation CHAR(1),
    @IsActive BIT,
    @PropertyId INT
)
AS
BEGIN
    SET NOCOUNT ON;

    IF (@Operation = 'I')
    BEGIN
        INSERT INTO GuestPortal_FeedbackQuestionTypes
        (
            [Name],
            [Description],
            [IsActive],
            [DisplayOrder],
            [PropertyId],
            [CreatedUserId],
            [CreatedDateTime],
            [ModifiedUserId],
            [ModifiedDateTime]
        )
        VALUES
        (
            @Name,
            @Description,
            @IsActive,
            @DisplayOrder,
            @PropertyId,
            @UserId,
            GETDATE(),
            @UserId,
            GETDATE()
        );

        SET @Id = SCOPE_IDENTITY();

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_FeedbackQuestionTypes',
            @Id,
            'GP',
            'GPCONFIG',
            'I',
            @UserId,
            @PropertyId,
            NULL,
            NULL,
            NULL,
            @Id,
            'FeedbackQuestionTypeCreate';
    END
    ELSE IF (@Operation = 'U')
    BEGIN
        IF EXISTS (SELECT 1 FROM Extensions WHERE Id = @Id)
        BEGIN
            UPDATE GuestPortal_FeedbackQuestionTypes
            SET Name = @Name,
                Description = @Description,
                DisplayOrder = @DisplayOrder,
                IsActive = @IsActive,
                ModifiedUserId = @UserId,
                ModifiedDateTime = GETDATE()
            WHERE Id = @Id;

            EXEC HotelResWeb_AuditTail_WriteToLog
                'GuestPortal_FeedbackQuestionTypes',
                @Id,
                'GP',
                'GPCONFIG',
                'U',
                @UserId,
                @PropertyId,
                NULL,
                NULL,
                NULL,
                @Id,
                'FeedbackQuestionTypeUpdate';
        END
        ELSE
        BEGIN
            RAISERROR('No record exists.',16,1)
        END
    END
    ELSE
    BEGIN
        RAISERROR('Invalid operation',16,1)
    END
END
GO
