table 50001 "Translation App"
{
    Caption = 'Translation App';
    DataClassification = CustomerContent;
    Permissions = tabledata "Translation Entry" = RD;
    Access = Internal;

    fields
    {
        field(1; "App ID"; Guid)
        {
            Caption = 'App ID';
            Editable = false;
        }
        field(2; "App Name"; Text[100])
        {
            Caption = 'App Name';
            Editable = false;
        }
        field(3; Publisher; Text[100])
        {
            Caption = 'Publisher';
            Editable = false;
        }
        field(4; "Version"; Text[20])
        {
            Caption = 'Version';
            Editable = false;
        }
        field(5; "Last Import Date"; DateTime)
        {
            Caption = 'Last Import Date';
            Editable = false;
        }
        field(6; "Total Strings"; Integer)
        {
            Caption = 'Total Strings';
            Editable = false;
        }
        field(7; "Translated Strings"; Integer)
        {
            Caption = 'Translated Strings';
            Editable = false;
        }
        field(8; "Coverage %"; Decimal)
        {
            Caption = 'Coverage %';
            Editable = false;
        }
        field(9; "Source Language Code"; Code[10])
        {
            Caption = 'Source Language Code';
            TableRelation = Language.Code;
            Editable = false;
        }
    }

    keys
    {
        key(PK; "App ID")
        {
            Clustered = true;
        }
    }

    trigger OnDelete()
    var
        TranslationEntry: Record "Translation Entry";
    begin
        TranslationEntry.SetRange("App ID", "App ID");
        TranslationEntry.DeleteAll(true);
    end;
}
