# Guest Portal Audit Gaps - First Batch

This file tracks Guest Portal events that are **not implemented yet** in the first batch, or are **not auditable through `HotelResWeb_AuditTail_WriteToLog` alone**.

## Implemented in first batch

- `GP` audit module metadata
- Guest Portal process metadata
- Initial audit reference mappings
- `GuestPortal_A_MyStayLogin_Save`
- `GuestPortal_A_RoomRequest_Save`
- `GuestPortal_W_RoomRequestWiseActions_Save`
- `GuestPortal_A_UserDetails_Update`

## Implemented in second batch

- `GuestPortal_A_LaundryRequest_Save`
- `GuestPortal_A_Notification_Save`
- `GuestPortal_A_GuestNotifications_Save`
- room-request versus laundry-request process separation retained through nested notification calls

## Implemented in third batch

- `GuestPortal_A_GuestService_Save`
- `GuestPortal_W_GuestComplaintWiseActions_Save`
- `GuestPortal_A_StayChangeRequest_Save`
- `GuestPortal_M_StayChangeRequest_Change`
- `GuestPortal_A_Transports_Save`
- `GuestPortal_W_TransportActivity_Save`
- `GuestPortal_A_WakeupCalls_Save`
- `GuestPortal_T_AdvanceRequestOnline_Save`
- shared persisted rows in `ReservationEmails`, `ReservationSMSes`, and `AdvanceRequestOnline`

## Implemented in fourth batch

- `AdvanceRequestOnlinePaymentResponse_T_Save`
- `GuestPortal_W_RequestWiseActions_Save`
- payment response persistence now audited through `AdvanceRequestOnlinePaymentResponse` and `AdvanceRequestOnline`
- generic back-office request status updates now audited for room request, laundry, complaint, service, stay change, transport, and wake-up

## Implemented in fifth batch

- `GuestPortal_A_FeedbackAnswers_Save`
- `GuestPortal_A_SavePOSOrder`
- `GuestPortal_A_UpdatePOSOrder`
- `GuestPortal_A_UpdatePOSOrderRequest`
- `GuestPortal_A_UpdatePOSOrderStatus`
- `GuestPortal_API_MobilePOSDocument_Save`
- `GuestPortal_API_MobilePOSSendDocument_Logs_Save`
- `GuestPortal_W_Preferences_SingleR_Update`
- feedback, POS, API/mobile POS logs, and single-record read-flag updates are now covered

## Implemented in sixth batch

- `GuestPortal_A_Posting_Save`
- `GuestPortal_Posting_M_DeleteById`
- `GuestPortal_A_GuestNotification_WhatsApp_Update`
- `GuestPortal_W_Update_Notification`
- `GuestPortal_QRImageUrl_M_Save`
- Guest Portal posting writes, notification state updates, and QR image persistence are now covered

## Implemented in seventh batch

- `Advance_Payment_T_Save`
- Guest Portal payment settlement context now flows into the shared PMS advance-payment save procedure
- `ExtraPostingDetails` inserts created by Guest Portal payment settlement are now audited with `GP` / `GPPAY`
- `ExtraPostingSettlements` inserts created by Guest Portal payment settlement are now audited with `GP` / `GPPAY`

## Implemented in eighth batch

- `GuestPortal_A_ErrorLogs_Save`
- `GuestPortal_T_QuickCheckInUpdate`
- `GuestPortal_W_GuestProfiles_Update`
- `GuestPortal_A_HK_AppNotifications_Save`
- `GuestPortal_HotelPromotions_Save`
- `GuestPortal_HotelPromotions_Delete`
- `GuestPortal_W_HotelPromotions_Save`
- `GuestPortal_W_HotelPromotion_Delete`
- `GuestPortal_W_VisitPlaces_Save`
- `GuestPortal_W_VisitPlaces_Delete`
- `GuestPortal_W_Logins_Save`
- `GuestPortal_T_SaveOnlineTxn`
- `GuestPortal_T_SaveOnlineTxn_20241010`
- `GuestPortal_W_GRC_Save`
- `GuestPortal_Save_VButlerInvitationToDeliver`
- quick check-in payload persistence, login maintenance, content/admin wrappers, invitation delivery rows, and Guest Portal folio snapshot headers are now covered

## Implemented in ninth batch

- `GuestPortal_FeedbackQuestionTypes_M_Save`
- `GuestPortal_FeedbackQuestionTypes_M_Delete`
- `GuestPortal_M_FeedbackQuestionTypes_Save`
- `GuestPortal_M_FeedbackQuestionTypes_Delete`
- `GuestPortal_M_RequestTypes_Save`
- `GuestPortal_M_RequestTypes_Delete`
- `GuestPortal_M_GuestNotification_Delete`
- `GuestPortal_A_WakeupCalls_Delete`
- `GuestPortal_LaundryDetails_M_DeleteById`
- `GuestPortal_A_Sharer_DeleteById`
- feedback-question master maintenance, request-type master maintenance, guest-notification delete, wake-up delete, laundry-detail delete, and sharer removal are now covered

## Non-persisted or not-directly-auditable events

These require an existing persisted row to be auditable through `HotelResWeb_AuditTail_WriteToLog`.

- validation failures that only raise an error and do not insert or update a log row
- transient API calls where no request or response row is stored
- transient email dispatch attempts where only the send action occurs but no durable business row is written
- transient WhatsApp send attempts without a stored log row

## Deferred persisted events

These are row-backed and can be added in the next batches, but are not included in the current implementation pass.

- `ReservationEmails` rows used by Guest Portal communication flows, where the current procedure does not persist the row because the insert is commented out
- any later mirroring into `GuestPortal_PaymentResponses`, because no active write path was identified in this folder
- deeper folio/tax-level persistence beneath `Insert_Folio`, including any Guest Portal-specific audit treatment for `FolioHeader`, `FolioDetails`, and `FoliowiseTaxDetails`
- row-level audit for `GuestPortal_FolioDetails_Settlements` and `GuestPortal_FoliowiseTaxDetails_Settlements` remains intentionally deferred because those snapshot tables do not expose stable identity keys suitable for reliable `HotelResWeb_AuditTail_WriteToLog` targeting across repeated document copies
- any additional feedback or POS legacy variants not covered by the active procedures above
- any additional shared PMS procedures called beneath `Advance_Payment_T_Save` where you want Guest Portal-specific audit entries beyond `ExtraPostingDetails` and `ExtraPostingSettlements`
- legacy or duplicate Guest Portal save variants such as `_Old`, `_Dev`, `_TEST`, dated backup procedures, and alternate historical copies remain intentionally out of the current implementation pass unless you want those channels audited too

## Follow-up recommendation

Next batch should target:

1. Niche or legacy Guest Portal workflow variants not covered by the active save paths
2. Optional broader read-flag update coverage beyond the current notification-focused procedures
3. Dormant or commented-out communication persistence paths you want reactivated later
4. Any remaining row-backed Guest Portal master-data procedures not yet included, such as action-type or guest-notification-type maintenance if those write paths are active in your deployment
