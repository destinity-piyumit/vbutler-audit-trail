USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_W_GRC_Save]
    @FirstName NVARCHAR(200),
    @LastName NVARCHAR(200),
    @DOB DATETIME,
    @Address NVARCHAR(500),
    @PassportNIC NVARCHAR(50),
    @IsActive BIT,
    @SalutationId INT,
    @CountryId INT,
    @NationalityId INT,
    @PhoneNo NVARCHAR(50),
    @PrevDestination NVARCHAR(200),
    @NextDestination NVARCHAR(200),
    @PaymentMode NVARCHAR(50),
    @Signature NVARCHAR(200),
    @Email NVARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Id INT,
            @AuditUserId INT = -1;

    INSERT INTO [dbo].[GuestPortal_GRC]
    (
        [FirstName],
        [LastName],
        [DOB],
        [HomeAddress],
        [PassportNo],
        [IsActive],
        [SalutationId],
        [CountryId],
        [NationalityId],
        [CreatedDateTime],
        [LastEditedDateTime],
        [PhoneNo],
        [PrevDestination],
        [NextDestination],
        [PaymentMode],
        [Signature],
        [Email]
    )
    VALUES
    (
        @FirstName,
        @LastName,
        @DOB,
        @Address,
        @PassportNIC,
        @IsActive,
        @SalutationId,
        @CountryId,
        @NationalityId,
        GETDATE(),
        GETDATE(),
        @PhoneNo,
        @PrevDestination,
        @NextDestination,
        @PaymentMode,
        @Signature,
        @Email
    );

    SET @Id = SCOPE_IDENTITY();

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_GRC',
        @Id,
        'GP',
        'GPCHECKIN',
        'I',
        @AuditUserId,
        0,
        NULL,
        NULL,
        NULL,
        @Id,
        'GuestRegistrationCardCreate';
END
GO
