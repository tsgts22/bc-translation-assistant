codeunit 50008 "Translation Project Mgt."
{
    Access = Internal;
    Permissions = tabledata "Translation Entry" = RM;

    procedure TranslateFromAnotherProject(TargetAppId: Guid; SourceAppId: Guid)
    var
        TranslationEntry: Record "Translation Entry";
        TranslationAppMgt: Codeunit "Translation App Mgt.";
        SourceTranslations: Dictionary of [Text, Text];
        TargetLanguageCode: Code[10];
        TargetText: Text;
        TranslatedCount, NotMatchedCount : Integer;
    begin
        if TargetAppId = SourceAppId then
            Error(SameProjectErr);

        TargetLanguageCode := TranslationAppMgt.GetTargetLanguageCode();
        LoadSourceTranslations(SourceAppId, TargetLanguageCode, SourceTranslations);

        TranslationEntry.SetCurrentKey("App ID", "Language Code", Obsolete, "Target Text");
        TranslationEntry.SetRange("App ID", TargetAppId);
        TranslationEntry.SetRange("Language Code", TargetLanguageCode);
        TranslationEntry.SetRange("Target Text", '');
        TranslationEntry.SetRange(Obsolete, false);
        if TranslationEntry.FindSet() then
            repeat
                if SourceTranslations.Get(TranslationEntry."Source Text", TargetText) then begin
                    TranslationEntry.Validate("Target Text", CopyStr(TargetText, 1, MaxStrLen(TranslationEntry."Target Text")));
                    TranslationEntry.Modify(true);
                    TranslatedCount += 1;
                end else
                    NotMatchedCount += 1;
            until TranslationEntry.Next() = 0;

        if TranslatedCount > 0 then
            TranslationAppMgt.RecalculateAppStatistics(TargetAppId);

        Message(SummaryMsg, TranslatedCount, NotMatchedCount);
    end;

    local procedure LoadSourceTranslations(SourceAppId: Guid; TargetLanguageCode: Code[10]; var SourceTranslations: Dictionary of [Text, Text])
    var
        SourceEntry: Record "Translation Entry";
    begin
        SourceEntry.SetCurrentKey("App ID", "Language Code", Obsolete, "Target Text");
        SourceEntry.SetLoadFields("Source Text", "Target Text");
        SourceEntry.SetRange("App ID", SourceAppId);
        SourceEntry.SetRange("Language Code", TargetLanguageCode);
        SourceEntry.SetRange(Obsolete, false);
        SourceEntry.SetFilter("Target Text", '<>%1', '');
        if SourceEntry.FindSet() then
            repeat
                if not SourceTranslations.ContainsKey(SourceEntry."Source Text") then
                    SourceTranslations.Add(SourceEntry."Source Text", SourceEntry."Target Text");
            until SourceEntry.Next() = 0;
    end;

    var
        SameProjectErr: Label 'Select a different project as the source for translations.';
        SummaryMsg: Label 'Translate from Another Project completed.\\Translated entries: %1\Entries without a matching source translation: %2', Comment = '%1 = number of translated entries, %2 = number of entries without a matching source translation';
}
