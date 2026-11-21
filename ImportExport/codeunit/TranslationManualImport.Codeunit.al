codeunit 50005 "Translation Manual Import"
{
    Access = Internal;
    TableNo = "Translation App";
    Permissions = tabledata "Translation App" = RIMD,
                  tabledata "Translation Log" = RIMD;

    trigger OnRun()
    var
        TranslationApp: Record "Translation App";
        TranslationAppMgt: Codeunit "Translation App Mgt.";
    begin
        TranslationAppMgt.GetTargetLanguageCode();

        if not TranslationApp.Get(Rec."App ID") then
            TranslationAppMgt.RegisterApp(Rec."App ID", Rec."App Name", Rec.Publisher, Rec.Version, TranslationApp);

        ImportTranslations(TranslationApp."App ID");

        if ImportFromPackage then
            TranslationAppMgt.UpdateAppStatistics(TranslationApp."App ID", Rec."App Name", Rec.Publisher, Rec.Version, true)
        else
            TranslationAppMgt.UpdateAppStatistics(TranslationApp."App ID", TranslationApp."App Name", TranslationApp.Publisher, TranslationApp.Version, false);
        InsertImportLog(TranslationApp."App ID", Enum::"Translation Log Status"::Completed, ImportStartedAt, ProcessedCount, '');
    end;

    local procedure ImportTranslations(AppId: Guid)
    var
        ExtensionManagement: Codeunit "Extension Management";
        TranslationXlfImport: Codeunit "Translation XLF Import";
        PackageTempBlob: Codeunit "Temp Blob";
        ErrorText: Text;
        ImportSucceeded: Boolean;
    begin
        if ImportFromPackage then begin
            if IsNullGuid(InstalledPackageId) then
                Error(MissingPackageIdErr);

            if not ExtensionManagement.GetExtensionSource(InstalledPackageId, PackageTempBlob) then
                Error(PackageSourceErr, InstalledPackageId);

            ImportSucceeded := TranslationXlfImport.ImportZipPackage(PackageTempBlob, AppId, ProcessedCount, ErrorText);
        end else
            ImportSucceeded := TranslationXlfImport.ImportSingleXlfFile(XlfTempBlob, XlfFileName, AppId, ProcessedCount, ErrorText);

        if not ImportSucceeded then
            Error(ImportErrorFormatLbl, ErrorText);
    end;

    procedure LogFailedImport(AppId: Guid; StartedAt: DateTime; ErrorText: Text)
    begin
        InsertImportLog(AppId, Enum::"Translation Log Status"::Failed, StartedAt, 0, ErrorText);
    end;

    local procedure InsertImportLog(AppId: Guid; Status: Enum "Translation Log Status"; StartedAt: DateTime; EntryCount: Integer; ErrorText: Text)
    var
        TranslationLog: Record "Translation Log";
    begin
        TranslationLog.Init();
        TranslationLog."App ID" := AppId;
        TranslationLog."Log Type" := TranslationLog."Log Type"::Import;
        TranslationLog.Status := Status;
        TranslationLog."Started At" := StartedAt;
        TranslationLog."Finished At" := CurrentDateTime;
        TranslationLog."Processed Count" := EntryCount;
        TranslationLog."Error Message" := CopyStr(ErrorText, 1, MaxStrLen(TranslationLog."Error Message"));
        TranslationLog.Insert(true);
    end;

    procedure SetImportData(SourceTempBlob: Codeunit "Temp Blob"; FileName: Text; StartedAt: DateTime)
    var
        SourceInStream: InStream;
        TargetOutStream: OutStream;
    begin
        Clear(XlfTempBlob);

        SourceTempBlob.CreateInStream(SourceInStream);
        XlfTempBlob.CreateOutStream(TargetOutStream);
        CopyStream(TargetOutStream, SourceInStream);
        XlfFileName := FileName;
        ImportStartedAt := StartedAt;
        ImportFromPackage := false;
        ProcessedCount := 0;
    end;

    procedure SetInstalledPackage(PackageId: Guid; StartedAt: DateTime)
    begin
        InstalledPackageId := PackageId;
        ImportStartedAt := StartedAt;
        ImportFromPackage := true;
        ProcessedCount := 0;
    end;

    procedure GetProcessedCount(): Integer
    begin
        exit(ProcessedCount);
    end;

    var
        XlfTempBlob: Codeunit "Temp Blob";
        XlfFileName: Text;
        InstalledPackageId: Guid;
        ImportStartedAt: DateTime;
        ImportFromPackage: Boolean;
        ProcessedCount: Integer;
        MissingPackageIdErr: Label 'The selected installed extension has no package ID.';
        PackageSourceErr: Label 'Business Central could not provide source for package %1.', Comment = '%1 = package ID';
        ImportErrorFormatLbl: Label '%1', Comment = '%1 = import error message';
}
