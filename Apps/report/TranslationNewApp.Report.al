report 50000 "Translation New App"
{
    Caption = 'Create Translation App';
    ProcessingOnly = true;
    UsageCategory = None;
    ApplicationArea = All;

    requestpage
    {
        layout
        {
            area(Content)
            {
                group(General)
                {
                    field(AppName; AppName)
                    {
                        ApplicationArea = All;
                        Caption = 'App Name';
                        ToolTip = 'Specifies the name of the application. Use the lookup to select an installed application.';

                        trigger OnLookup(var Text: Text): Boolean
                        var
                            InstalledApp: Record "NAV App Installed App";
                            TranslationInstalledApps: Page "Translation Installed Apps";
                        begin
                            TranslationInstalledApps.LookupMode(true);

                            if TranslationInstalledApps.RunModal() <> Action::LookupOK then
                                exit(false);

                            TranslationInstalledApps.GetRecord(InstalledApp);

                            Text := CopyStr(InstalledApp.Name, 1, MaxStrLen(AppName));
                            AppId := InstalledApp."App ID";
                            Publisher := CopyStr(InstalledApp.Publisher, 1, MaxStrLen(Publisher));
                            AppVersion := CopyStr(TranslationInstalledApps.GetSelectedVersion(), 1, MaxStrLen(AppVersion));

                            exit(true);
                        end;
                    }
                    field(AppId; AppId)
                    {
                        ApplicationArea = All;
                        Caption = 'App ID';
                        ToolTip = 'Specifies the unique identifier of the application.';
                    }
                    field(Publisher; Publisher)
                    {
                        ApplicationArea = All;
                        Caption = 'Publisher';
                        ToolTip = 'Specifies the application publisher.';
                    }
                    field(AppVersion; AppVersion)
                    {
                        ApplicationArea = All;
                        Caption = 'Version';
                        ToolTip = 'Specifies the application version.';
                        Editable = false;
                    }
                }
            }
        }
    }

    trigger OnInitReport()
    begin
        AppVersion := '1.0.0.0';
    end;

    trigger OnPreReport()
    begin
        if IsNullGuid(AppId) then
            Error(EmptyAppIdErr);

        AppDetailsConfirmed := true;
    end;

    procedure GetAppDetails(var AppIdOut: Guid; var AppNameOut: Text[100]; var PublisherOut: Text[100]; var VersionOut: Text[20]; var ConfirmedOut: Boolean)
    begin
        AppIdOut := AppId;
        AppNameOut := AppName;
        PublisherOut := Publisher;
        VersionOut := AppVersion;
        ConfirmedOut := AppDetailsConfirmed;
    end;

    var
        AppId: Guid;
        AppName, Publisher : Text[100];
        AppVersion: Text[20];
        AppDetailsConfirmed: Boolean;
        EmptyAppIdErr: Label 'App ID must not be empty.';
}
