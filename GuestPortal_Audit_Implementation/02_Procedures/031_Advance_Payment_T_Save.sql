USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[Advance_Payment_T_Save]
-- 1,1,N'{"Id":0,"DocNo":null,"BillTypeId":7,"CurrencyId":0,"FolioText":null,"Amount":4500.00,"Remarks":"Advance Payment","TaxGroupId":0,"PostingCategoryId":12,"ChargeCodeId":10,"DRCR":"C","RefDocNo":null,"WalkInGuestName":null,"WalkInGuestAddress":null,"inhousePaymentAmount":0.0,"IsBillToRoom":false,"IsRebate":false,"RefundPaymentTypeId":0,"InvoiceSaveTime":"0001-01-01T00:00:00","AmountFC":0.0,"ConvertionRate":0.0,"IsComplementary":false,"RoomDetails":[{"RoomId":-1,"ReservationNo":"A000000001","RoomCode":"N/A","GuestName":"DAVIDEDICH","GuestProfileId":1}],"BillPaymentDetails":[{"PaymentTypeId":4,"PaymentTypeName":"Cash","Amount":4500.00,"Balance":0.0,"Remarks":null,"BillTotal":0.0,"TaxAmount":0.0,"SubTotal":0.0,"GrandTotal":0.0}]}'
    @UserId                 INT,
    @PropertyId             INT,
    @AdvancePayment         NVARCHAR(MAX),
    @SettlementCurrencyId   INT = 0,
    @LocalCurrencyAmount    MONEY = 0,
    @AuditModuleCode        NVARCHAR(10) = NULL,
    @AuditProcessCode       NVARCHAR(20) = NULL,
    @AuditReference02       NVARCHAR(250) = NULL
