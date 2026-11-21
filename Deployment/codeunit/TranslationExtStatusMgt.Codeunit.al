codeunit 50001 "Translation Ext. Status Mgt."
{
    Access = Internal;
    Permissions = tabledata "Translation Deployment" = RIMD;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Upgrade Triggers", OnAfterUpgradeCommitPerDatabase, '', false, false)]
    local procedure OnAfterUpgradeCommitPerDatabase()
    var
        TempDeploymentStatus: Record "Extension Deployment Status" temporary;
        LatestDeploymentStatus: Record "Extension Deployment Status" temporary;
        TranslationDeployment: Record "Translation Deployment";
        ExtensionManagement: Codeunit "Extension Management";
        LatestStartedOn: DateTime;
        LatestOperationCount: Integer;
    begin
        ExtensionManagement.GetAllExtensionDeploymentStatusEntries(TempDeploymentStatus);
        if TempDeploymentStatus.FindSet() then
            repeat
                if TempDeploymentStatus."Started On" > LatestStartedOn then begin
                    LatestStartedOn := TempDeploymentStatus."Started On";
                    LatestDeploymentStatus := TempDeploymentStatus;
                    LatestOperationCount := 1;
                end else
                    if TempDeploymentStatus."Started On" = LatestStartedOn then
                        LatestOperationCount += 1;
            until TempDeploymentStatus.Next() = 0;

        if LatestOperationCount <> 1 then
            exit;

        if LatestDeploymentStatus."Operation Type" <> LatestDeploymentStatus."Operation Type"::DeployPackage then
            exit;

        TranslationDeployment.LockTable();
        if TranslationDeployment.Get(LatestDeploymentStatus."Operation ID") then
            exit;

        TranslationDeployment.Init();
        TranslationDeployment."Operation ID" := LatestDeploymentStatus."Operation ID";
        TranslationDeployment."Started On" := LatestDeploymentStatus."Started On";
        TranslationDeployment."Processing Status" := TranslationDeployment."Processing Status"::Pending;
        case LatestDeploymentStatus.Status of
            LatestDeploymentStatus.Status::InProgress:
                TranslationDeployment."Deployment Status" := TranslationDeployment."Deployment Status"::InProgress;
            LatestDeploymentStatus.Status::Failed:
                TranslationDeployment."Deployment Status" := TranslationDeployment."Deployment Status"::Failed;
            LatestDeploymentStatus.Status::Completed:
                TranslationDeployment."Deployment Status" := TranslationDeployment."Deployment Status"::Completed;
            LatestDeploymentStatus.Status::NotFound:
                TranslationDeployment."Deployment Status" := TranslationDeployment."Deployment Status"::NotFound;
            else
                TranslationDeployment."Deployment Status" := TranslationDeployment."Deployment Status"::Unknown;
        end;

        TranslationDeployment.Insert();
    end;
}
