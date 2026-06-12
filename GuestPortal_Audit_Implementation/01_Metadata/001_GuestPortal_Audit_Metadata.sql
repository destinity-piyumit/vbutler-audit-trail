USE [HotelResWeb_AuditTail]
GO

SET NOCOUNT ON
GO

IF NOT EXISTS (
    SELECT 1
    FROM dbo.AuditTrialModules WITH (NOLOCK)
    WHERE Code = N'GP'
)
BEGIN
    INSERT INTO dbo.AuditTrialModules (Code, Name)
    VALUES (N'GP', N'GuestPortal');
END
GO

;WITH ProcessSeed AS (
    SELECT N'GPLOGIN' AS Code, N'Guest Portal Login and Session' AS Name UNION ALL
    SELECT N'GPPROFILE', N'Guest Portal Profile Updates' UNION ALL
    SELECT N'GPCHECKIN', N'Guest Portal Check-In and Pre-Arrival' UNION ALL
    SELECT N'GPROOMREQ', N'Guest Portal Room Requests' UNION ALL
    SELECT N'GPCOMPLAINT', N'Guest Portal Complaints' UNION ALL
    SELECT N'GPSERVICE', N'Guest Portal Service Requests' UNION ALL
    SELECT N'GPNOTIFY', N'Guest Portal Notifications and Messaging' UNION ALL
    SELECT N'GPLAUNDRY', N'Guest Portal Laundry Requests' UNION ALL
    SELECT N'GPPOS', N'Guest Portal POS Orders' UNION ALL
    SELECT N'GPPAY', N'Guest Portal Payments and Settlements' UNION ALL
    SELECT N'GPSTAY', N'Guest Portal Stay Changes' UNION ALL
    SELECT N'GPTRANSPORT', N'Guest Portal Transport Requests' UNION ALL
    SELECT N'GPWAKE', N'Guest Portal Wake-Up Calls' UNION ALL
    SELECT N'GPFEEDBACK', N'Guest Portal Feedback' UNION ALL
    SELECT N'GPAPI', N'Guest Portal API Persisted Events' UNION ALL
    SELECT N'GPPROMO', N'Guest Portal Promotions' UNION ALL
    SELECT N'GPVISIT', N'Guest Portal Visit Places' UNION ALL
    SELECT N'GPFOLIO', N'Guest Portal Folio Snapshots and Invoice Copies' UNION ALL
    SELECT N'GPCONFIG', N'Guest Portal Configuration and Master Data'
)
INSERT INTO dbo.AuditTrialProcesses (Code, Name, IsNeedToShow)
SELECT S.Code, S.Name, 1
FROM ProcessSeed S
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.AuditTrialProcesses P WITH (NOLOCK)
    WHERE P.Code = S.Code
);
GO

;WITH RefSeed AS (
    SELECT N'HotelResWeb' AS DatabaseName, N'GuestProfiles' AS TableName, N'SalutationId' AS FieldName, N'Salutations' AS RefTable, N'Id' AS RefField, N'Name' AS ValueField UNION ALL
    SELECT N'HotelResWeb', N'GuestProfiles', N'CountryId', N'Countries', N'Id', N'Name' UNION ALL
    SELECT N'HotelResWeb', N'GuestProfiles', N'NationalityId', N'Nationalities', N'Id', N'Name' UNION ALL
    SELECT N'HotelResWeb', N'GuestPortal_RoomRequest', N'RequestTypeId', N'GuestPortal_RequestTypes', N'Id', N'Name' UNION ALL
    SELECT N'HotelResWeb', N'GuestPortal_RequestWiseActions', N'ActionTypeId', N'GuestPortal_ActionTypes', N'Id', N'Name' UNION ALL
    SELECT N'HotelResWeb', N'GuestPortal_RoomRequestWiseActions', N'ActionTypeId', N'GuestPortal_RoomRequestActionTypes', N'Id', N'Name' UNION ALL
    SELECT N'HotelResWeb', N'GuestPortal_GuestProfileWiseAllergies', N'AllergyId', N'GuestPortal_Allergies', N'Id', N'Name' UNION ALL
    SELECT N'HotelResWeb', N'GuestProfileWiseAllergies', N'AllergyId', N'GuestPortal_Allergies', N'Id', N'Name' UNION ALL
    SELECT N'HotelResWeb', N'GuestPortal_GuestProfileWiseMealPreferences', N'MealPreferenceId', N'GuestPortal_MealPreferences', N'Id', N'Name' UNION ALL
    SELECT N'HotelResWeb', N'GuestPortal_GuestNotifications', N'NotificationTypeId', N'GuestPortal_GuestNotificationTypes', N'Id', N'NotificationType' UNION ALL
    SELECT N'HotelResWeb', N'GuestPortal_GRC', N'SalutationId', N'Salutations', N'Id', N'Name' UNION ALL
    SELECT N'HotelResWeb', N'GuestPortal_GRC', N'CountryId', N'Countries', N'Id', N'Name' UNION ALL
    SELECT N'HotelResWeb', N'GuestPortal_GRC', N'NationalityId', N'Nationalities', N'Id', N'Name' UNION ALL
    SELECT N'HotelResWeb', N'GuestPortal_FeedbackAnswers', N'FeedbackQuestionTypeId', N'GuestPortal_FeedbackQuestionTypes', N'Id', N'Name'
)
INSERT INTO dbo.AuditTrialReferenceTables (DatabaseName, TableName, FieldName, ReferenceFieldName, ValueFieldName)
SELECT S.DatabaseName, S.RefTable, S.FieldName, S.RefField, S.ValueField
FROM RefSeed S
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.AuditTrialReferenceTables R WITH (NOLOCK)
    WHERE R.DatabaseName = S.DatabaseName
      AND R.TableName = S.RefTable
      AND R.FieldName = S.FieldName
      AND R.ReferenceFieldName = S.RefField
      AND R.ValueFieldName = S.ValueField
);
GO
