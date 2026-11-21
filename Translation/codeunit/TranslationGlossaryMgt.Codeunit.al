codeunit 50007 "Translation Glossary Mgt."
{
    Access = Internal;
    Permissions = tabledata "Translation Entry" = RM,
                  tabledata "Translation Glossary" = R;

    procedure TranslateFromGlossary(AppId: Guid)
    var
        TranslationEntry: Record "Translation Entry";
        TranslationAppMgt: Codeunit "Translation App Mgt.";
        GlossaryTerms: Dictionary of [Text, Text];
        TargetLanguageCode: Code[10];
        TargetTerm: Text;
        TranslatedCount, NotMatchedCount, EmptyTermCount : Integer;
    begin
        TargetLanguageCode := TranslationAppMgt.GetTargetLanguageCode();

        LoadGlossaryTerms(TargetLanguageCode, GlossaryTerms);

        TranslationEntry.SetCurrentKey("App ID", "Language Code", Obsolete, "Target Text");
        TranslationEntry.SetRange("App ID", AppId);
        TranslationEntry.SetRange("Language Code", TargetLanguageCode);
        TranslationEntry.SetRange("Target Text", '');
        TranslationEntry.SetRange(Obsolete, false);
        if TranslationEntry.FindSet() then
            repeat
                if not GlossaryTerms.Get(TranslationEntry."Source Text", TargetTerm) then
                    NotMatchedCount += 1
                else
                    if TargetTerm = '' then
                        EmptyTermCount += 1
                    else begin
                        TranslationEntry.Validate("Target Text", CopyStr(TargetTerm, 1, MaxStrLen(TranslationEntry."Target Text")));
                        TranslationEntry.Modify(true);
                        TranslatedCount += 1;
                    end;
            until TranslationEntry.Next() = 0;

        if TranslatedCount > 0 then
            TranslationAppMgt.RecalculateAppStatistics(AppId);

        Message(SummaryMsg, TranslatedCount, NotMatchedCount, EmptyTermCount);
    end;

    procedure LoadGlossaryTerms(TargetLanguageCode: Code[10]; var GlossaryTerms: Dictionary of [Text, Text])
    var
        TranslationGlossary: Record "Translation Glossary";
    begin
        TranslationGlossary.SetLoadFields("Source Term", "Target Term");
        TranslationGlossary.SetCurrentKey("Language Code", "Source Term");
        TranslationGlossary.SetRange("Language Code", TargetLanguageCode);
        if TranslationGlossary.FindSet() then
            repeat
                if not GlossaryTerms.ContainsKey(TranslationGlossary."Source Term") then
                    GlossaryTerms.Add(TranslationGlossary."Source Term", TranslationGlossary."Target Term");
            until TranslationGlossary.Next() = 0;
    end;

    var
        SummaryMsg: Label 'Translate from Glossary completed.\\Translated entries: %1\Entries without a matching glossary term: %2\Entries skipped because the glossary translation is empty: %3', Comment = '%1 = number of translated entries, %2 = number of entries without a glossary match, %3 = number of entries skipped due to an empty glossary translation';
}
