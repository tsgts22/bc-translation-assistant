codeunit 50014 "Translation Log Cleanup"
{
    Access = Internal;

    trigger OnRun()
    begin
        CleanupLogs();
    end;

    local procedure CleanupLogs()
    var
        TranslationSetup: Record "Translation Setup";
        TranslationLog: Record "Translation Log";
        CutoffDateTime: DateTime;
    begin
        if not TranslationSetup.Get() then
            exit;

        if TranslationSetup."Log Retention Days" <= 0 then
            exit;

        CutoffDateTime := CreateDateTime(Today() - TranslationSetup."Log Retention Days", 000000T);

        TranslationLog.SetFilter("Finished At", '<%1', CutoffDateTime);
        TranslationLog.DeleteAll();
    end;
}
