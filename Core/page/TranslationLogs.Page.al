page 50006 "Translation Logs"
{
    Caption = 'Translation Logs';
    PageType = List;
    SourceTable = "Translation Log";
    UsageCategory = Lists;
    ApplicationArea = All;
    Editable = false;
    SourceTableView = sorting("Entry No.") order(Descending);

    layout
    {
        area(Content)
        {
            repeater(General)
            {
                field("Entry No."; Rec."Entry No.")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the entry number of the translation log.';
                }
                field("App ID"; Rec."App ID")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the application ID associated with the translation log.';
                }
                field("Log Type"; Rec."Log Type")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the type of the translation log.';
                }
                field(Status; Rec.Status)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the status of the translation log.';
                }
                field("Started At"; Rec."Started At")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies when the translation log started.';
                }
                field("Finished At"; Rec."Finished At")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies when the translation log finished.';
                }
                field("Processed Count"; Rec."Processed Count")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of processed items in the translation log.';
                }
                field("Target Language Code"; Rec."Target Language Code")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the target language used for the translation run.';
                }
                field("Run Summary"; Rec."Run Summary")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the outcome counts for the translation run.';
                }
                field("Error Message"; Rec."Error Message")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the error message of the translation log.';
                }
            }
        }
    }
}