AS
BEGIN TRY
BEGIN TRANSACTION

    IF NOT EXISTS (SELECT 1 FROM DayEndDayEndStepCompletion WITH (NOLOCK) WHERE PropertyId = @PropertyId)
    BEGIN
        DECLARE @LastExtraPostingDetailsDateBySameUser DATETIME = DATEADD(D, -1, GETDATE())

        SELECT TOP 1
            @LastExtraPostingDetailsDateBySameUser = ISNULL(CreatedDate, DATEADD(D, -1, GETDATE()))
        FROM ExtraPostingDetails WITH (NOLOCK)
        WHERE CreatedUserId = @UserId
          AND PropertyId = @PropertyId
        ORDER BY CreatedDate DESC

        IF (DATEDIFF(SECOND, @LastExtraPostingDetailsDateBySameUser, GETDATE())) > 20
        BEGIN
            DECLARE @InvoicePrefix          CHAR(3)
            DECLARE @DocNo                  NVARCHAR(10)
            DECLARE @BaseCurrency           NVARCHAR(5)
            DECLARE @CurrencyName           NVARCHAR(100)
            DECLARE @AmountByBaseCurrency   DECIMAL(18,10)
            DECLARE @CurrencyId             INT
            DECLARE @PaymentTypeId          INT
            DECLARE @SettleAMOUNT           DECIMAL(18,10)
            DECLARE @RateCodeCurrencyId     INT

            DECLARE @InvoiceTable TABLE
            (
                RoomCode            VARCHAR(10),
                InvoiceNo           VARCHAR(50),
                ReservationNo       VARCHAR(50),
                GuestName           VARCHAR(50),
                RecordInsertTime    DATETIME
            )

            SELECT *
            INTO #TempPostingRooms
            FROM OPENJSON(@AdvancePayment, N'$.RoomDetails')
            WITH
            (
                RoomId          INT '$.RoomId',
                ReservationNo   VARCHAR(50) '$.ReservationNo',
                RoomCode        VARCHAR(10) '$.RoomCode',
                GuestName       VARCHAR(50) '$.GuestName',
                GuestId         INT '$.GuestProfileId'
            )

            SELECT *
            INTO #TempPaymentTypes
            FROM OPENJSON(@AdvancePayment, N'$.BillPaymentDetails')
            WITH
            (
                PaymentTypeId   INT '$.PaymentTypeId',
                Amount          DECIMAL(18,10) '$.Amount',
                Balance         DECIMAL(18,10) '$.Balance',
                Remarks         VARCHAR(150) '$.Remarks'
            )

            SELECT *
            INTO #AdvancePayments
            FROM OPENJSON(@AdvancePayment)
            WITH
            (
                BillTypeId               INT '$.BillTypeId',
                FolioText                NVARCHAR(MAX) '$.FolioText',
                Amount                   DECIMAL(18,10) '$.Amount',
                Remarks                  VARCHAR(MAX) '$.Remarks',
                TaxGroupId               INT '$.TaxGroupId',
                PostingCategoryId        INT '$.PostingCategoryId',
                DRCR                     CHAR(1) '$.DRCR',
                ChargeCodeId             INT '$.ChargeCodeId',
                inhousePaymentAmount     DECIMAL(18,10) '$.inhousePaymentAmount',
                AmountFC                 DECIMAL(18,10) '$.AmountFC',
                ConvertionRate           DECIMAL(18,10) '$.ConvertionRate',
                CurrencyId               INT '$.CurrencyId'
            )

            DECLARE @ChargeCodeId                INT
            DECLARE @ReservationHeaderId         INT
            DECLARE @ReservationNo               VARCHAR(50)
            DECLARE @RoomId                      INT
            DECLARE @ExtraPostingId              INT
            DECLARE @ExtrapostinglastId          INT
            DECLARE @SavedInvoiceNo              VARCHAR(50)
            DECLARE @GuestId                     INT
            DECLARE @RecordInsertTime            DATETIME
            DECLARE @AdvanceRptType              CHAR(2)
            DECLARE @AccountCode                 VARCHAR(50)
            DECLARE @ConvertionRate              DECIMAL(18,10)
            DECLARE @BillTypeId                  INT
            DECLARE @ExtraPostingSettlementId    INT
            DECLARE @GuestPortalAuditUserId      INT = -1

            DECLARE @ReservationDetailsWithLastNightRecords TABLE
            (
                ReservationHeaderId  INT,
                ReservationDate      DATE
            )

            SELECT @ChargeCodeId = [Id]
            FROM [dbo].[ChargeCodes] WITH (NOLOCK)
            WHERE [Prefix] = 'ADV'

            SET @InvoicePrefix = 'ADV'

            SELECT TOP 1 @ReservationNo = ReservationNo
            FROM #TempPostingRooms

            DECLARE @IsInhouseLevel BIT = 0

            IF EXISTS
            (
                SELECT Id
                FROM ReservationHeaders WITH (NOLOCK)
                WHERE ReservationNo = @ReservationNo
                  AND PropertyId = @PropertyId
            )
            BEGIN
                INSERT INTO @ReservationDetailsWithLastNightRecords
                (
                    ReservationHeaderId,
                    ReservationDate
                )
                SELECT
                    ReservationHeaderId,
                    MAX(ReservationDate)
                FROM ReservationDetails
                GROUP BY ReservationHeaderId

                SELECT @RoomId = A.RoomId
                FROM ReservationDetails A
                INNER JOIN @ReservationDetailsWithLastNightRecords B
                    ON A.ReservationHeaderId = B.ReservationHeaderId
                   AND A.ReservationDate = B.ReservationDate

                IF LEN(ISNULL(@RoomId, '')) = 0
                BEGIN
                    RAISERROR('Room not found. Please contact scienter.', 16, 1)
                END

                SELECT @ReservationHeaderId = Id
                FROM ReservationHeaders WITH (NOLOCK)
                WHERE ReservationNo = @ReservationNo
                  AND PropertyId = @PropertyId

                SET @AdvanceRptType = 'WA'

                SELECT @AccountCode = AccountCode
                FROM PostingTypes WITH (NOLOCK)
                WHERE Id = (SELECT AdvancedPayment_ReservationPostingTypeId FROM FOSettings WITH (NOLOCK) WHERE PropertyId = @PropertyId)

                SET @BillTypeId = (SELECT AdvancedPayment_ReservationPostingTypeId FROM FOSettings WITH (NOLOCK) WHERE PropertyId = @PropertyId)

                IF EXISTS (SELECT 1 FROM FolioHeader WITH (NOLOCK) WHERE ReservationHeaderId = @ReservationHeaderId)
                BEGIN
                    SET @IsInhouseLevel = 1
                END
                ELSE
                BEGIN
                    SET @IsInhouseLevel = 0
                END
            END
            ELSE IF EXISTS
            (
                SELECT Id
                FROM InHouseReservationHeaders WITH (NOLOCK)
                WHERE ReservationNo = @ReservationNo
                  AND PropertyId = @PropertyId
            )
            BEGIN
                INSERT INTO @ReservationDetailsWithLastNightRecords
                (
                    ReservationHeaderId,
                    ReservationDate
                )
                SELECT
                    ReservationHeaderId,
                    MAX(ReservationDate)
                FROM InhouseReservationDetails
                GROUP BY ReservationHeaderId

                SELECT @RoomId = A.RoomId
                FROM InhouseReservationDetails A
                INNER JOIN @ReservationDetailsWithLastNightRecords B
                    ON A.ReservationHeaderId = B.ReservationHeaderId
                   AND A.ReservationDate = B.ReservationDate

                IF LEN(ISNULL(@RoomId, '')) = 0
                BEGIN
                    RAISERROR('Room not found. Please contact scienter.', 16, 1)
                END

                SELECT @ReservationHeaderId = Id
                FROM InHouseReservationHeaders WITH (NOLOCK)
                WHERE ReservationNo = @ReservationNo
                  AND PropertyId = @PropertyId

                SET @AdvanceRptType = 'IA'

                SELECT @AccountCode = AccountCode
                FROM PostingTypes WITH (NOLOCK)
                WHERE Id = (SELECT AdvancedPayment_InhousePostingTypeId FROM FOSettings WITH (NOLOCK) WHERE PropertyId = @PropertyId)

                SET @BillTypeId = (SELECT AdvancedPayment_InhousePostingTypeId FROM FOSettings WITH (NOLOCK) WHERE PropertyId = @PropertyId)
                SET @IsInhouseLevel = 1
            END
            ELSE
            BEGIN
                RAISERROR('No record exists.', 16, 1)
            END

            SELECT TOP 1 @GuestId = GuestId
            FROM #TempPostingRooms

            EXEC [dbo].[UpdateNextDocNoWithUpdate] @InvoicePrefix, @PropertyId, @DocNo OUTPUT

            DECLARE @CurrencyISO VARCHAR(3) = NULL
            DECLARE @BaseName NVARCHAR(20)

            SELECT @BaseName = BaseName
            FROM FOSettings WITH (NOLOCK)
            WHERE PropertyId = @PropertyId

            SELECT @CurrencyId = Id
            FROM Currencies WITH (NOLOCK)
            WHERE ISOCode = @BaseName

            SET @RateCodeCurrencyId = [dbo].[GetReservationCurrencyId](@ReservationHeaderID)
            SET @ConvertionRate = [dbo].[GetReservationConvertionRate](@ReservationHeaderID)

            IF @CurrencyId = @RateCodeCurrencyId
            BEGIN
                UPDATE #AdvancePayments
                SET Amount = ABS(Amount) * -1,
                    ConvertionRate = 1,
                    AmountFC = ABS(Amount) * -1

                SELECT @ConvertionRate = 1, @CurrencyId = 86
            END
            ELSE
            BEGIN
                UPDATE #AdvancePayments
                SET AmountFC = ABS((Amount / @ConvertionRate)) * -1,
                    Amount = Amount * -1,
                    ConvertionRate = @ConvertionRate

                SET @CurrencyId = @RateCodeCurrencyId
            END

            INSERT INTO ExtraPostingDetails
            (
                ReservationHeaderId,
                RoomId,
                PostingBillType,
                ChargeCodeId,
                ChargeDate,
                DocumentNo,
                DocumentNoPrefix,
                ChargeAmount,
                Remarks,
                FolioText,
                DRCR,
                OrginalAmount,
                CurrencyId,
                AmountFC,
                ConvertionRate,
                PropertyId,
                TaxGroupId,
                GuestProfileId,
                CreatedDate,
                CreatedUserId,
                ReportType,
                IsAdvance,
                AccountCode,
                OriginalReservationHeaderId,
                OriginalRoomId
            )
            SELECT
                @ReservationHeaderId,
                @RoomId,
                @BillTypeId,
                @ChargeCodeId,
                dbo.GetCurrentDate(@PropertyId),
                @DocNo,
                @InvoicePrefix,
                Amount,
                Remarks,
                'Advance Payment',
                DRCR,
                Amount,
                @CurrencyId,
                AmountFC,
                @ConvertionRate,
                @PropertyId,
                TaxGroupId,
                @GuestId,
                GETDATE(),
                @UserId,
                @AdvanceRptType,
                1,
                @AccountCode,
                @ReservationHeaderId,
                @RoomId
            FROM #AdvancePayments WITH (NOLOCK)

            SET @ExtrapostinglastId = SCOPE_IDENTITY()

            DECLARE @AuditReservationNo       NVARCHAR(250)
            DECLARE @AuditGroupReservationNo  NVARCHAR(250)
            DECLARE @AuditRoomNo              NVARCHAR(250)
            DECLARE @AdvAmount                NVARCHAR(250)

            SELECT @AdvAmount = CONVERT(NVARCHAR(20), SUM(CONVERT(DECIMAL(18,2), Amount)))
            FROM #AdvancePayments

            SET @AdvAmount = CONVERT(NVARCHAR(20), (SELECT ISNULL(ISOCode, '') FROM Currencies WITH (NOLOCK) WHERE Id = 86)) + ' ' + @AdvAmount

            SET @AuditReservationNo = dbo.GetReservatioNoByReservationHeaderId(@ReservationHeaderId)
            SET @AuditGroupReservationNo = dbo.GetGroupReservatioNoByReservationHeaderId(@ReservationHeaderId)
            SET @AuditRoomNo = dbo.GetRoomNoByReservationHeaderId(@ReservationHeaderId)

            EXEC HotelResWeb_AuditTail_WriteToLog
                'ExtraPostingDetails',
                @ExtrapostinglastId,
                'FO',
                'APA',
                'I',
                @UserId,
                @PropertyId,
                @ExtrapostinglastId,
                @AuditGroupReservationNo,
                @AuditReservationNo,
                @AuditRoomNo,
                @AdvAmount

            IF ISNULL(@AuditModuleCode, '') <> '' AND ISNULL(@AuditProcessCode, '') <> ''
            BEGIN
                EXEC HotelResWeb_AuditTail_WriteToLog
                    'ExtraPostingDetails',
                    @ExtrapostinglastId,
                    @AuditModuleCode,
                    @AuditProcessCode,
                    'I',
                    @GuestPortalAuditUserId,
                    @PropertyId,
                    @ReservationNo,
                    @AuditReference02,
                    @RoomId,
                    @ExtrapostinglastId,
                    'AdvancePostingCreate'
            END

            SET @ExtraPostingId = (SELECT TOP 1 Id FROM ExtraPostingDetails WITH (NOLOCK) WHERE PropertyId = @PropertyId ORDER BY ID DESC)
            SET @SavedInvoiceNo = (SELECT [DocumentNo] FROM ExtraPostingDetails WITH (NOLOCK) WHERE Id = @ExtrapostinglastId AND PropertyId = @PropertyId)
            SET @RecordInsertTime = (SELECT CreatedDate FROM ExtraPostingDetails WITH (NOLOCK) WHERE Id = @ExtrapostinglastId AND PropertyId = @PropertyId)

            INSERT INTO @InvoiceTable
            (
                RoomCode,
                GuestName,
                ReservationNo,
                InvoiceNo,
                RecordInsertTime
            )
            SELECT TOP 1
                RoomCode,
                GuestName,
                ReservationNo,
                @SavedInvoiceNo,
                @RecordInsertTime
            FROM #TempPostingRooms

            IF EXISTS (SELECT * FROM #TempPaymentTypes)
            BEGIN
                WHILE EXISTS (SELECT * FROM #TempPaymentTypes)
                BEGIN
                    SELECT TOP 1
                        @PaymentTypeId = PaymentTypeId,
                        @SettleAMOUNT = Amount
                    FROM #TempPaymentTypes

                    DECLARE @GroupId INT
                    SET @GroupId = [dbo].[GetGroupId](@PropertyId)

                    SELECT @AccountCode = AccountCode
                    FROM PaymentModes WITH (NOLOCK)
                    WHERE Id = @PaymentTypeId
                      AND GroupId = @GroupId

                    INSERT INTO ExtraPostingSettlements
                    (
                        ExtraPostingId,
                        PaymentType,
                        Amount,
                        CurrencyId,
                        ConvertionRate,
                        AmountFc,
                        Remark,
                        AccountCode,
                        PropertyId
                    )
                    SELECT TOP (1)
                        @ExtrapostinglastId,
                        PaymentTypeId,
                        @SettleAMOUNT,
                        @CurrencyId,
                        @ConvertionRate,
                        (@SettleAMOUNT / @ConvertionRate),
                        Remarks,
                        @AccountCode,
                        @PropertyId
                    FROM #TempPaymentTypes

                    SET @ExtraPostingSettlementId = SCOPE_IDENTITY()

                    IF ISNULL(@AuditModuleCode, '') <> '' AND ISNULL(@AuditProcessCode, '') <> ''
                    BEGIN
                        EXEC HotelResWeb_AuditTail_WriteToLog
                            'ExtraPostingSettlements',
                            @ExtraPostingSettlementId,
                            @AuditModuleCode,
                            @AuditProcessCode,
                            'I',
                            @GuestPortalAuditUserId,
                            @PropertyId,
                            @ReservationNo,
                            @AuditReference02,
                            @RoomId,
                            @ExtraPostingSettlementId,
                            'AdvancePostingSettlementCreate'
                    END

                    DELETE TOP (1) FROM #TempPaymentTypes
                END
            END

            IF (@IsInhouseLevel = 1)
            BEGIN
                EXEC Insert_Folio @ReservationHeaderId, @ChargeCodeId, @ExtrapostinglastId, @PropertyId, @UserId
            END

            EXEC [dbo].[Dayend_RevenueAndOccupancySummary_Executions_M_Save] @ReservationHeaderId = @ReservationHeaderId

            DELETE TOP (1) FROM #TempPostingRooms

            SELECT RoomCode, GuestName, ReservationNo, InvoiceNo, RecordInsertTime
            FROM @InvoiceTable

            EXEC GL_POSTING_FO_ADVANCE_RECEIVED @UserId, @DocNo

            DELETE FROM @InvoiceTable

            DROP TABLE #TempPostingRooms
            DROP TABLE #AdvancePayments

            EXEC Select_ReservationWiseReservationRelatedDocumentDownload @PropertyId = @PropertyId
            COMMIT TRANSACTION
        END
    END
    ELSE
    BEGIN
        RAISERROR('Day end is processing, you are not allowed to do advance postings.', 16, 1)
    END
END TRY
BEGIN CATCH
    ROLLBACK TRANSACTION

    DECLARE @Message VARCHAR(500)
    SET @Message = ERROR_MESSAGE()

    INSERT INTO GEN_ErrTable
    (
        ErrorNumber,
        ErrorSeverity,
        ErrorState,
        ErrorProcedure,
        ErrorLine,
        ErrorMessage,
        SysDate
    )
    VALUES
    (
        ERROR_NUMBER(),
        ERROR_SEVERITY(),
        ERROR_STATE(),
        ERROR_PROCEDURE(),
        ERROR_LINE(),
        ERROR_MESSAGE(),
        GETDATE()
    )

    RAISERROR(@Message, 16, 1)
END CATCH

GO
