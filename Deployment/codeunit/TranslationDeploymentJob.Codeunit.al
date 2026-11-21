codeunit 50003 "Translation Deployment Job"
{
    Access = Internal;
    Permissions = tabledata "Translation Deployment" = RIMD,
                  tabledata "Translation Log" = RIMD;

    trigger OnRun()
    var
        TranslationDeployment: Record "Translation Deployment";
        PendingOperationIds: List of [Guid];
        OperationId: Guid;
    begin
        TranslationDeployment.SetLoadFields("Operation ID");
        TranslationDeployment.SetRange("Processing Status", TranslationDeployment."Processing Status"::Pending);
        if TranslationDeployment.FindSet() then
            repeat
                PendingOperationIds.Add(TranslationDeployment."Operation ID");
            until TranslationDeployment.Next() = 0;

        foreach OperationId in PendingOperationIds do
            ProcessPendingOperation(OperationId);
    end;

    local procedure ProcessPendingOperation(OperationId: Guid)
    var
        TempDeploymentStatus: Record "Extension Deployment Status" temporary;
        CurrentDeploymentStatus: Record "Extension Deployment Status" temporary;
        TranslationDeployment: Record "Translation Deployment";
        TranslationSetup: Record "Translation Setup";
        TranslationAutoMgt: Codeunit "Translation Auto Mgt.";
        ErrorText: Text;
        FoundOperation: Boolean;
    begin
        TranslationSetup.SetLoadFields("Auto Import");
        if not TranslationSetup.GetSetup() or not TranslationSetup."Auto Import" then
            exit;

        ClearLastError();
        if not TryRefreshDeploymentStatus(OperationId) then begin
            ErrorText := GetLastErrorText();
            if ErrorText = '' then
                ErrorText := StrSubstNo(RefreshDeploymentStatusFailedErr, Format(OperationId));
            MarkPendingOperationFailed(OperationId, "Translation Deployment Status"::Unknown, ErrorText);
            exit;
        end;

        ClearLastError();
        if not TryGetDeploymentStatusEntries(TempDeploymentStatus) then begin
            ErrorText := GetLastErrorText();
            if ErrorText = '' then
                ErrorText := StrSubstNo(RetrieveDeploymentStatusFailedErr, Format(OperationId));
            MarkPendingOperationFailed(OperationId, "Translation Deployment Status"::Unknown, ErrorText);
            exit;
        end;

        TempDeploymentStatus.SetRange("Operation ID", OperationId);
        if TempDeploymentStatus.FindFirst() then begin
            CurrentDeploymentStatus := TempDeploymentStatus;
            FoundOperation := true;
        end;

        if not FoundOperation then begin
            MarkPendingOperationFailed(OperationId, "Translation Deployment Status"::NotFound, DeploymentOperationMissingAfterRefreshErr);
            exit;
        end;

        case CurrentDeploymentStatus.Status of
            CurrentDeploymentStatus.Status::InProgress:
                begin
                    SetPendingDeploymentStatus(OperationId, "Translation Deployment Status"::InProgress);
                    exit;
                end;
            CurrentDeploymentStatus.Status::Unknown:
                begin
                    MarkPendingOperationFailed(OperationId, "Translation Deployment Status"::Unknown,
                        StrSubstNo(UnknownDeploymentStatusErr, Format(OperationId)));
                    exit;
                end;
            CurrentDeploymentStatus.Status::Failed:
                begin
                    if not TryGetDeploymentDetailedStatus(OperationId, ErrorText) or (ErrorText = '') then
                        ErrorText := DeploymentReportedFailureErr;
                    MarkPendingOperationFailed(OperationId, "Translation Deployment Status"::Failed, ErrorText);
                    exit;
                end;
            CurrentDeploymentStatus.Status::NotFound:
                begin
                    MarkPendingOperationFailed(OperationId, "Translation Deployment Status"::NotFound, DeploymentOperationNotFoundErr);
                    exit;
                end;
            CurrentDeploymentStatus.Status::Completed:
                begin
                    if not StartImport(OperationId) then
                        exit;

                    if not TranslationDeployment.Get(OperationId) then
                        exit;

                    ClearLastError();

                    if not Codeunit.Run(Codeunit::"Translation Deployment Proc.", TranslationDeployment) then begin
                        ErrorText := GetLastErrorText();
                        if ErrorText = '' then
                            ErrorText := StrSubstNo(XlfImportFailedErr, Format(OperationId));
                        MarkImportFailed(OperationId, ErrorText);
                        exit;
                    end;

                    if TranslationDeployment.Get(OperationId) then
                        if (TranslationDeployment."Processing Status" = TranslationDeployment."Processing Status"::Completed) and
                           not IsNullGuid(TranslationDeployment."App ID")
                        then
                            TranslationAutoMgt.TranslateAfterImport(TranslationDeployment."App ID");
                end;
        end;
    end;

    local procedure SetPendingDeploymentStatus(OperationId: Guid; DeploymentStatus: Enum "Translation Deployment Status")
    var
        TranslationDeployment: Record "Translation Deployment";
    begin
        TranslationDeployment.ReadIsolation := IsolationLevel::UpdLock;

        if not TranslationDeployment.Get(OperationId) then
            exit;

        if TranslationDeployment."Processing Status" <> TranslationDeployment."Processing Status"::Pending then
            exit;

        TranslationDeployment."Deployment Status" := DeploymentStatus;
        TranslationDeployment."Last Checked At" := CurrentDateTime;
        Clear(TranslationDeployment."Processing Started At");
        Clear(TranslationDeployment."Finished At");
        if DeploymentStatus = DeploymentStatus::InProgress then
            Clear(TranslationDeployment."Last Error");
        TranslationDeployment.Modify();
    end;

    local procedure StartImport(OperationId: Guid): Boolean
    var
        TranslationDeployment: Record "Translation Deployment";
    begin
        TranslationDeployment.ReadIsolation := IsolationLevel::UpdLock;

        if not TranslationDeployment.Get(OperationId) then
            exit(false);

        if TranslationDeployment."Processing Status" <> TranslationDeployment."Processing Status"::Pending then
            exit(false);

        TranslationDeployment."Deployment Status" := TranslationDeployment."Deployment Status"::Completed;
        TranslationDeployment."Processing Status" := TranslationDeployment."Processing Status"::Processing;
        TranslationDeployment."Processing Started At" := CurrentDateTime;
        TranslationDeployment."Last Checked At" := CurrentDateTime;
        Clear(TranslationDeployment."Finished At");
        Clear(TranslationDeployment."Last Error");
        TranslationDeployment.Modify();

        Commit();
        exit(true);
    end;

    local procedure MarkPendingOperationFailed(OperationId: Guid; DeploymentStatus: Enum "Translation Deployment Status"; ErrorText: Text)
    var
        TranslationDeployment: Record "Translation Deployment";
    begin
        TranslationDeployment.ReadIsolation := IsolationLevel::UpdLock;

        if not TranslationDeployment.Get(OperationId) then
            exit;

        if TranslationDeployment."Processing Status" <> TranslationDeployment."Processing Status"::Pending then
            exit;

        TranslationDeployment."Deployment Status" := DeploymentStatus;
        TranslationDeployment."Processing Status" := TranslationDeployment."Processing Status"::Failed;
        TranslationDeployment."Last Checked At" := CurrentDateTime;
        TranslationDeployment."Finished At" := CurrentDateTime;
        TranslationDeployment."Last Error" := CopyStr(ErrorText, 1, MaxStrLen(TranslationDeployment."Last Error"));
        Clear(TranslationDeployment."Processing Started At");
        TranslationDeployment.Modify();

        WriteFailureLog(OperationId, TranslationDeployment."App ID", TranslationDeployment."Last Error");
    end;

    local procedure MarkImportFailed(OperationId: Guid; ErrorText: Text)
    var
        TranslationDeployment: Record "Translation Deployment";
    begin
        TranslationDeployment.ReadIsolation := IsolationLevel::UpdLock;

        if not TranslationDeployment.Get(OperationId) then
            exit;

        if TranslationDeployment."Processing Status" <> TranslationDeployment."Processing Status"::Processing then
            exit;

        TranslationDeployment."Processing Status" := TranslationDeployment."Processing Status"::Failed;
        TranslationDeployment."Last Checked At" := CurrentDateTime;
        TranslationDeployment."Finished At" := CurrentDateTime;
        TranslationDeployment."Last Error" := CopyStr(ErrorText, 1, MaxStrLen(TranslationDeployment."Last Error"));
        Clear(TranslationDeployment."Processing Started At");
        TranslationDeployment.Modify();

        WriteFailureLog(OperationId, TranslationDeployment."App ID", TranslationDeployment."Last Error");
    end;

    local procedure WriteFailureLog(OperationId: Guid; AppId: Guid; ErrorText: Text)
    var
        TranslationLog: Record "Translation Log";
    begin
        if IsNullGuid(AppId) then
            exit;

        TranslationLog.SetRange("Operation ID", OperationId);
        TranslationLog.SetRange("App ID", AppId);
        TranslationLog.SetRange("Log Type", TranslationLog."Log Type"::Import);
        if TranslationLog.FindLast() then begin
            TranslationLog.Status := TranslationLog.Status::Failed;
            TranslationLog."Finished At" := CurrentDateTime;
            TranslationLog."Error Message" := CopyStr(ErrorText, 1, MaxStrLen(TranslationLog."Error Message"));
            TranslationLog."Processed Count" := 0;
            TranslationLog.Modify();
            exit;
        end;

        TranslationLog.Init();
        TranslationLog."App ID" := AppId;
        TranslationLog."Operation ID" := OperationId;
        TranslationLog."Log Type" := TranslationLog."Log Type"::Import;
        TranslationLog.Status := TranslationLog.Status::Failed;
        TranslationLog."Started At" := CurrentDateTime;
        TranslationLog."Finished At" := CurrentDateTime;
        TranslationLog."Error Message" := CopyStr(ErrorText, 1, MaxStrLen(TranslationLog."Error Message"));
        TranslationLog.Insert(true);
    end;

    [TryFunction]
    local procedure TryRefreshDeploymentStatus(OperationId: Guid)
    var
        ExtensionManagement: Codeunit "Extension Management";
    begin
        ExtensionManagement.RefreshStatus(OperationId);
    end;

    [TryFunction]
    local procedure TryGetDeploymentStatusEntries(var TempDeploymentStatus: Record "Extension Deployment Status" temporary)
    var
        ExtensionManagement: Codeunit "Extension Management";
    begin
        ExtensionManagement.GetAllExtensionDeploymentStatusEntries(TempDeploymentStatus);
    end;

    [TryFunction]
    local procedure TryGetDeploymentDetailedStatus(OperationId: Guid; var ErrorText: Text)
    var
        ExtensionManagement: Codeunit "Extension Management";
    begin
        ErrorText := ExtensionManagement.GetDeploymentDetailedStatusMessage(OperationId);
    end;

    var
        RefreshDeploymentStatusFailedErr: Label 'Could not refresh deployment status for operation %1.', Comment = '%1 = deployment operation ID';
        RetrieveDeploymentStatusFailedErr: Label 'Could not retrieve deployment status entries for operation %1.', Comment = '%1 = deployment operation ID';
        DeploymentOperationMissingAfterRefreshErr: Label 'Business Central did not return this deployment operation after refreshing its status.';
        UnknownDeploymentStatusErr: Label 'Business Central returned Unknown for deployment operation %1.', Comment = '%1 = deployment operation ID';
        DeploymentReportedFailureErr: Label 'Business Central reported that the deployment operation failed.';
        DeploymentOperationNotFoundErr: Label 'Business Central reports that the deployment operation was not found.';
        XlfImportFailedErr: Label 'XLF import failed for deployment operation %1.', Comment = '%1 = deployment operation ID';
}
