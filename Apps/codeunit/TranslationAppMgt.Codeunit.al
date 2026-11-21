codeunit 50000 "Translation App Mgt."
{
    Access = Internal;
    Permissions = tabledata "Translation App" = RIMD,
                  tabledata "Translation Entry" = RM,
                  tabledata "Translation Setup" = R,
                  tabledata Language = R;

    procedure RegisterApp(AppId: Guid; AppName: Text[100]; Publisher: Text[100]; Version: Text[20]; var TranslationApp: Record "Translation App")
    begin
        if TranslationApp.Get(AppId) then begin
            if UpdateExistingApp(AppName, Publisher, Version, TranslationApp) then
                TranslationApp.Modify();
            exit;
        end;

        CreateNewApp(AppId, AppName, Publisher, Version, TranslationApp);
    end;

    procedure ResetTranslations(var SelectedTranslationEntries: Record "Translation Entry")
    begin
        SelectedTranslationEntries.ModifyAll("Target Text", '');
        SelectedTranslationEntries.ModifyAll(Status, SelectedTranslationEntries.Status::Pending);
        SelectedTranslationEntries.ModifyAll("AI Suggestion", '');
        SelectedTranslationEntries.ModifyAll("AI Score", 0);
    end;

    procedure UpdateAppStatistics(AppId: Guid; AppName: Text[100]; Publisher: Text[100]; Version: Text[20]; UpdateMetadata: Boolean)
    var
        TranslationApp: Record "Translation App";
        TargetLanguageCode: Code[10];
    begin
        TargetLanguageCode := GetTargetLanguageCode();

        if not TranslationApp.Get(AppId) then
            CreateNewApp(AppId, AppName, Publisher, Version, TranslationApp)
        else
            if UpdateMetadata then
                UpdateExistingApp(AppName, Publisher, Version, TranslationApp);

        TranslationApp."Last Import Date" := CurrentDateTime;
        SaveAppStatistics(TranslationApp, TargetLanguageCode);
    end;

    procedure GetTargetLanguageCode(): Code[10]
    var
        Language: Record Language;
        TargetLanguageCode: Code[10];
    begin
        if not ReadConfiguredTargetLanguageCode(TargetLanguageCode) then
            Error(TargetLanguageSetupErr);

        if (TargetLanguageCode = '') or not Language.Get(TargetLanguageCode) then
            Error(InvalidTargetLanguageErr);

        exit(TargetLanguageCode);
    end;

    procedure RecalculateAppStatistics(AppId: Guid)
    var
        TranslationApp: Record "Translation App";
    begin
        if TranslationApp.Get(AppId) then
            SaveAppStatistics(TranslationApp, GetTargetLanguageCode());
    end;

    procedure RecalculateStatisticsAfterEntryChange(AppId: Guid; PreviousLanguageCode: Code[10]; CurrentLanguageCode: Code[10]): Boolean
    var
        TranslationApp: Record "Translation App";
        TargetLanguageCode: Code[10];
    begin
        if not ReadConfiguredTargetLanguageCode(TargetLanguageCode) then
            exit(false);

        if (TargetLanguageCode = '') or ((TargetLanguageCode <> PreviousLanguageCode) and (TargetLanguageCode <> CurrentLanguageCode))
        then
            exit(false);

        if not TranslationApp.Get(AppId) then
            exit(false);

        SaveAppStatistics(TranslationApp, TargetLanguageCode);
        exit(true);
    end;

    local procedure ReadConfiguredTargetLanguageCode(var TargetLanguageCode: Code[10]): Boolean
    var
        TranslationSetup: Record "Translation Setup";
    begin
        if not TranslationSetup.GetSetup() then
            exit(false);

        TargetLanguageCode := TranslationSetup."Default Language";
        exit(true);
    end;

    procedure RecalculateAllStatistics(TargetLanguageCode: Code[10])
    var
        TranslationApp: Record "Translation App";
    begin
        if TranslationApp.FindSet(true) then
            repeat
                SaveAppStatistics(TranslationApp, TargetLanguageCode);
            until TranslationApp.Next() = 0;
    end;

    local procedure SaveAppStatistics(var TranslationApp: Record "Translation App"; TargetLanguageCode: Code[10])
    begin
        CalculateStatistics(TranslationApp, TargetLanguageCode);
        TranslationApp.Modify();
    end;

    local procedure CalculateStatistics(var TranslationApp: Record "Translation App"; TargetLanguageCode: Code[10])
    var
        TranslationEntry: Record "Translation Entry";
        TotalCount: Integer;
        TranslatedCount: Integer;
    begin
        if TargetLanguageCode <> '' then begin
            TranslationEntry.SetCurrentKey("App ID", "Language Code", Obsolete, "Target Text");
            TranslationEntry.SetRange("App ID", TranslationApp."App ID");
            TranslationEntry.SetRange("Language Code", TargetLanguageCode);
            TranslationEntry.SetRange(Obsolete, false);
            TotalCount := TranslationEntry.Count();
            TranslationEntry.SetFilter("Target Text", '<>%1', '');
            TranslatedCount := TranslationEntry.Count();
        end;

        TranslationApp."Total Strings" := TotalCount;
        TranslationApp."Translated Strings" := TranslatedCount;
        TranslationApp."Coverage %" := 0;
        if TotalCount > 0 then
            TranslationApp."Coverage %" := Round(TranslatedCount * 100.0 / TotalCount, 0.01);
    end;

    local procedure CreateNewApp(AppId: Guid; AppName: Text[100]; Publisher: Text[100]; Version: Text[20]; var TranslationApp: Record "Translation App")
    begin
        TranslationApp.Init();
        TranslationApp."App ID" := AppId;
        TranslationApp."App Name" := AppName;
        TranslationApp.Publisher := Publisher;
        TranslationApp.Version := Version;
        TranslationApp.Insert();
    end;

    local procedure UpdateExistingApp(AppName: Text[100]; Publisher: Text[100]; Version: Text[20]; var TranslationApp: Record "Translation App"): Boolean
    var
        HasChanges: Boolean;
    begin
        if TranslationApp."App Name" <> AppName then begin
            TranslationApp."App Name" := AppName;
            HasChanges := true;
        end;

        if TranslationApp.Publisher <> Publisher then begin
            TranslationApp.Publisher := Publisher;
            HasChanges := true;
        end;

        if TranslationApp.Version <> Version then begin
            TranslationApp.Version := Version;
            HasChanges := true;
        end;

        exit(HasChanges);
    end;

    procedure GetApp(AppId: Guid; var TranslationApp: Record "Translation App")
    begin
        if not TranslationApp.Get(AppId) then
            Clear(TranslationApp);
    end;

    var
        TargetLanguageSetupErr: Label 'Set up the target language in Translation Setup before importing XLF files.';
        InvalidTargetLanguageErr: Label 'Select a valid target language in Translation Setup before importing XLF files.';
}
