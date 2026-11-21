page 50000 "Translation Setup"
{
    Caption = 'Translation Setup';
    PageType = Card;
    SourceTable = "Translation Setup";
    UsageCategory = Administration;
    ApplicationArea = All;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field("Default Language"; Rec."Default Language")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the target language used for translations of all applications.';
                }
                field("Deployment Retention Days"; Rec."Deployment Retention Days")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies how many days completed and failed deployment records are retained.';
                }
                field("Log Retention Days"; Rec."Log Retention Days")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies how many days translation logs are retained.';
                }
            }

            group(Automation)
            {
                Caption = 'Automation';

                field("Auto Import"; Rec."Auto Import")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies whether imports should run automatically.';
                }
                field("Auto Translate"; Rec."Auto Translate")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies whether translations should be generated automatically.';
                }
            }

            group(AITranslation)
            {
                Caption = 'AI Translation';

                field("AI Provider"; Rec."AI Provider")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies which service translates entries that have no glossary match. AI translation is skipped when the selected provider has no API key.';
                }
                field("OpenAI API Key"; Rec."OpenAI API Key")
                {
                    ApplicationArea = All;
                    Caption = 'OpenAI API Key';
                    ExtendedDatatype = Masked;
                    ToolTip = 'Specifies the OpenAI API key used when OpenAI is selected. Clear the field to remove the key. Only send translation text and XLF context approved for external processing.';
                }
                field("Gemini API Key"; Rec."Gemini API Key")
                {
                    ApplicationArea = All;
                    Caption = 'Gemini API Key';
                    ExtendedDatatype = Masked;
                    ToolTip = 'Specifies the Google AI Studio API key used when Gemini is selected. Clear the field to remove the key. Review Google''s data-use terms before sending translation text and XLF context.';
                }
                field("AI Confidence Threshold"; Rec."AI Confidence Threshold")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the minimum AI confidence, from 0 to 1, required to accept a translation.';
                }
            }
        }
    }

    trigger OnOpenPage()
    begin
        if not Rec.Get('') then begin
            Rec.Init();
            Rec.Insert();
        end;
    end;
}
