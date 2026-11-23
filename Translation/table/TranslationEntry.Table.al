table 50004 "Translation Entry"
{
    Caption = 'Translation Entry';
    DataClassification = CustomerContent;
    Access = Internal;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            Editable = false;
            AutoIncrement = true;
        }
        field(2; "App ID"; Guid)
        {
            Caption = 'App ID';
            Editable = false;
            NotBlank = true;
        }
        field(3; "Translation Unit ID"; Text[250])
        {
            Caption = 'Translation Unit ID';
            Editable = false;
            NotBlank = true;
        }
        field(4; "Source Text"; Text[250])
        {
            Caption = 'Source Text';
            Editable = false;
        }
        field(5; "Target Text"; Text[250])
        {
            Caption = 'Target Text';

            trigger OnValidate()
            begin
                if ("Target Text" <> xRec."Target Text") and (xRec."Target Text" <> '') then begin
                    Clear("AI Suggestion");
                    Clear("AI Score");
                end;

                if "Target Text" <> '' then
                    Status := Status::Translated
                else
                    Status := Status::Pending;
            end;
        }
        field(6; "Language Code"; Code[10])
        {
            Caption = 'Language Code';
            TableRelation = Language.Code;
            NotBlank = true;
        }
        field(7; Status; Enum "Translation Status")
        {
            Caption = 'Status';
            Editable = false;
        }
        field(8; "AI Score"; Decimal)
        {
            Caption = 'AI Score';
            Editable = false;
        }
        field(9; "AI Suggestion"; Text[250])
        {
            Caption = 'AI Suggestion';
            Editable = false;
        }
        field(10; "Created At"; DateTime)
        {
            Caption = 'Created At';
            Editable = false;
        }
        field(11; Obsolete; Boolean)
        {
            Caption = 'Obsolete';
            Editable = false;
        }
        field(12; "XLF Context"; Text[500])
        {
            Caption = 'XLF Context';
            Editable = false;
        }
        field(13; User; Text[100])
        {
            Caption = 'User';
            Editable = false;
            FieldClass = FlowField;
            CalcFormula = Lookup(User."User Name" where("User Security ID" = field(SystemModifiedBy)));
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(AppUnitLanguage; "App ID", "Translation Unit ID", "Language Code")
        {
            Unique = true;
        }
        key(AppLanguageStatus; "App ID", "Language Code", Status)
        {
        }
        key(AppLanguageObsoleteTarget; "App ID", "Language Code", Obsolete, "Target Text")
        {
        }
    }
}
