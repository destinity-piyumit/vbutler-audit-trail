USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_FeedbackQuestionTypes_M_Delete]
(
    @Id INT,
    @PropertyId INT
)
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM GuestPortal_FeedbackQuestionTypes WITH (NOLOCK) WHERE Id = @Id)
    BEGIN
        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_FeedbackQuestionTypes',
            @Id,
            'GP',
            'GPCONFIG',
            'D',
            -1,
            @PropertyId,
            NULL,
            NULL,
            NULL,
            @Id,
            'FeedbackQuestionTypeDelete';

        DELETE FROM GuestPortal_FeedbackQuestionTypes
        WHERE Id = @Id
          AND PropertyId = @PropertyId;
    END
    ELSE
    BEGIN
        RAISERROR('No record exists.',16,1)
    END
END
GO
