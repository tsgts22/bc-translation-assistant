page 50002 "Translation Apps"
{
    Caption = 'Translation Apps';
    PageType = List;
    SourceTable = "Translation App";
    UsageCategory = Lists;
    ApplicationArea = All;
    InsertAllowed = false;
    ModifyAllowed = false;
    RefreshOnActivate = true;
    CardPageId = "Translation App Card";
    Permissions = tabledata "Translation App" = RIMD,
                  tabledata "Translation Log" = RIMD,
                  tabledata "NAV App Installed App" = R;

    layout
    {
        area(Content)
        {
            repeater(General)
            {
                field("App Name"; Rec."App Name")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the application name.';
                }
                field(Publisher; Rec.Publisher)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the application publisher.';
                }
                field(Version; Rec.Version)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the application version.';
                }
                field("Last Import Date"; Rec."Last Import Date")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies when the application was last imported.';
                }
                field("Total Strings"; Rec."Total Strings")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the total number of strings in the application.';
                }
                field("Translated Strings"; Rec."Translated Strings")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of translated strings in the application.';
                }
                field("Coverage %"; Rec."Coverage %")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the translation coverage percentage of the application.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(ShowTranslationEntries)
            {
                Caption = 'Translation Entries';
                ApplicationArea = All;
                Image = Translations;
                ToolTip = 'View translation entries for the selected app.';

                RunObject = page "Translation Entries";
                RunPageLink = "App ID" = field("App ID");
            }
            action(TranslationLogs)
            {
                Caption = 'Translation Logs';
                ApplicationArea = All;
                Image = History;
                ToolTip = 'View processing history for this application.';

                RunObject = page "Translation Logs";
                RunPageLink = "App ID" = field("App ID");
            }
            action(ImportXlf)
            {
                Caption = 'Import XLF';
                ApplicationArea = All;
                Image = Import;
                ToolTip = 'Import translations from a single XLF file.';

                trigger OnAction()
                begin
                    RunManualXlfImport();
                end;
            }
            action(UpdateTranslationsFromApp)
            {
                Caption = 'Update Translations from App';
                ApplicationArea = All;
                Image = Import;
                ToolTip = 'Import translations from a selected installed extension version and register the application if needed.';

                trigger OnAction()
                begin
                    RunInstalledAppImport();
                end;
            }
            action(ExportXlf)
            {
                Caption = 'Export XLF';
                ApplicationArea = All;
                Image = Export;
                ToolTip = 'Export translation entries for the selected app as an XLF file.';

                trigger OnAction()
                var
                    TranslationXlfExport: Codeunit "Translation XLF Export";
                begin
                    TranslationXlfExport.ExportAppXlf(Rec."App ID");
                end;
            }
            action(Setup)
            {
                Caption = 'Setup';
                ApplicationArea = All;
                Image = Setup;
                ToolTip = 'Open Translation Setup.';

                RunObject = page "Translation Setup";
            }
        }

        area(Promoted)
        {
            actionref(ShowTranslationEntries_Promoted; ShowTranslationEntries)
            {
            }
            actionref(ImportXlf_Promoted; ImportXlf)
            {
            }
            actionref(UpdateTranslationsFromApp_Promoted; UpdateTranslationsFromApp)
            {
            }
            actionref(ExportXlf_Promoted; ExportXlf)
            {
            }
        }
    }

    local procedure RunManualXlfImport()
    var
        TranslationApp: Record "Translation App";
        TranslationAppsPage: Page "Translation Apps";
        NewTranslationAppReport: Report "Translation New App";
        TranslationManualImport: Codeunit "Translation Manual Import";
        TranslationAutoMgt: Codeunit "Translation Auto Mgt.";
        XlfTempBlob: Codeunit "Temp Blob";
        XlfInStream: InStream;
        XlfOutStream: OutStream;
        AppId: Guid;
        FileName, ErrorText : Text;
        AppName, Publisher : Text[100];
        AppVersion: Text[20];
        AppDetailsConfirmed: Boolean;
        ImportStartedAt: DateTime;
        ImportChoice: Integer;
    begin
        if not UploadIntoStream(SelectXlfFilePromptLbl, '', 'XLF files (*.xlf)|*.xlf', FileName, XlfInStream) then
            exit;

        XlfTempBlob.CreateOutStream(XlfOutStream);
        CopyStream(XlfOutStream, XlfInStream);

        ImportChoice := StrMenu(ImportOptions, 1, ImportXlfMenuCaptionLbl);
        case ImportChoice of
            1:
                begin
                    TranslationAppsPage.LookupMode(true);
                    if TranslationAppsPage.RunModal() <> Action::LookupOK then
                        exit;
                    TranslationAppsPage.GetRecord(TranslationApp);
                end;
            2:
                begin
                    NewTranslationAppReport.RunModal();
                    NewTranslationAppReport.GetAppDetails(AppId, AppName, Publisher, AppVersion, AppDetailsConfirmed);

                    if not AppDetailsConfirmed then
                        exit;

                    if not TranslationApp.Get(AppId) then begin
                        TranslationApp.Init();
                        TranslationApp."App ID" := AppId;
                        TranslationApp."App Name" := AppName;
                        TranslationApp.Publisher := Publisher;
                        TranslationApp.Version := AppVersion;
                    end;
                end;
            else
                exit;
        end;

        ImportStartedAt := CurrentDateTime;
        TranslationManualImport.SetImportData(XlfTempBlob, FileName, ImportStartedAt);

        ClearLastError();
        if not TranslationManualImport.Run(TranslationApp) then begin
            ErrorText := GetLastErrorText();
            if ErrorText = '' then
                ErrorText := ImportXlfFallbackErr;

            TranslationManualImport.LogFailedImport(TranslationApp."App ID", ImportStartedAt, ErrorText);

            Message(ImportXlfErrorMsg, ErrorText);
            exit;
        end;

        TranslationAutoMgt.TranslateAfterImport(TranslationApp."App ID");
        CurrPage.Update(false);
        Message(ImportXlfSuccessMsg, TranslationManualImport.GetProcessedCount(), FileName);
    end;

    local procedure RunInstalledAppImport()
    var
        InstalledApp: Record "NAV App Installed App";
        TranslationApp: Record "Translation App";
        TranslationInstalledApps: Page "Translation Installed Apps";
        TranslationManualImport: Codeunit "Translation Manual Import";
        TranslationAutoMgt: Codeunit "Translation Auto Mgt.";
        AppId: Guid;
        AppVersion, ErrorText : Text;
        ImportStartedAt: DateTime;
    begin
        if InstalledApp.IsEmpty() then begin
            Message(NoInstalledAppsMsg);
            exit;
        end;

        TranslationInstalledApps.LookupMode(true);
        if TranslationInstalledApps.RunModal() <> Action::LookupOK then
            exit;

        TranslationInstalledApps.GetRecord(InstalledApp);
        AppId := InstalledApp."App ID";
        if IsNullGuid(AppId) then
            Error(MissingAppIdErr);

        AppVersion := TranslationInstalledApps.GetSelectedVersion();
        if (StrLen(InstalledApp.Name) > MaxStrLen(TranslationApp."App Name")) or
           (StrLen(InstalledApp.Publisher) > MaxStrLen(TranslationApp.Publisher)) or
           (StrLen(AppVersion) > MaxStrLen(TranslationApp.Version))
        then
            Error(AppDetailsTooLongErr);

        if not TranslationApp.Get(AppId) then begin
            TranslationApp.Init();
            TranslationApp."App ID" := AppId;
        end;
        TranslationApp."App Name" := InstalledApp.Name;
        TranslationApp.Publisher := InstalledApp.Publisher;
        TranslationApp.Version := AppVersion;

        ImportStartedAt := CurrentDateTime;
        TranslationManualImport.SetInstalledPackage(InstalledApp."Package ID", ImportStartedAt);

        ClearLastError();
        if not TranslationManualImport.Run(TranslationApp) then begin
            ErrorText := GetLastErrorText();
            if ErrorText = '' then begin
                TranslationManualImport.LogFailedImport(AppId, ImportStartedAt, ImportFailedMsg);
                Message(ImportFailedMsg);
            end else begin
                TranslationManualImport.LogFailedImport(AppId, ImportStartedAt, ErrorText);
                Message(ImportFailedDetailsMsg, ErrorText);
            end;
            exit;
        end;

        TranslationAutoMgt.TranslateAfterImport(AppId);
        CurrPage.Update(false);
        Message(ImportSucceededMsg, TranslationManualImport.GetProcessedCount(), InstalledApp.Name, AppVersion);
    end;

    var
        ImportOptions: Label 'Existing App,Create New App';
        NoInstalledAppsMsg: Label 'No installed extensions were found.';
        MissingAppIdErr: Label 'The selected installed extension has no app ID.';
        AppDetailsTooLongErr: Label 'The selected extension name, publisher, or version is too long to store in Translation Apps.';
        ImportFailedMsg: Label 'The installed extension could not be imported.';
        ImportFailedDetailsMsg: Label 'The installed extension could not be imported. %1', Comment = '%1 = error details';
        ImportSucceededMsg: Label 'Processed %1 translation entries from %2, version %3.', Comment = '%1 = entry count, %2 = application name, %3 = installed version';
        SelectXlfFilePromptLbl: Label 'Select an XLF file';
        ImportXlfMenuCaptionLbl: Label 'Import XLF';
        ImportXlfFallbackErr: Label 'The XLF file could not be imported.';
        ImportXlfErrorMsg: Label 'The XLF file could not be imported. %1', Comment = '%1 = import error details';
        ImportXlfSuccessMsg: Label 'Imported %1 translation entries from %2.', Comment = '%1 = imported translation entry count, %2 = XLF file name';
}
