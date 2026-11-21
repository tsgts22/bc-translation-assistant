page 50007 "Translation Installed Apps"
{
    Caption = 'Installed Applications';
    PageType = List;
    SourceTable = "NAV App Installed App";
    UsageCategory = None;
    ApplicationArea = All;
    Editable = false;
    Permissions = tabledata "NAV App Installed App" = R;

    layout
    {
        area(Content)
        {
            repeater(General)
            {
                field(Name; Rec.Name)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the name of the installed application.';
                }
                field(Publisher; Rec.Publisher)
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the publisher of the installed application.';
                }
                field(Version; VersionTxt)
                {
                    ApplicationArea = All;
                    Caption = 'Version';
                    ToolTip = 'Specifies the version of the installed application.';
                }
                field("App ID"; Rec."App ID")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the unique ID of the installed application.';
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        VersionTxt := GetSelectedVersion();
    end;

    procedure GetSelectedVersion(): Text
    begin
        exit(StrSubstNo('%1.%2.%3.%4', Rec."Version Major", Rec."Version Minor", Rec."Version Build", Rec."Version Revision"));
    end;

    var
        VersionTxt: Text;
}
