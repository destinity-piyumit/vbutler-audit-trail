USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[GuestPortal_T_AdvanceRequestOnline_Save]
    @ReservationHeaderId BIGINT,
    @Uuid NVARCHAR(1000),
    @GuestName NVARCHAR(200),
    @EmailTo NVARCHAR(500),
    @EmailCCTo NVARCHAR(2000) = '',
    @PaymentMode NVARCHAR(50),
    @Type NVARCHAR(50),
    @TotalAmount DECIMAL(18,10),
    @PaidAmount DECIMAL(18,10),
    @ReduceAmount DECIMAL(18,10),
    @DueAmount DECIMAL(18,10),
    @CurrencyCode NVARCHAR(5),
    @Subject NVARCHAR(2000),
    @Body TEXT,
    @PropertyId INT,
    @UserId INT,
    @AdvancePercentageId INT
AS
BEGIN TRY
    INSERT INTO dbo.GuestPortal_T_AdvanceRequestOnline_Save_Params
    (
        ReservationHeaderId,
        Uuid,
        GuestName,
        EmailTo,
        EmailCCTo,
        PaymentMode,
        Type,
        TotalAmount,
        PaidAmount,
        ReduceAmount,
        DueAmount,
        CurrencyCode,
        Subject,
        Body,
        PropertyId,
        UserId,
        AdvancePercentageId
    )
    VALUES
    (
        @ReservationHeaderId,
        @Uuid,
        @GuestName,
        @EmailTo,
        @EmailCCTo,
        @PaymentMode,
        @Type,
        @TotalAmount,
        @PaidAmount,
        @ReduceAmount,
        @DueAmount,
        @CurrencyCode,
        @Subject,
        @Body,
        @PropertyId,
        @UserId,
        @AdvancePercentageId
    );

    BEGIN TRANSACTION;

    DECLARE @DocumentNo NVARCHAR(50),
            @HotelDate DATE,
            @ConversionRateOnRequested DECIMAL(18,10),
            @RequestTxnDateTime DATETIME = GETDATE(),
            @GroupReservationNo NVARCHAR(50),
            @OriginalAmount DECIMAL(18,10),
            @ChargeAmount DECIMAL(18,10),
            @ReservationNo NVARCHAR(50),
            @Currency VARCHAR(4),
            @PaidAmountPercentageValue DECIMAL(18,10),
            @AdvanceRequestOnlineId INT,
            @GuestPortalAdvancePaymentRequestId INT,
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AuditUserId INT = -1;

    EXEC UpdateNextDocNoWithUpdate 'GPADV', 0, @DocumentNo OUTPUT;

    SELECT @HotelDate = CurrentDate
    FROM FOSettings
    WHERE PropertyId = @PropertyId;

    SELECT @ConversionRateOnRequested = dbo.GetReservationConvertionRate(@ReservationHeaderId);

    SELECT TOP 1 @Currency = CurrencyCode
    FROM ReservationDetails
    WHERE ReservationHeaderId = @ReservationHeaderId;

    IF (@Currency = 'LKR' OR @Currency = 'USD')
    BEGIN
        SELECT
            @GroupReservationNo = GroupReservationNo,
            @ReservationNo = ReservationNo,
            @PropertyId = PropertyId
        FROM ReservationHeaders
        WHERE Id = @ReservationHeaderId;

        CREATE TABLE #TemreservationIds
        (
            Id INT,
            GroupReservationNo NVARCHAR(50)
        );

        IF (@GroupReservationNo = '')
        BEGIN
            INSERT INTO #TemreservationIds
            SELECT Id, GroupReservationNo
            FROM ReservationHeaders
            WHERE Id = @ReservationHeaderId;
        END
        ELSE
        BEGIN
            INSERT INTO #TemreservationIds
            SELECT Id, GroupReservationNo
            FROM ReservationHeaders
            WHERE GroupReservationNo = @GroupReservationNo;
        END

        SELECT ISNULL(RoomRateWithTax, 0) AS Total
        INTO #TempText
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId IN (SELECT Id FROM #TemreservationIds);

        IF EXISTS (SELECT 1 FROM #TempText WITH (NOLOCK))
        BEGIN
            SELECT @OriginalAmount = SUM(Total)
            FROM #TempText WITH (NOLOCK);
        END

        IF EXISTS (SELECT 1 FROM GuestPortal_AdvancePaymentPercentages WITH (NOLOCK) WHERE Id = @AdvancePercentageId)
        BEGIN
            SELECT @PaidAmountPercentageValue = [Value]
            FROM GuestPortal_AdvancePaymentPercentages WITH (NOLOCK)
            WHERE Id = @AdvancePercentageId;
        END

        IF EXISTS
        (
            SELECT TOP 1 1
            FROM AdvanceRequestOnline A WITH (NOLOCK)
            INNER JOIN AdvanceRequestOnlinePayment B WITH (NOLOCK)
                ON A.Uuid = B.AdvanceUuid
            INNER JOIN AdvanceRequestOnlinePaymentResponse C WITH (NOLOCK)
                ON B.Uuid = C.req_transaction_uuid
            WHERE A.ReservationHeaderId = @ReservationHeaderId
              AND C.decision = 'ACCEPT'
            ORDER BY A.Id DESC
        )
        BEGIN
            SELECT TOP 1 @ChargeAmount = ChargeAmount
            FROM AdvanceRequestOnline A WITH (NOLOCK)
            INNER JOIN AdvanceRequestOnlinePayment B WITH (NOLOCK)
                ON A.Uuid = B.AdvanceUuid
            INNER JOIN AdvanceRequestOnlinePaymentResponse C WITH (NOLOCK)
                ON B.Uuid = C.req_transaction_uuid
            WHERE A.ReservationHeaderId = @ReservationHeaderId
              AND C.decision = 'ACCEPT'
            ORDER BY A.Id DESC;

            SET @ChargeAmount = @ChargeAmount - @ReduceAmount;
        END
        ELSE
        BEGIN
            SET @ChargeAmount = @OriginalAmount - @ReduceAmount;
        END

        SELECT TOP 1 @RoomId = RoomId
        FROM ReservationDetails WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId;

        SELECT TOP 1 @GuestPortalUuid = Uuid
        FROM GuestPortal_Logins WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
        ORDER BY Id DESC;

        INSERT INTO dbo.AdvanceRequestOnline
        (
            ReservationHeaderId,
            Uuid,
            DocumentNo,
            HotelDate,
            GuestName,
            EmailTo,
            EmailCCTo,
            PaymentMode,
            Type,
            OriginalAmount,
            ChargeAmount,
            TotalAmount,
            PaidAmount,
            ReduceAmount,
            DueAmount,
            CurrencyCode,
            ConversionRateOnRequested,
            Subject,
            Body,
            RequestTxnDateTime,
            RequestedUserId,
            IsPaid,
            ConversionRateOnPayment,
            AdvanceDocNo,
            PropertyId,
            PaymentTxnDateTime,
            PaidUserId
        )
        SELECT
            @ReservationHeaderId,
            @Uuid,
            @DocumentNo,
            @HotelDate,
            @GuestName,
            @EmailTo,
            @EmailCCTo,
            @PaymentMode,
            @Type,
            @OriginalAmount,
            @ChargeAmount,
            @TotalAmount,
            @PaidAmountPercentageValue,
            @ReduceAmount,
            @DueAmount,
            @CurrencyCode,
            @ConversionRateOnRequested,
            @Subject,
            @Body,
            @RequestTxnDateTime,
            @UserId,
            0,
            @ConversionRateOnRequested,
            @DocumentNo,
            @PropertyId,
            GETDATE(),
            @UserId;

        SET @AdvanceRequestOnlineId = SCOPE_IDENTITY();

        INSERT INTO dbo.GuestPortal_AdvancePaymentRequests
        (
            AdvanceRequestOnlineId,
            ReservationHeaderId,
            Uuid,
            DocumentNo,
            HotelDate,
            GuestName,
            EmailTo,
            EmailCCTo,
            PaymentMode,
            Type,
            OriginalAmount,
            ChargeAmount,
            TotalAmount,
            PaidAmount,
            ReduceAmount,
            DueAmount,
            CurrencyCode,
            ConversionRateOnRequested,
            Subject,
            Body,
            RequestTxnDateTime,
            RequestedUserId,
            IsPaid,
            ConversionRateOnPayment,
            AdvanceDocNo,
            PropertyId,
            PaymentTxnDateTime,
            PaidUserId
        )
        SELECT
            @AdvanceRequestOnlineId,
            @ReservationHeaderId,
            @Uuid,
            @DocumentNo,
            @HotelDate,
            @GuestName,
            @EmailTo,
            @EmailCCTo,
            @PaymentMode,
            @Type,
            @OriginalAmount,
            @ChargeAmount,
            @TotalAmount,
            @PaidAmountPercentageValue,
            @ReduceAmount,
            @DueAmount,
            @CurrencyCode,
            @ConversionRateOnRequested,
            @Subject,
            @Body,
            @RequestTxnDateTime,
            @UserId,
            0,
            @ConversionRateOnRequested,
            @DocumentNo,
            @PropertyId,
            GETDATE(),
            @UserId;

        SET @GuestPortalAdvancePaymentRequestId = SCOPE_IDENTITY();

        EXEC HotelResWeb_AuditTail_WriteToLog
            'AdvanceRequestOnline',
            @AdvanceRequestOnlineId,
            'GP',
            'GPPAY',
            'I',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @AdvanceRequestOnlineId,
            'AdvancePaymentRequestCreate';

        EXEC HotelResWeb_AuditTail_WriteToLog
            'GuestPortal_AdvancePaymentRequests',
            @GuestPortalAdvancePaymentRequestId,
            'GP',
            'GPPAY',
            'I',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @GuestPortalAdvancePaymentRequestId,
            'GuestPortalAdvancePaymentRequestCreate';

        SELECT @Uuid AS Uuid;
    END
    ELSE
    BEGIN
        RAISERROR('Advance can only requested in LKR or USD', 16, 1);
    END

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION;
    INSERT INTO GEN_ErrTable
    (
        ErrorNumber,
        ErrorSeverity,
        ErrorState,
        ErrorProcedure,
        ErrorLine,
        ErrorMessage
    )
    VALUES
    (
        ERROR_NUMBER(),
        ERROR_SEVERITY(),
        ERROR_STATE(),
        ERROR_PROCEDURE(),
        ERROR_LINE(),
        ERROR_MESSAGE()
    );

    DECLARE @ERRmsg VARCHAR(MAX) = ERROR_MESSAGE();
    RAISERROR(@ERRmsg, 16, 1);
END CATCH
GO
