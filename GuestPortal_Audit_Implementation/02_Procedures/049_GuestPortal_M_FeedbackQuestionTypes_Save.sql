USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_M_FeedbackQuestionTypes_Save]
    @Id INT,
    @Name NVARCHAR(500),
    @Description NVARCHAR(MAX),
    @DisplayOrder INT,
    @IsActive BIT,
    @UserId INT
AS
BEGIN
    SET NOCOUNT ON;

    IF @Id > 0
    BEGIN
        UPDATE GuestPortal_FeedbackQuestionTypes
        SET [Name] = @Name,
            [Description] = @Description,
            [DisplayOrder] = @DisplayOrder,
            IsActive = @IsActive,
            [ModifiedUserId] = @UserId,
            [ModifiedDateTime] = GETDATE()
        WHERE Id = @Id;

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_FeedbackQuestionTypes',
            @Id,
            'GP',
            'GPCONFIG',
            'U',
            @UserId,
            0,
            NULL,
            NULL,
            NULL,
            @Id,
            'FeedbackQuestionTypeUpdate';
    END
    ELSE
    BEGIN
        INSERT INTO GuestPortal_FeedbackQuestionTypes
        (
            [Name],
            [Description],
            [IsActive],
            [DisplayOrder],
            [CreatedUserId],
            [CreatedDateTime]
        )
        VALUES
        (
            @Name,
            @Description,
            @IsActive,
            @DisplayOrder,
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
            0,
            NULL,
            NULL,
            NULL,
            @Id,
            'FeedbackQuestionTypeCreate';
    END
END
GO
