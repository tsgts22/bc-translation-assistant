codeunit 50013 "Translation Deployment Cleanup"
{
    Access = Internal;

    trigger OnRun()
    begin
        CleanupDeploymentRecords();
    end;

    local procedure CleanupDeploymentRecords()
    var
        TranslationSetup: Record "Translation Setup";
        TranslationDeployment: Record "Translation Deployment";
        CutoffDateTime: DateTime;
    begin
        if not TranslationSetup.Get() then
            exit;

        if TranslationSetup."Deployment Retention Days" <= 0 then
            exit;

        CutoffDateTime := CreateDateTime(Today() - TranslationSetup."Deployment Retention Days", 000000T);

        TranslationDeployment.SetFilter("Processing Status", '%1|%2', TranslationDeployment."Processing Status"::Completed, TranslationDeployment."Processing Status"::Failed);
        TranslationDeployment.SetFilter("Finished At", '<%1', CutoffDateTime);
        TranslationDeployment.DeleteAll();
    end;
}
