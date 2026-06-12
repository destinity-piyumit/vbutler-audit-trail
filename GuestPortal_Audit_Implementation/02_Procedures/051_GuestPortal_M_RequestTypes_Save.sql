USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_M_RequestTypes_Save]
    @Id INT,
    @Code NVARCHAR(10),
    @Icon NVARCHAR(MAX),
    @Name NVARCHAR(500),
    @Description NVARCHAR(MAX),
    @DisplayOrder INT,
    @IsActive BIT,
    @UserId INT
AS
BEGIN
    IF @Id > 0
    BEGIN
        UPDATE GuestPortal_RequestTypes
        SET [Name] = @Name,
            [Description] = @Description,
            [DisplayOrder] = @DisplayOrder,
            IsActive = @IsActive,
            Icon = ISNULL(@Icon, Icon)
        WHERE Id = @Id
          AND Code = @Code;

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_RequestTypes',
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
            'RequestTypeUpdate';
    END
    ELSE
    BEGIN
        INSERT INTO GuestPortal_RequestTypes
        (
            [Name],
            [Code],
            [IsActive],
            [Icon],
            [Description],
            [DisplayOrder]
        )
        VALUES
        (
            @Name,
            @Code,
            @IsActive,
            @Icon,
            @Description,
            @DisplayOrder
        );

        SET @Id = SCOPE_IDENTITY();

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_RequestTypes',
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
            'RequestTypeCreate';
    END
END
GO
