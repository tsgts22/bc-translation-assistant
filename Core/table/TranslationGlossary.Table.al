table 50003 "Translation Glossary"
{
    Caption = 'Translation Glossary';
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
        field(2; "Source Term"; Text[100])
        {
            Caption = 'Source Term';
            NotBlank = true;
        }
        field(3; "Target Term"; Text[100])
        {
            Caption = 'Target Term';
            NotBlank = true;
        }
        field(4; "Language Code"; Code[10])
        {
            Caption = 'Language Code';
            TableRelation = Language.Code;
            NotBlank = true;
        }
        field(5; Notes; Text[250])
        {
            Caption = 'Notes';
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(SourceTermLanguage; "Source Term", "Language Code")
        {
            Unique = true;
        }
        key(LanguageCodeSourceTerm; "Language Code", "Source Term")
        {
        }
    }
}
