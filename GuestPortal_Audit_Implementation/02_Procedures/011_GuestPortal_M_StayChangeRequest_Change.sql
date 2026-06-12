USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_M_StayChangeRequest_Change]
     @Id INT,
     @PropertyId INT,
     @UserId INT,
     @AcceptOrReject NCHAR(10),
     @Arrival DATETIME,
     @Departure DATETIME,
     @ReservationHeaderId INT,
     @ReservationNo NVARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE GuestPortal_StayChangeRequest
    SET Status = @AcceptOrReject
    WHERE Id = @Id;

    DECLARE @SelectedReservationNumbers NVARCHAR(MAX),
            @RoomCategoryId INT,
            @RateCodeHeaderId INT,
            @MealPlanId INT,
            @RoomTypeId INT,
            @CompanyId INT,
            @StayChangeReasonId INT,
            @Remark NVARCHAR(1000),
            @CreatedDateTime DATETIME = GETDATE(),
            @GuestProfileId INT,
            @GroupReservationNo NVARCHAR(50),
            @Notification NVARCHAR(MAX),
            @ReservationLevel NVARCHAR(20),
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    IF EXISTS (SELECT 1 FROM ReservationHeaders WITH (NOLOCK) WHERE Id = @ReservationHeaderId)
    BEGIN
        SET @ReservationLevel = 'R';
        SELECT TOP 1
            @RoomCategoryId = A.RoomCategoryId,
            @RoomTypeId = A.RoomTypeId,
            @RateCodeHeaderId = B.RateCodeHeaderId,
            @MealPlanId = B.MealPlanId,
            @CompanyId = B.AgentId,
            @GroupReservationNo = B.GroupReservationNo,
            @StayChangeReasonId = C.StayChangeReasonId,
            @Remark = C.Remark,
            @SelectedReservationNumbers = '[{"ReservationHeaderId":' + CONVERT(VARCHAR(10), @ReservationHeaderId) + '}]',
            @RoomId = A.RoomId
        FROM ReservationDetails A WITH (NOLOCK)
        INNER JOIN ReservationHeaders B WITH (NOLOCK)
            ON A.ReservationHeaderId = B.Id
        INNER JOIN GuestPortal_StayChangeRequest C WITH (NOLOCK)
            ON C.ReservationHeaderId = B.Id
        WHERE B.Id = @ReservationHeaderId;
    END
    ELSE
    BEGIN
        SET @ReservationLevel = 'I';
        SELECT TOP 1
            @RoomCategoryId = A.RoomCategoryId,
            @RoomTypeId = A.RoomTypeId,
            @RateCodeHeaderId = B.RateCodeHeaderId,
            @MealPlanId = B.MealPlanId,
            @CompanyId = B.AgentId,
            @GroupReservationNo = B.GroupReservationNo,
            @StayChangeReasonId = C.StayChangeReasonId,
            @Remark = C.Remark,
            @SelectedReservationNumbers = '[{"ReservationHeaderId":' + CONVERT(VARCHAR(10), @ReservationHeaderId) + '}]',
            @RoomId = A.RoomId
        FROM InHouseReservationDetails A WITH (NOLOCK)
        INNER JOIN InHouseReservationHeaders B WITH (NOLOCK)
            ON A.ReservationHeaderId = B.Id
        INNER JOIN GuestPortal_StayChangeRequest C WITH (NOLOCK)
            ON C.ReservationHeaderId = B.Id
        WHERE B.Id = @ReservationHeaderId;
    END

    IF (@AcceptOrReject = 'A')
    BEGIN
        EXEC Reservation_T_ChangeStaySave
            @SelectedReservationNumbers = @SelectedReservationNumbers,
            @Arrival = @Arrival,
            @Departure = @Departure,
            @UserId = @UserId,
            @PropertyId = @PropertyId,
            @RoomCategoryId = @RoomCategoryId,
            @RateCodeHeaderId = @RateCodeHeaderId,
            @MealPlanId = @MealPlanId,
            @RoomTypeId = @RoomTypeId,
            @CompanyId = @CompanyId,
            @StayChangeReasonId = @StayChangeReasonId,
            @Remark = @Remark;

        SELECT @Notification = 'Your stay change request (' + CONVERT(NVARCHAR(10), @Arrival, 121) + ' - ' + CONVERT(NVARCHAR(10), @Departure, 121) + ') has been approved.';
    END
    ELSE
    BEGIN
        SELECT @Notification = 'Your stay change request (' + CONVERT(NVARCHAR(10), @Arrival, 121) + ' - ' + CONVERT(NVARCHAR(10), @Departure, 121) + ') has been rejected. Please contact hotel for more details.';
    END

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    EXEC GuestPortal_A_GuestNotifications_Save
        @ReservationHeaderId = @ReservationHeaderId,
        @ReservationNo = @ReservationNo,
        @GroupReservationNo = @GroupReservationNo,
        @NotificationTypeId = 1,
        @Notification = @Notification,
        @GuestProfileId = @GuestProfileId,
        @PropertyId = @PropertyId,
        @CreatedDateTime = @CreatedDateTime,
        @CreatedUserId = @UserId,
        @AuditProcessCode = N'GPSTAY';

    EXEC HotelResWeb_AuditTail_WriteToLog
        'GuestPortal_StayChangeRequest',
        @Id,
        'GP',
        'GPSTAY',
        'U',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @Id,
        'StayChangeStatusUpdate';
END
GO
