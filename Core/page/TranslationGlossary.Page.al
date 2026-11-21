page 50001 "Translation Glossary"
{
    Caption = 'Translation Glossary';
    PageType = List;
    SourceTable = "Translation Glossary";
    UsageCategory = Lists;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            repeater(General)
            {
                field("Source Term"; Rec."Source Term")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the source term.';
                }
                field("Target Term"; Rec."Target Term")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the translated term.';
                }
                field("Language Code"; Rec."Language Code")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the target language.';
                }
                field(Notes; Rec.Notes)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies additional context for the term.';
                }
            }
        }
    }
}