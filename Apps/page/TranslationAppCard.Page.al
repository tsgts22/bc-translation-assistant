page 50005 "Translation App Card"
{
    Caption = 'Translation App';
    PageType = Card;
    SourceTable = "Translation App";
    UsageCategory = None;
    ApplicationArea = All;
    InsertAllowed = false;
    ModifyAllowed = false;
    RefreshOnActivate = true;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field("App ID"; Rec."App ID")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the unique ID of the application.';
                }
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
                field("Source Language Code"; Rec."Source Language Code")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the source language detected from the imported XLF file.';
                }
                field("Last Import Date"; Rec."Last Import Date")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies when the application was last imported.';
                }
            }

            group(Statistics)
            {
                Caption = 'Translation Statistics';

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
            action(TranslationEntries)
            {
                Caption = 'Translation Entries';
                ApplicationArea = All;
                Image = Translations;
                ToolTip = 'View translation entries for this application.';

                RunObject = page "Translation Entries";
                RunPageLink = "App ID" = field("App ID");
            }
        }

        area(Promoted)
        {
            actionref(TranslationEntries_Promoted; TranslationEntries)
            {
            }
        }
    }
}