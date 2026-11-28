codeunit 50008 "Translation Project Mgt."
{
    Access = Internal;
    Permissions = tabledata "Translation Entry" = RM;

    procedure TranslateFromAnotherProject(TargetAppId: Guid; SourceAppId: Guid)
    var
        TranslationEntry: Record "Translation Entry";
        TranslationAppMgt: Codeunit "Translation App Mgt.";
        SourceTranslations: Dictionary of [Text, Text];
        EligibleEntryNos: List of [Integer];
        TargetLanguageCode: Code[10];
        TargetText: Text;
        EntryNo: Integer;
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
                EligibleEntryNos.Add(TranslationEntry."Entry No.");
            until TranslationEntry.Next() = 0;

        foreach EntryNo in EligibleEntryNos do
            if TranslationEntry.Get(EntryNo) then
                if (TranslationEntry."App ID" = TargetAppId) and (TranslationEntry."Language Code" = TargetLanguageCode) and
                not TranslationEntry.Obsolete and (TranslationEntry."Target Text" = '') then
                    if SourceTranslations.Get(TranslationEntry."Source Text", TargetText) then begin
                        TranslationEntry.Validate("Target Text", CopyStr(TargetText, 1, MaxStrLen(TranslationEntry."Target Text")));
                        TranslationEntry.Modify(true);
                        TranslatedCount += 1;
                    end else
                        NotMatchedCount += 1;

        if TranslatedCount > 0 then
            TranslationAppMgt.RecalculateAppStatistics(TargetAppId);

        Message(SummaryMsg, TranslatedCount, NotMatchedCount);
    end;

    procedure TranslateDuplicates(AppId: Guid; LanguageCode: Code[10]; var TranslatedCount: Integer; var NeedsReviewCount: Integer)
    var
        SourceEntry: Record "Translation Entry";
        TargetEntry: Record "Translation Entry";
        TranslationAppMgt: Codeunit "Translation App Mgt.";
        SourceTranslations: Dictionary of [Text, Text];
        ConflictingTranslations: Dictionary of [Text, Boolean];
        NormalizedSourceText: Text;
        SourceTargetText: Text;
    begin
        Clear(TranslatedCount);
        Clear(NeedsReviewCount);

        SourceEntry.SetCurrentKey("App ID", "Language Code", Obsolete, "Target Text");
        SourceEntry.SetLoadFields("Source Text", "Target Text");
        SourceEntry.SetRange("App ID", AppId);
        SourceEntry.SetRange("Language Code", LanguageCode);
        SourceEntry.SetFilter("Target Text", '<>%1', '');
        if SourceEntry.FindSet() then
            repeat
                NormalizedSourceText := LowerCase(SourceEntry."Source Text".Trim());
                if NormalizedSourceText <> '' then
                    if SourceTranslations.Get(NormalizedSourceText, SourceTargetText) then begin
                        if (LowerCase(SourceTargetText.Trim()) <> LowerCase(SourceEntry."Target Text".Trim())) and
                           not ConflictingTranslations.ContainsKey(NormalizedSourceText)
                        then
                            ConflictingTranslations.Add(NormalizedSourceText, true);
                    end else
                        SourceTranslations.Add(NormalizedSourceText, SourceEntry."Target Text");
            until SourceEntry.Next() = 0;

        TargetEntry.SetCurrentKey("App ID", "Translation Unit ID", "Language Code");
        TargetEntry.SetRange("App ID", AppId);
        TargetEntry.SetRange("Language Code", LanguageCode);
        TargetEntry.SetRange(Obsolete, false);
        TargetEntry.SetRange("Target Text", '');
        if TargetEntry.FindSet(true) then
            repeat
                NormalizedSourceText := LowerCase(TargetEntry."Source Text".Trim());
                if (NormalizedSourceText <> '') and SourceTranslations.Get(NormalizedSourceText, SourceTargetText) then begin
                    TargetEntry.Validate("Target Text", SourceTargetText);

                    if ConflictingTranslations.ContainsKey(NormalizedSourceText) then
                        TargetEntry.Status := TargetEntry.Status::"Needs Review";

                    TargetEntry.Modify(true);
                    if ConflictingTranslations.ContainsKey(NormalizedSourceText) then
                        NeedsReviewCount += 1
                    else
                        TranslatedCount += 1;
                end;
            until TargetEntry.Next() = 0;

        if (TranslatedCount + NeedsReviewCount) > 0 then
            TranslationAppMgt.RecalculateAppStatistics(AppId);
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
