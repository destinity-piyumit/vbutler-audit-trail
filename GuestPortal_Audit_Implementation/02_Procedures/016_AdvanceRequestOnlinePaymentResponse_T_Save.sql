USE [HotelResWeb]
GO

SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[AdvanceRequestOnlinePaymentResponse_T_Save]
    @utf8 NVARCHAR(MAX),
    @req_card_number NVARCHAR(MAX),
    @req_locale NVARCHAR(MAX),
    @signature NVARCHAR(MAX),
    @req_card_type_selection_indicator NVARCHAR(MAX),
    @auth_trans_ref_no NVARCHAR(MAX),
    @payment_token NVARCHAR(MAX),
    @req_bill_to_surname NVARCHAR(MAX),
    @req_bill_to_address_city NVARCHAR(MAX),
    @req_card_expiry_date NVARCHAR(MAX),
    @reason_code NVARCHAR(MAX),
    @auth_amount NVARCHAR(MAX),
    @auth_response NVARCHAR(MAX),
    @req_bill_to_forename NVARCHAR(MAX),
    @req_payment_method NVARCHAR(MAX),
    @request_token NVARCHAR(MAX),
    @auth_time NVARCHAR(MAX),
    @req_amount NVARCHAR(MAX),
    @req_bill_to_email NVARCHAR(MAX),
    @transaction_id NVARCHAR(MAX),
    @req_currency NVARCHAR(MAX),
    @req_card_type NVARCHAR(MAX),
    @decision NVARCHAR(MAX),
    @message NVARCHAR(MAX),
    @signed_field_names NVARCHAR(MAX),
    @req_transaction_uuid NVARCHAR(MAX),
    @auth_avs_code NVARCHAR(MAX),
    @auth_code NVARCHAR(MAX),
    @req_bill_to_address_country NVARCHAR(MAX),
    @req_transaction_type NVARCHAR(MAX),
    @req_access_key NVARCHAR(MAX),
    @req_profile_id NVARCHAR(MAX),
    @req_reference_number NVARCHAR(MAX),
    @req_bill_to_address_state NVARCHAR(MAX),
    @signed_date_time NVARCHAR(MAX),
    @req_bill_to_address_line1 NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.AdvanceRequestOnlinePaymentResponse
    (
        utf8,
        req_card_number,
        req_locale,
        signature,
        req_card_type_selection_indicator,
        auth_trans_ref_no,
        payment_token,
        req_bill_to_surname,
        req_bill_to_address_city,
        req_card_expiry_date,
        reason_code,
        auth_amount,
        auth_response,
        req_bill_to_forename,
        req_payment_method,
        request_token,
        auth_time,
        req_amount,
        req_bill_to_email,
        transaction_id,
        req_currency,
        req_card_type,
        decision,
        message,
        signed_field_names,
        req_transaction_uuid,
        auth_avs_code,
        auth_code,
        req_bill_to_address_country,
        req_transaction_type,
        req_access_key,
        req_profile_id,
        req_reference_number,
        req_bill_to_address_state,
        signed_date_time,
        req_bill_to_address_line1,
        TxnDateTime
    )
    VALUES
    (
        @utf8,
        @req_card_number,
        @req_locale,
        @signature,
        @req_card_type_selection_indicator,
        @auth_trans_ref_no,
        @payment_token,
        @req_bill_to_surname,
        @req_bill_to_address_city,
        @req_card_expiry_date,
        @reason_code,
        @auth_amount,
        @auth_response,
        @req_bill_to_forename,
        @req_payment_method,
        @request_token,
        @auth_time,
        @req_amount,
        @req_bill_to_email,
        @transaction_id,
        @req_currency,
        @req_card_type,
        @decision,
        @message,
        @signed_field_names,
        @req_transaction_uuid,
        @auth_avs_code,
        @auth_code,
        @req_bill_to_address_country,
        @req_transaction_type,
        @req_access_key,
        @req_profile_id,
        @req_reference_number,
        @req_bill_to_address_state,
        @signed_date_time,
        @req_bill_to_address_line1,
        GETDATE()
    );

    CREATE TABLE #TempAdvance_Payment
    (
        RoomCode NVARCHAR(50),
        GuestName NVARCHAR(500),
        ReservationNo NVARCHAR(50),
        InvoiceNo NVARCHAR(50),
        RecordInsertTime NVARCHAR(50)
    );

    DECLARE @Id INT = SCOPE_IDENTITY(),
            @TxnDocNo NVARCHAR(50),
            @AdvancePayment NVARCHAR(MAX),
            @ReservationNo NVARCHAR(50),
            @PropertyId INT,
            @InvoiceNo NVARCHAR(50),
            @AdvanceRequestOnlinePayment_Uuid NVARCHAR(MAX),
            @BillTypeId INT,
            @PostingCategoryId INT,
            @TaxGroupId INT,
            @DRCR NVARCHAR(5),
            @ChargeCodeId INT,
            @CurrencyCode NVARCHAR(10),
            @CurrencyId INT,
            @Amount DECIMAL(18,2),
            @GuestProfileId INT,
            @ReservationHeaderId INT,
            @RoomId INT,
            @GuestPortalUuid NVARCHAR(250),
            @AdvanceRequestOnlineId INT,
            @AuditUserId INT = -1;

    SELECT
        @ReservationNo = ReservationNo,
        @ReservationHeaderId = ReservationHeaderId,
        @PropertyId = PropertyId,
        @AdvanceRequestOnlinePayment_Uuid = AdvanceUuid
    FROM AdvanceRequestOnlinePayment WITH (NOLOCK)
    WHERE Uuid = @req_transaction_uuid;

    SELECT TOP 1 @RoomId = RoomId
    FROM ReservationDetails WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId;

    SELECT TOP 1 @GuestPortalUuid = Uuid
    FROM GuestPortal_Logins WITH (NOLOCK)
    WHERE ReservationHeaderId = @ReservationHeaderId
    ORDER BY Id DESC;

    EXEC HotelResWeb_AuditTail_WriteToLog
        'AdvanceRequestOnlinePaymentResponse',
        @Id,
        'GP',
        'GPPAY',
        'I',
        @AuditUserId,
        @PropertyId,
        @ReservationNo,
        @GuestPortalUuid,
        @RoomId,
        @Id,
        'PaymentResponseCreate';

    IF EXISTS (SELECT 1 FROM AdvanceRequestOnlinePaymentResponse WHERE Id = @Id AND decision = 'ACCEPT')
    BEGIN
        SELECT @TxnDocNo = req_reference_number
        FROM AdvanceRequestOnlinePaymentResponse WITH (NOLOCK)
        WHERE Id = @Id;

        UPDATE AdvanceRequestOnline
        SET PaidAmount = @req_amount,
            ReduceAmount = @req_amount,
            DueAmount = TotalAmount - @req_amount
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND Uuid = @AdvanceRequestOnlinePayment_Uuid;

        SELECT
            @Amount = ReduceAmount,
            @CurrencyCode = CurrencyCode,
            @AdvanceRequestOnlineId = Id
        FROM AdvanceRequestOnline WITH (NOLOCK)
        WHERE ReservationHeaderId = @ReservationHeaderId
          AND Uuid = @AdvanceRequestOnlinePayment_Uuid;

        EXEC HotelResWeb_AuditTail_WriteToLog
            'AdvanceRequestOnline',
            @AdvanceRequestOnlineId,
            'GP',
            'GPPAY',
            'U',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @AdvanceRequestOnlineId,
            'AdvancePaymentApply';

        SELECT @BillTypeId = AdvancedPayment_ReservationPostingTypeId
        FROM FOSettings WITH (NOLOCK)
        WHERE PropertyId = @PropertyId;

        SELECT
            @PostingCategoryId = Id,
            @DRCR = DRCR
        FROM PostingCategories WITH (NOLOCK)
        WHERE Name LIKE '%Advance Payment%';

        SELECT
            @TaxGroupId = TaxGroupId,
            @ChargeCodeId = ChargeCodeId
        FROM PostingTypes WITH (NOLOCK)
        WHERE PostingCategoryId = @PostingCategoryId
          AND Id = @BillTypeId;

        SELECT @CurrencyId = Id
        FROM Currencies WITH (NOLOCK)
        WHERE ISOCode = @CurrencyCode;

        SELECT @GuestProfileId = C.Id
        FROM ReservationHeaders A WITH (NOLOCK)
        LEFT JOIN ReservationProfiles B WITH (NOLOCK)
            ON A.Id = B.ReservationHeaderId
        LEFT JOIN GuestProfiles C WITH (NOLOCK)
            ON C.Id = B.GuestProfileId
        WHERE A.Id = @ReservationHeaderId;

        SELECT @AdvancePayment = '{
  "BillTypeId": "' + ISNULL(CONVERT(NVARCHAR(50), @BillTypeId), 0) + '",
  "FolioText": null,
  "Amount": "' + ISNULL(CONVERT(NVARCHAR(50), @req_amount), '') + '",
  "Remarks": "Advance Payment",
  "TaxGroupId": "' + ISNULL(CONVERT(NVARCHAR(50), @TaxGroupId), '') + '",
  "PostingCategoryId": "' + ISNULL(CONVERT(NVARCHAR(50), @PostingCategoryId), '') + '",
  "DRCR": "' + ISNULL(CONVERT(NVARCHAR(50), @DRCR), '') + '",
  "ChargeCodeId": "' + ISNULL(CONVERT(NVARCHAR(50), @ChargeCodeId), '') + '",
  "inhousePaymentAmount": 0,
  "AmountFC": 0,
  "ConvertionRate": 0,
  "CurrencyId": "' + ISNULL(CONVERT(NVARCHAR(50), @CurrencyId), '') + '",
  "RoomDetails": [
    {
      "RoomId": -1,
      "ReservationNo": "' + ISNULL(CONVERT(NVARCHAR(50), @ReservationNo), '') + '",
      "RoomCode": "N/A",
      "GuestName": "",
      "GuestProfileId": "' + ISNULL(CONVERT(NVARCHAR(50), @GuestProfileId), '') + '"
    }
  ],
  "BillPaymentDetails": [
    {
      "PaymentTypeId": "' + CASE
            WHEN @CurrencyCode = 'LKR' THEN (SELECT CONVERT(NVARCHAR(50), Id) FROM PaymentModes WHERE Name = 'HNB IPG - Local Card')
            WHEN @CurrencyCode = 'USD' THEN (SELECT CONVERT(NVARCHAR(50), Id) FROM PaymentModes WHERE Name = 'HNB IPG - Foreign Cards')
        END + '",
      "Amount": "' + ISNULL(CONVERT(NVARCHAR(50), @Amount), '') + '",
      "Balance": 0,
      "Remarks": "Online Settle"
    }
  ]
}';

        INSERT INTO #TempAdvance_Payment
        (
            RoomCode,
            GuestName,
            ReservationNo,
            InvoiceNo,
            RecordInsertTime
        )
        EXEC [Advance_Payment_T_Save]
            1,
            @PropertyId,
            @AdvancePayment,
            0,
            0,
            'GP',
            'GPPAY',
            @GuestPortalUuid;

        SELECT @InvoiceNo = InvoiceNo
        FROM #TempAdvance_Payment;

        UPDATE A
        SET A.PMS_DocumentNo = @InvoiceNo
        FROM AdvanceRequestOnlinePaymentResponse AS A
        WHERE Id = @Id;

        EXEC HotelResWeb_AuditTail_WriteToLog
            'AdvanceRequestOnlinePaymentResponse',
            @Id,
            'GP',
            'GPPAY',
            'U',
            @AuditUserId,
            @PropertyId,
            @ReservationNo,
            @GuestPortalUuid,
            @RoomId,
            @Id,
            'PaymentResponseSettle';
    END

    DROP TABLE #TempAdvance_Payment;
END
GO
