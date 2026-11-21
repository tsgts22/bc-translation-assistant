table 50002 "Translation Log"
{
    Caption = 'Translation Log';
    DataClassification = CustomerContent;
    Access = Internal;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            AutoIncrement = true;
        }
        field(2; "App ID"; Guid)
        {
            Caption = 'App ID';
            NotBlank = true;
        }
        field(3; "Log Type"; Enum "Translation Log Type")
        {
            Caption = 'Log Type';
        }
        field(4; Status; Enum "Translation Log Status")
        {
            Caption = 'Status';
        }
        field(5; "Started At"; DateTime)
        {
            Caption = 'Started At';
        }
        field(6; "Finished At"; DateTime)
        {
            Caption = 'Finished At';
        }
        field(7; "Processed Count"; Integer)
        {
            Caption = 'Processed Count';
        }
        field(8; "Error Message"; Text[250])
        {
            Caption = 'Error Message';
        }
        field(9; "Operation ID"; Guid)
        {
            Caption = 'Operation ID';
            DataClassification = SystemMetadata;
        }
        field(10; "Target Language Code"; Code[10])
        {
            Caption = 'Target Language Code';
            TableRelation = Language.Code;
        }
        field(11; "Run Summary"; Text[500])
        {
            Caption = 'Run Summary';
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(AppStartedAt; "App ID", "Started At")
        {
        }
        key(StatusStartedAt; Status, "Started At")
        {
        }
    }
}
