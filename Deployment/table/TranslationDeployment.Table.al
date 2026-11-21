table 50005 "Translation Deployment"
{
    Caption = 'Translation Deployment';
    DataClassification = CustomerContent;
    Access = Internal;

    fields
    {
        field(1; "Operation ID"; Guid)
        {
            Caption = 'Operation ID';
        }
        field(2; "App ID"; Guid)
        {
            Caption = 'App ID';
        }
        field(3; "Package ID"; Guid)
        {
            Caption = 'Package ID';
        }
        field(4; "App Name"; Text[100])
        {
            Caption = 'App Name';
        }
        field(5; Publisher; Text[100])
        {
            Caption = 'Publisher';
        }
        field(6; Version; Text[30])
        {
            Caption = 'Version';
        }
        field(7; "Started On"; DateTime)
        {
            Caption = 'Started On';
        }
        field(8; "Processing Status"; Enum "Translation Deploy Status")
        {
            Caption = 'Processing Status';
        }
        field(9; "Deployment Status"; Enum "Translation Deployment Status")
        {
            Caption = 'Deployment Status';
        }
        field(10; "Attempt Count"; Integer)
        {
            Caption = 'Attempt Count';
        }
        field(11; "Last Checked At"; DateTime)
        {
            Caption = 'Last Checked At';
        }
        field(12; "Processing Started At"; DateTime)
        {
            Caption = 'Processing Started At';
        }
        field(13; "Finished At"; DateTime)
        {
            Caption = 'Finished At';
        }
        field(14; "Last Error"; Text[2048])
        {
            Caption = 'Last Error';
        }
    }

    keys
    {
        key(PK; "Operation ID")
        {
            Clustered = true;
        }
        key(ProcessingStatusStartedOn; "Processing Status", "Started On")
        {
        }
    }
}
