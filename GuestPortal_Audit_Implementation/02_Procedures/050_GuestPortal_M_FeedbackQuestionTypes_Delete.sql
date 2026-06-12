USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_M_FeedbackQuestionTypes_Delete]
    @Id INT
AS
BEGIN
    SET NOCOUNT ON;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_FeedbackQuestionTypes',
        @Id,
        'GP',
        'GPCONFIG',
        'D',
        -1,
        0,
        NULL,
        NULL,
        NULL,
        @Id,
        'FeedbackQuestionTypeDelete';

    DELETE FROM GuestPortal_FeedbackQuestionTypes
    WHERE Id = @Id;
END
GO
