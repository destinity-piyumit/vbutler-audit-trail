USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_API_MobilePOSSendDocument_Logs_Save]
(
    @WhatsappNo NVARCHAR(50),
    @Email NVARCHAR(100),
    @GuestName NVARCHAR(100),
    @OrderNo NVARCHAR(50),
    @Outlet NVARCHAR(100),
    @ReservationNo NVARCHAR(50),
    @Remark NVARCHAR(MAX),
    @PropertyId INT,
    @WhatsAppMsgText NVARCHAR(MAX),
    @IsAttachmentExists NVARCHAR(10),
    @DocumentUrl NVARCHAR(MAX)
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @LogId INT,
            @ReservationHeaderId INT,
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    INSERT INTO dbo.GuestPortal_MobilePOSSendDocument_Logs
    (
        WhatsappNo,
        Email,
        GuestName,
        OrderNo,
        Outlet,
        ReservationNo,
        Remark,
        PropertyId,
        WhatsAppMsgText,
        IsAttachmentExists,
        DocumentUrl
    )
    VALUES
    (
        @WhatsappNo,
        @Email,
        @GuestName,
        @OrderNo,
        @Outlet,
        @ReservationNo,
        @Remark,
        @PropertyId,
        @WhatsAppMsgText,
        @IsAttachmentExists,
        @DocumentUrl
    );

    SET @LogId = SCOPE_IDENTITY();

    SELECT TOP 1 @ReservationHeaderId = Id
    FROM InhouseReservationHeaders WITH (NOLOCK)
    WHERE ReservationNo = @ReservationNo;

    IF @ReservationHeaderId IS NULL
    BEGIN
        SELECT TOP 1 @ReservationHeaderId = Id
        FROM ReservationHeaders WITH (NOLOCK)
        WHERE ReservationNo = @ReservationNo;
    END

    SELECT TOP 1 @RoomId = RoomId
    FROM InHouseReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId;

    IF @RoomId IS NULL
    BEGIN
        SELECT TOP 1 @RoomId = RoomId
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;
    END

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_MobilePOSSendDocument_Logs',
        @LogId,
        'GP',
        'GPAPI',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @LogId,
        'MobilePOSSendDocumentLogCreate';
END
GO
