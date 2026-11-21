codeunit 50002 "Translation Deployment Proc."
{
    TableNo = "Translation Deployment";
    Access = Internal;
    Permissions = tabledata "Translation Deployment" = RIMD,
                  tabledata "Translation Setup" = R,
                  tabledata "NAV App Installed App" = R,
                  tabledata "Translation Entry" = R,
                  tabledata "Translation Log" = RIMD,
                  tabledata "Translation App" = RIMD;

    trigger OnRun()
    var
        LogEntryNo: Integer;
    begin
        Rec.LockTable();

        if not Rec.Get(Rec."Operation ID") then
            exit;

        if Rec."Processing Status" <> Rec."Processing Status"::Processing then
            exit;

        ProcessOperation(Rec."Operation ID", LogEntryNo);
    end;

    local procedure ProcessOperation(OperationId: Guid; LogEntryNo: Integer)
    var
        TempDeploymentStatus: Record "Extension Deployment Status" temporary;
        CurrentDeploymentStatus: Record "Extension Deployment Status" temporary;
        TranslationDeployment: Record "Translation Deployment";
        InstalledApp: Record "NAV App Installed App";
        TranslationApp: Record "Translation App";
        TranslationLog: Record "Translation Log";
        ExtensionManagement: Codeunit "Extension Management";
        TranslationAppMgt: Codeunit "Translation App Mgt.";
        TranslationXlfImport: Codeunit "Translation XLF Import";
        SourceTempBlob: Codeunit "Temp Blob";
        Version, Publisher, AppName : Text;
        Schedule: Text;
        Description: Text;
        ErrorText: Text;
        ProcessedCount: Integer;
        FoundOperation: Boolean;
    begin
        if not TranslationDeployment.Get(OperationId) then
            exit;

        ExtensionManagement.GetAllExtensionDeploymentStatusEntries(TempDeploymentStatus);
        TempDeploymentStatus.SetRange("Operation ID", OperationId);
        if TempDeploymentStatus.FindFirst() then begin
            CurrentDeploymentStatus := TempDeploymentStatus;
            FoundOperation := true;
        end;

        if not FoundOperation then
            exit;

        Description := CurrentDeploymentStatus.Description;
        ExtensionManagement.GetDeployOperationInfo(OperationId, Version, Schedule, Publisher, AppName, Description);

        if not FindInstalledApplication(AppName, Publisher, Version, InstalledApp, ErrorText) then begin
            MarkOperationFailed(OperationId, LogEntryNo, ErrorText);
            exit;
        end;

        if StrLen(AppName) > MaxStrLen(TranslationDeployment."App Name") then begin
            MarkOperationFailed(OperationId, LogEntryNo, ExtensionNameTooLongErr);
            exit;
        end;

        if StrLen(Publisher) > MaxStrLen(TranslationDeployment.Publisher) then begin
            MarkOperationFailed(OperationId, LogEntryNo, PublisherNameTooLongErr);
            exit;
        end;

        if StrLen(Version) > MaxStrLen(TranslationApp.Version) then begin
            MarkOperationFailed(OperationId, LogEntryNo, ExtensionVersionTooLongErr);
            exit;
        end;

        TranslationDeployment."App ID" := InstalledApp."App ID";
        TranslationDeployment."Package ID" := InstalledApp."Package ID";
        TranslationDeployment."App Name" := AppName;
        TranslationDeployment.Publisher := Publisher;
        TranslationDeployment.Version := Version;
        TranslationDeployment."Processing Started At" := CurrentDateTime;
        TranslationDeployment."Attempt Count" += 1;
        TranslationDeployment."Last Checked At" := CurrentDateTime;
        TranslationDeployment.Modify();

        if LogEntryNo = 0 then
            LogEntryNo := CreateProcessingLog(OperationId);

        if LogEntryNo <> 0 then begin
            TranslationLog.Get(LogEntryNo);
            TranslationLog."App ID" := InstalledApp."App ID";
            TranslationLog.Modify();
        end;

        Commit();

        if not TranslationDeployment.Get(OperationId) then
            exit;

        if TranslationDeployment."Processing Status" <> TranslationDeployment."Processing Status"::Processing then
            exit;

        if not ExtensionManagement.GetExtensionSource(TranslationDeployment."Package ID", SourceTempBlob) then
            Error(PackageSourceUnavailableErr, Format(TranslationDeployment."Package ID"));

        TranslationAppMgt.GetTargetLanguageCode();
        TranslationAppMgt.RegisterApp(InstalledApp."App ID", AppName, Publisher, Version, TranslationApp);

        if not TranslationXlfImport.ImportZipPackage(SourceTempBlob, InstalledApp."App ID", ProcessedCount, ErrorText) then
            Error(ImportErrorFormatLbl, ErrorText);

        TranslationAppMgt.UpdateAppStatistics(InstalledApp."App ID", AppName, Publisher, Version, true);

        TranslationDeployment."Processing Status" := TranslationDeployment."Processing Status"::Completed;
        TranslationDeployment."Finished At" := CurrentDateTime;
        Clear(TranslationDeployment."Processing Started At");
        Clear(TranslationDeployment."Last Error");
        TranslationDeployment.Modify();

        FinishLogEntry(LogEntryNo, InstalledApp."App ID", "Translation Log Status"::Completed, '', ProcessedCount);
    end;

    local procedure FindInstalledApplication(AppName: Text; Publisher: Text; Version: Text; var InstalledApp: Record "NAV App Installed App"; var ErrorText: Text): Boolean
    begin
        InstalledApp.SetLoadFields("App ID", "Package ID", "Version Major", "Version Minor", "Version Build", "Version Revision");
        InstalledApp.Reset();
        InstalledApp.SetRange(Name, AppName);
        InstalledApp.SetRange(Publisher, Publisher);
        if InstalledApp.FindSet() then
            repeat
                if FormatInstalledAppVersion(InstalledApp) = Version then
                    exit(true);
            until InstalledApp.Next() = 0;

        ErrorText := StrSubstNo(InstalledExtensionNotFoundErr, AppName, Publisher, Version);
        exit(false);
    end;

    local procedure FormatInstalledAppVersion(InstalledApp: Record "NAV App Installed App"): Text
    begin
        exit(StrSubstNo('%1.%2.%3.%4', InstalledApp."Version Major", InstalledApp."Version Minor", InstalledApp."Version Build", InstalledApp."Version Revision"));
    end;

    local procedure CreateProcessingLog(OperationId: Guid): Integer
    var
        TranslationDeployment: Record "Translation Deployment";
        TranslationLog: Record "Translation Log";
    begin
        if not TranslationDeployment.Get(OperationId) then
            exit(0);

        if IsNullGuid(TranslationDeployment."App ID") then
            exit(0);

        TranslationLog.SetRange("Operation ID", OperationId);
        TranslationLog.SetRange("App ID", TranslationDeployment."App ID");
        TranslationLog.SetRange("Log Type", TranslationLog."Log Type"::Import);
        TranslationLog.SetRange(Status, TranslationLog.Status::Pending);
        if TranslationLog.FindLast() then begin
            TranslationLog."Started At" := CurrentDateTime;
            Clear(TranslationLog."Finished At");
            TranslationLog.Status := TranslationLog.Status::Running;
            TranslationLog.Modify();
            exit(TranslationLog."Entry No.");
        end;

        TranslationLog.Reset();
        TranslationLog.Init();
        TranslationLog."App ID" := TranslationDeployment."App ID";
        TranslationLog."Operation ID" := OperationId;
        TranslationLog."Log Type" := TranslationLog."Log Type"::Import;
        TranslationLog.Status := TranslationLog.Status::Running;
        TranslationLog."Started At" := CurrentDateTime;
        TranslationLog.Insert(true);
        exit(TranslationLog."Entry No.");
    end;

    local procedure FinishLogEntry(LogEntryNo: Integer; AppId: Guid; NewStatus: Enum "Translation Log Status"; ErrorText: Text; ProcessedCount: Integer)
    var
        TranslationLog: Record "Translation Log";
    begin
        if (LogEntryNo = 0) or not TranslationLog.Get(LogEntryNo) then
            exit;

        if not IsNullGuid(AppId) then
            TranslationLog."App ID" := AppId;

        TranslationLog.Status := NewStatus;
        TranslationLog."Finished At" := CurrentDateTime;
        TranslationLog."Processed Count" := ProcessedCount;
        TranslationLog."Error Message" := CopyStr(ErrorText, 1, MaxStrLen(TranslationLog."Error Message"));
        TranslationLog.Modify();
    end;

    local procedure MarkOperationFailed(OperationId: Guid; LogEntryNo: Integer; ErrorText: Text)
    var
        TranslationDeployment: Record "Translation Deployment";
    begin
        if not TranslationDeployment.Get(OperationId) then
            exit;

        if LogEntryNo = 0 then
            LogEntryNo := CreateProcessingLog(OperationId);

        TranslationDeployment."Processing Status" := TranslationDeployment."Processing Status"::Failed;
        TranslationDeployment."Last Checked At" := CurrentDateTime;
        TranslationDeployment."Finished At" := CurrentDateTime;
        TranslationDeployment."Last Error" := CopyStr(StrSubstNo(OperationFailurePrefixLbl, Format(OperationId), ErrorText), 1, MaxStrLen(TranslationDeployment."Last Error"));
        Clear(TranslationDeployment."Processing Started At");
        TranslationDeployment.Modify();

        FinishLogEntry(LogEntryNo, TranslationDeployment."App ID", "Translation Log Status"::Failed, TranslationDeployment."Last Error", 0);
    end;

    var
        ExtensionNameTooLongErr: Label 'The extension name is too long for Translation Deployment.';
        PublisherNameTooLongErr: Label 'The publisher name is too long for Translation Deployment.';
        ExtensionVersionTooLongErr: Label 'The extension version is too long for Translation App.';
        PackageSourceUnavailableErr: Label 'Business Central could not provide source for package %1.', Comment = '%1 = package ID';
        ImportErrorFormatLbl: Label '%1', Comment = '%1 = import error message';
        InstalledExtensionNotFoundErr: Label 'No installed extension found matching name "%1", publisher "%2", and version %3.', Comment = '%1 = extension name, %2 = publisher name, %3 = version';
        OperationFailurePrefixLbl: Label 'Operation %1: %2', Comment = '%1 = operation ID, %2 = error message';
}
