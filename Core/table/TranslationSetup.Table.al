table 50000 "Translation Setup"
{
    Caption = 'Translation Setup';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
            Editable = false;
        }
        field(2; "Auto Import"; Boolean)
        {
            Caption = 'Auto Import';
        }
        field(3; "Auto Translate"; Boolean)
        {
            Caption = 'Auto Translate';
        }
        field(4; "Default Language"; Code[10])
        {
            Caption = 'Target Language Code';
            TableRelation = Language.Code;
            NotBlank = true;

            trigger OnValidate()
            var
                TranslationAppMgt: Codeunit "Translation App Mgt.";
            begin
                if "Default Language" <> xRec."Default Language" then
                    TranslationAppMgt.RecalculateAllStatistics("Default Language");
            end;
        }
        field(5; "OpenAI API Key"; Text[250])
        {
            Caption = 'OpenAI API Key';
            ExtendedDatatype = Masked;
        }
        field(6; "AI Confidence Threshold"; Decimal)
        {
            Caption = 'AI Confidence Threshold';
            InitValue = 0.80;
            MinValue = 0;
            MaxValue = 1;
            DecimalPlaces = 0 : 5;
        }
        field(7; "AI Provider"; Enum "Translation AI Provider Type")
        {
            Caption = 'AI Provider';
            InitValue = OpenAI;
        }
        field(8; "Gemini API Key"; Text[250])
        {
            Caption = 'Gemini API Key';
            ExtendedDatatype = Masked;
        }
        field(9; "Deployment Retention Days"; Integer)
        {
            Caption = 'Deployment Retention Days';
            InitValue = 30;
            MinValue = 1;
        }
        field(10; "Log Retention Days"; Integer)
        {
            Caption = 'Log Retention Days';
            InitValue = 30;
            MinValue = 1;
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }

    procedure GetSetup(): Boolean
    begin
        exit(Get(''));
    end;
}
