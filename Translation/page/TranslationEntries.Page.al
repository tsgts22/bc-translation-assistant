page 50003 "Translation Entries"
{
    Caption = 'Translation Entries';
    PageType = List;
    SourceTable = "Translation Entry";
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            repeater(General)
            {
                field("Translation Unit ID"; Rec."Translation Unit ID")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the unique ID of the translation unit.';
                }
                field("Source Text"; Rec."Source Text")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the source text of the translation unit.';
                }
                field("Target Text"; Rec."Target Text")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the target text of the translation unit.';
                }
                field("Language Code"; Rec."Language Code")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the language code of the translation unit.';
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the status of the translation unit.';
                }
                field(Obsolete; Rec.Obsolete)
                {
                    ApplicationArea = All;
                    ToolTip = 'Indicates whether this translation unit is absent from the latest imported XLF file for its app and language.';
                }
                field("AI Suggestion"; Rec."AI Suggestion")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the AI suggestion for the translation unit.';
                }
                field("AI Score"; Rec."AI Score")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the AI score of the translation unit.';
                }
                field(SystemCreatedAt; Rec.SystemCreatedAt)
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies the creation date and time of the translation unit.';
                }
                field(SystemModifiedAt; Rec.SystemModifiedAt)
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies the last modification date and time of the translation unit.';
                }
                field(User; Rec.User)
                {
                    ApplicationArea = All;
                    Editable = false;
                    ToolTip = 'Specifies the user who last modified the translation unit.';
                }
            }
        }

        area(FactBoxes)
        {
            part(TranslationAppFactBox; "Translation App FactBox")
            {
                ApplicationArea = All;
                SubPageLink = "App ID" = field("App ID");
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Translate)
            {
                Caption = 'Translate';
                ApplicationArea = All;
                Image = Translate;
                ToolTip = 'Fill empty translations for this application from the glossary and, for remaining entries, from OpenAI.';

                trigger OnAction()
                var
                    TranslationAutoMgt: Codeunit "Translation Auto Mgt.";
                    AppId: Guid;
                    Summary: Text;
                begin
                    AppId := Rec."App ID";
                    if IsNullGuid(AppId) then
                        Error(MissingAppErr);

                    CurrPage.SaveRecord();

                    Commit();
                    Summary := TranslationAutoMgt.TranslateManually(AppId);
                    CurrPage.TranslationAppFactBox.Page.RefreshStatistics(AppId);
                    CurrPage.Update(false);
                    Message(SummaryMsg, Summary);
                end;
            }
            action(TranslateFromGlossary)
            {
                Caption = 'Translate from Glossary';
                ApplicationArea = All;
                Image = Translate;
                ToolTip = 'Fill the empty target texts of this app from matching glossary terms for the target language from Translation Setup.';

                trigger OnAction()
                var
                    TranslationGlossaryMgt: Codeunit "Translation Glossary Mgt.";
                begin
                    TranslationGlossaryMgt.TranslateFromGlossary(Rec."App ID");
                    CurrPage.TranslationAppFactBox.Page.RefreshStatistics(Rec."App ID");
                    CurrPage.Update(false);
                end;
            }
            action(TranslateFromAnotherProject)
            {
                Caption = 'Translate from Another Project';
                ApplicationArea = All;
                Image = Translate;
                ToolTip = 'Fill empty translations from another Translation App using the target language from Translation Setup.';

                trigger OnAction()
                var
                    SourceApp: Record "Translation App";
                    TranslationAppsPage: Page "Translation Apps";
                    TranslationProjectMgt: Codeunit "Translation Project Mgt.";
                    TargetAppId: Guid;
                begin
                    TargetAppId := Rec."App ID";
                    if IsNullGuid(TargetAppId) then
                        Error(NoTargetAppErr);

                    SourceApp.SetFilter("App ID", '<>%1', TargetAppId);
                    TranslationAppsPage.SetTableView(SourceApp);
                    TranslationAppsPage.LookupMode(true);
                    if TranslationAppsPage.RunModal() <> Action::LookupOK then
                        exit;
                    TranslationAppsPage.GetRecord(SourceApp);

                    TranslationProjectMgt.TranslateFromAnotherProject(TargetAppId, SourceApp."App ID");
                    CurrPage.TranslationAppFactBox.Page.RefreshStatistics(TargetAppId);
                    CurrPage.Update(false);
                end;
            }
            action(TranslateDuplicates)
            {
                Caption = 'Translate Duplicates';
                ApplicationArea = All;
                Image = Translate;
                ToolTip = 'Fill empty translations from matching entries in the current application and language.';

                trigger OnAction()
                var
                    TranslationProjectMgt: Codeunit "Translation Project Mgt.";
                    AppId: Guid;
                    LanguageCode: Code[10];
                    TranslatedCount: Integer;
                    NeedsReviewCount: Integer;
                begin
                    AppId := Rec."App ID";
                    LanguageCode := Rec."Language Code";
                    if IsNullGuid(AppId) or (LanguageCode = '') then
                        Error(MissingDuplicateContextErr);

                    TranslationProjectMgt.TranslateDuplicates(AppId, LanguageCode, TranslatedCount, NeedsReviewCount);
                    CurrPage.TranslationAppFactBox.Page.RefreshStatistics(AppId);
                    CurrPage.Update(false);

                    if (TranslatedCount + NeedsReviewCount) = 0 then
                        Message(NoMatchingTranslationsMsg)
                    else
                        Message(DuplicateTranslationCompletedMsg, TranslatedCount, NeedsReviewCount);
                end;
            }
            action(ExportXlf)
            {
                Caption = 'Export XLF';
                ApplicationArea = All;
                Image = Export;
                ToolTip = 'Export all translation entries for this app and the target language as an XLF file.';

                trigger OnAction()
                var
                    TranslationXlfExport: Codeunit "Translation XLF Export";
                begin
                    TranslationXlfExport.ExportAppXlf(Rec."App ID");
                end;
            }
            action(ResetTranslation)
            {
                Caption = 'Reset Translation';
                ApplicationArea = All;
                Image = Restore;
                ToolTip = 'Clear the translation and AI approval of the selected entries and set their status to Pending.';

                trigger OnAction()
                var
                    SelectedTranslationEntries: Record "Translation Entry";
                    TranslationAppMgt: Codeunit "Translation App Mgt.";
                    AppId: Guid;
                    SelectedCount: Integer;
                begin
                    CurrPage.SetSelectionFilter(SelectedTranslationEntries);
                    SelectedCount := SelectedTranslationEntries.Count();

                    if SelectedCount = 0 then
                        exit;

                    if not Confirm(ConfirmResetMsg, false, SelectedCount) then
                        exit;

                    AppId := Rec."App ID";

                    TranslationAppMgt.ResetTranslations(SelectedTranslationEntries);
                    TranslationAppMgt.RecalculateAppStatistics(AppId);

                    CurrPage.TranslationAppFactBox.Page.RefreshStatistics(AppId);
                    CurrPage.Update(false);
                end;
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
        }

        area(Promoted)
        {
            actionref(Translate_Promoted; Translate)
            {
            }
            actionref(TranslateFromGlossary_Promoted; TranslateFromGlossary)
            {
            }
            actionref(TranslateFromAnotherProject_Promoted; TranslateFromAnotherProject)
            {
            }
            actionref(TranslateDuplicates_Promoted; TranslateDuplicates)
            {
            }
        }
    }

    trigger OnModifyRecord(): Boolean
    var
        PreviousLanguageCode: Code[10];
    begin
        PreviousLanguageCode := xRec."Language Code";
        if (Rec."Language Code" = PreviousLanguageCode) and ((Rec."Target Text" = '') = (xRec."Target Text" = '')) and (Rec.Obsolete = xRec.Obsolete) then
            exit(true);

        Rec.Modify(true);
        RefreshStatisticsAfterEntryChange(Rec."App ID", PreviousLanguageCode, Rec."Language Code");
        exit(false);
    end;

    trigger OnDeleteRecord(): Boolean
    var
        AppId: Guid;
        LanguageCode: Code[10];
    begin
        if Rec.Obsolete then
            exit(true);

        AppId := Rec."App ID";
        LanguageCode := Rec."Language Code";
        Rec.Delete(true);
        RefreshStatisticsAfterEntryChange(AppId, LanguageCode, '');
        exit(false);
    end;

    local procedure RefreshStatisticsAfterEntryChange(AppId: Guid; PreviousLanguageCode: Code[10]; CurrentLanguageCode: Code[10])
    var
        TranslationAppMgt: Codeunit "Translation App Mgt.";
    begin
        if TranslationAppMgt.RecalculateStatisticsAfterEntryChange(AppId, PreviousLanguageCode, CurrentLanguageCode) then
            CurrPage.TranslationAppFactBox.Page.RefreshStatistics(AppId);
    end;

    var
        MissingAppErr: Label 'Open the translation entries for an application before starting translation.';
        SummaryMsg: Label '%1', Comment = '%1 = translation run summary';
        NoTargetAppErr: Label 'Open the translation entries for an application before choosing a source project.';
        ConfirmResetMsg: Label 'Reset translation for %1 selected entries?', Comment = '%1 = number of selected entries';
        MissingDuplicateContextErr: Label 'Open the translation entries for an application and language before translating duplicates.';
        NoMatchingTranslationsMsg: Label 'No matching translations found.';
        DuplicateTranslationCompletedMsg: Label 'Duplicate translation completed.\Translated: %1\Needs Review: %2', Comment = '%1 = number of entries translated, %2 = number of entries needing review';
}
