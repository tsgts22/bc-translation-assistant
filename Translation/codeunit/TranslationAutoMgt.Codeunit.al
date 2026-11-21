codeunit 50010 "Translation Auto Mgt."
{
    Access = Internal;
    TableNo = "Translation Log";
    Permissions = tabledata "Translation App" = R,
                  tabledata "Translation Entry" = RM,
                  tabledata "Translation Log" = RIM,
                  tabledata "Translation Setup" = R;

    trigger OnRun()
    begin
        if Rec.Status = Rec.Status::Failed then begin
            FinalizeUnexpectedFailure(Rec);
            exit;
        end;

        Rec.Insert(true);
        Commit();
        RunTranslationPass(Rec);
    end;

    procedure TranslateAfterImport(AppId: Guid)
    var
        TranslationSetup: Record "Translation Setup";
    begin
        TranslationSetup.SetLoadFields("Auto Translate");
        if not TranslationSetup.GetSetup() then
            exit;

        if TranslationSetup."Auto Translate" then
            RunTranslation(AppId);
    end;

    procedure TranslateManually(AppId: Guid): Text
    begin
        exit(RunTranslation(AppId));
    end;

    local procedure RunTranslation(AppId: Guid): Text
    var
        RunLog: Record "Translation Log";
        TranslationWorker: Codeunit "Translation Auto Mgt.";
        TelemetryDimensions: Dictionary of [Text, Text];
        RunId: Guid;
        StartedAt: DateTime;
    begin
        if IsNullGuid(AppId) then
            Error(MissingAppErr);

        RunId := CreateGuid();
        StartedAt := CurrentDateTime;
        InitializeRunLog(RunLog, AppId, RunId, StartedAt);

        if TranslationWorker.Run(RunLog) then
            exit(FormatRunResult(RunLog));

        ClearLastError();
        Clear(TranslationWorker);
        Clear(RunLog);
        InitializeRunLog(RunLog, AppId, RunId, StartedAt);
        RunLog.Status := RunLog.Status::Failed;
        if TranslationWorker.Run(RunLog) then
            exit(FormatRunResult(RunLog));

        ClearLastError();
        Session.LogMessage('TRAUTO001', FailureLogErr, Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, TelemetryDimensions);
        exit(FailureLogErr);
    end;

    local procedure InitializeRunLog(var RunLog: Record "Translation Log"; AppId: Guid; RunId: Guid; StartedAt: DateTime)
    begin
        RunLog.Init();
        RunLog."App ID" := AppId;
        RunLog."Operation ID" := RunId;
        RunLog."Log Type" := RunLog."Log Type"::Translation;
        RunLog.Status := RunLog.Status::Pending;
        RunLog."Started At" := StartedAt;
    end;

    local procedure RunTranslationPass(var RunLog: Record "Translation Log")
    var
        TranslationApp: Record "Translation App";
        TranslationSetup: Record "Translation Setup";
        RemainingEntries: Dictionary of [Integer, BigInteger];
        TargetLanguageCode: Code[10];
    begin
        RunLog.Status := RunLog.Status::Running;
        SaveRunProgress(RunLog);

        TranslationSetup.SetLoadFields("AI Confidence Threshold");
        if not TranslationSetup.GetSetup() then
            RunErrorText := MissingLanguageErr
        else
            if not TryGetTargetLanguageCode(TargetLanguageCode) then begin
                ClearLastError();
                RunErrorText := MissingLanguageErr;
            end else
                if (TranslationSetup."AI Confidence Threshold" < 0) or (TranslationSetup."AI Confidence Threshold" > 1) then
                    RunErrorText := InvalidThresholdErr
                else
                    if not TranslationApp.Get(RunLog."App ID") then
                        RunErrorText := MissingAppErr;

        RunLog."Target Language Code" := TargetLanguageCode;
        if RunErrorText = '' then begin
            ApplyGlossary(RunLog."App ID", TargetLanguageCode, RemainingEntries);
            UnprocessedCount := RemainingEntries.Count();
            SaveRunProgress(RunLog);
            Commit();
            if UnprocessedCount > 0 then
                TranslateRemainingEntries(RunLog, TranslationApp, TranslationSetup."AI Confidence Threshold", RemainingEntries);
        end;

        if (GlossaryCount + AITranslatedCount) > 0 then
            RecalculateStatistics(RunLog."App ID");

        RunLog.Status := RunLog.Status::Completed;
        if (FailedCount > 0) or (RunErrorText <> '') then
            RunLog.Status := RunLog.Status::Failed
        else
            if ReviewCount > 0 then
                RunLog.Status := RunLog.Status::"Needs Review";

        RunLog."Finished At" := CurrentDateTime;
        SaveRunProgress(RunLog);
    end;

    [TryFunction]
    local procedure TryGetTargetLanguageCode(var TargetLanguageCode: Code[10])
    var
        TranslationAppMgt: Codeunit "Translation App Mgt.";
    begin
        TargetLanguageCode := TranslationAppMgt.GetTargetLanguageCode();
    end;

    local procedure ApplyGlossary(AppId: Guid; TargetLanguageCode: Code[10]; var RemainingEntries: Dictionary of [Integer, BigInteger])
    var
        TranslationEntry: Record "Translation Entry";
        TranslationGlossaryMgt: Codeunit "Translation Glossary Mgt.";
        GlossaryTerms: Dictionary of [Text, Text];
        TargetTerm: Text;
    begin
        SetEligibleFilters(TranslationEntry, AppId, TargetLanguageCode);
        TranslationEntry.SetLoadFields("Source Text", SystemRowVersion);
        if not TranslationEntry.FindSet() then
            exit;

        TranslationGlossaryMgt.LoadGlossaryTerms(TargetLanguageCode, GlossaryTerms);
        repeat
            if GlossaryTerms.Get(TranslationEntry."Source Text", TargetTerm) and (TargetTerm <> '') then
                SaveGlossaryResult(TranslationEntry."Entry No.", TranslationEntry.SystemRowVersion, AppId, TargetLanguageCode, TargetTerm)
            else
                RemainingEntries.Add(TranslationEntry."Entry No.", TranslationEntry.SystemRowVersion);
        until TranslationEntry.Next() = 0;
    end;

    local procedure SaveGlossaryResult(EntryNo: Integer; OriginalVersion: BigInteger; AppId: Guid; TargetLanguageCode: Code[10]; TargetTerm: Text)
    var
        TranslationEntry: Record "Translation Entry";
    begin
        TranslationEntry.ReadIsolation(IsolationLevel::UpdLock);
        if not TranslationEntry.Get(EntryNo) then begin
            SkippedCount += 1;
            exit;
        end;

        if (TranslationEntry.SystemRowVersion <> OriginalVersion) or (TranslationEntry."App ID" <> AppId) or (TranslationEntry."Language Code" <> TargetLanguageCode) or
        TranslationEntry.Obsolete or (TranslationEntry."Target Text" <> '') or
        not (TranslationEntry.Status in [TranslationEntry.Status::Pending, TranslationEntry.Status::Failed]) then begin
            SkippedCount += 1;
            exit;
        end;

        TranslationEntry.Validate("Target Text", CopyStr(TargetTerm, 1, MaxStrLen(TranslationEntry."Target Text")));
        GlossaryCount += 1;
        TranslationEntry.Modify(true);
    end;

    local procedure TranslateRemainingEntries(var RunLog: Record "Translation Log"; TranslationApp: Record "Translation App"; ConfidenceThreshold: Decimal; RemainingEntries: Dictionary of [Integer, BigInteger])
    var
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        Provider: Interface "Translation AI Provider";
        RemainingEntryNos: List of [Integer];
        SourceLanguage, TargetLanguage : Text;
        EntryFilter: Text;
        BatchSize: Integer;
        i: Integer;
        BatchCount: Integer;
        StopProcessing: Boolean;
    begin
        TranslationAIMgt.GetProvider(Provider);
        if not Provider.HasApiKey() then begin
            AISkippedMissingKey := true;
            exit;
        end;

        if not TranslationAIMgt.TryGetLanguageTag(TranslationApp."Source Language Code", SourceLanguage) or
        not TranslationAIMgt.TryGetLanguageTag(RunLog."Target Language Code", TargetLanguage) then begin
            RunErrorText := MissingLanguageTagErr;
            exit;
        end;

        BatchSize := TranslationAIMgt.GetBatchSize();
        RemainingEntryNos := RemainingEntries.Keys();

        i := 1;
        while (i <= RemainingEntryNos.Count()) and not StopProcessing do begin
            Clear(EntryFilter);
            BatchCount := 0;
            while (i <= RemainingEntryNos.Count()) and (BatchCount < BatchSize) do begin
                if EntryFilter <> '' then
                    EntryFilter += '|';
                EntryFilter += Format(RemainingEntryNos.Get(i), 0, 9);
                i += 1;
                BatchCount += 1;
            end;
            ProcessBatch(RunLog, TranslationApp, Provider, SourceLanguage, TargetLanguage, ConfidenceThreshold, RemainingEntries, EntryFilter, BatchCount, StopProcessing);
        end;
    end;

    local procedure ProcessBatch(var RunLog: Record "Translation Log"; TranslationApp: Record "Translation App"; Provider: Interface "Translation AI Provider"; SourceLanguage: Text; TargetLanguage: Text; ConfidenceThreshold: Decimal; RemainingEntries: Dictionary of [Integer, BigInteger]; EntryFilter: Text; BatchCount: Integer; var StopProcessing: Boolean)
    var
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        BatchVersions: Dictionary of [Integer, BigInteger];
        BatchEntries: JsonArray;
        Results: JsonObject;
        BatchErrorText: Text;
        RequestAttempted: Boolean;
        NotSentCount: Integer;
    begin
        ReadBatch(RunLog, RemainingEntries, EntryFilter, BatchVersions, BatchEntries);
        NotSentCount := BatchCount - BatchVersions.Count();
        SkippedCount += NotSentCount;
        UnprocessedCount -= NotSentCount;
        if BatchVersions.Count() = 0 then
            exit;

        Commit();
        TranslationAIMgt.TranslateBatch(Provider, TranslationApp."App Name", TranslationApp.Publisher, SourceLanguage, TargetLanguage, BatchEntries, BatchVersions, Results, RequestAttempted, StopProcessing, BatchErrorText);
        if BatchErrorText <> '' then
            RunErrorText := BatchErrorText
        else
            if StopProcessing and not RequestAttempted then
                AISkippedMissingKey := true;

        if RequestAttempted then begin
            SaveBatchResults(RunLog, EntryFilter, BatchVersions, Results, ConfidenceThreshold);
            UnprocessedCount -= BatchVersions.Count();
        end;

        SaveRunProgress(RunLog);
        Commit();
    end;

    local procedure ReadBatch(RunLog: Record "Translation Log"; RemainingEntries: Dictionary of [Integer, BigInteger]; EntryFilter: Text; var BatchVersions: Dictionary of [Integer, BigInteger]; var BatchEntries: JsonArray)
    var
        TranslationEntry: Record "Translation Entry";
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        OriginalVersion: BigInteger;
    begin
        SetEligibleFilters(TranslationEntry, RunLog."App ID", RunLog."Target Language Code");
        TranslationEntry.SetFilter("Entry No.", EntryFilter);
        TranslationEntry.SetLoadFields("Source Text", "XLF Context", SystemRowVersion);
        if TranslationEntry.FindSet() then
            repeat
                if RemainingEntries.Get(TranslationEntry."Entry No.", OriginalVersion) and
                   (TranslationEntry.SystemRowVersion = OriginalVersion)
                then begin
                    BatchVersions.Add(TranslationEntry."Entry No.", OriginalVersion);
                    TranslationAIMgt.AddTranslationInput(BatchEntries, TranslationEntry."Entry No.", TranslationEntry."Source Text", TranslationEntry."XLF Context");
                end;
            until TranslationEntry.Next() = 0;
    end;

    local procedure SaveBatchResults(RunLog: Record "Translation Log"; EntryFilter: Text; BatchVersions: Dictionary of [Integer, BigInteger]; Results: JsonObject; ConfidenceThreshold: Decimal)
    var
        TranslationEntry: Record "Translation Entry";
        OriginalVersion: BigInteger;
        SavedCount: Integer;
    begin
        SetEligibleFilters(TranslationEntry, RunLog."App ID", RunLog."Target Language Code");
        TranslationEntry.SetFilter("Entry No.", EntryFilter);
        if TranslationEntry.FindSet(true) then
            repeat
                if BatchVersions.Get(TranslationEntry."Entry No.", OriginalVersion) and (TranslationEntry.SystemRowVersion = OriginalVersion) then begin
                    ApplyBatchResult(TranslationEntry, Results, ConfidenceThreshold);
                    SavedCount += 1;
                end;
            until TranslationEntry.Next() = 0;
        SkippedCount += BatchVersions.Count() - SavedCount;
    end;

    local procedure ApplyBatchResult(var TranslationEntry: Record "Translation Entry"; Results: JsonObject; ConfidenceThreshold: Decimal)
    var
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        TargetText: Text;
        ReviewReason: Text;
        Confidence: Decimal;
        NeedsReview: Boolean;
        ValidSuggestion: Boolean;
    begin
        if not TranslationAIMgt.TryGetTranslation(Results, TranslationEntry."Entry No.", TargetText, Confidence, NeedsReview, ReviewReason) then begin
            TranslationEntry.Status := TranslationEntry.Status::Failed;
            FailedCount += 1;
        end else begin
            TranslationEntry."AI Score" := Confidence;

            Clear(TranslationEntry."AI Suggestion");

            ValidSuggestion := (TargetText.Trim() <> '') and (StrLen(TargetText) <= MaxStrLen(TranslationEntry."AI Suggestion"));

            if ValidSuggestion and not NeedsReview and (Confidence >= ConfidenceThreshold) and (StrLen(TargetText) <= MaxStrLen(TranslationEntry."Target Text")) and
            not TranslationAIMgt.RequiresContext(TranslationEntry."Source Text", TranslationEntry."XLF Context") then begin
                TranslationEntry.Validate("Target Text", TargetText);
                AITranslatedCount += 1;
            end else begin
                if ValidSuggestion then
                    TranslationEntry."AI Suggestion" := TargetText;
                TranslationEntry.Status := TranslationEntry.Status::"Needs Review";
                ReviewCount += 1;
                if NeedsReview then
                    CountAIReviewReason(ReviewReason);
            end;
        end;
        TranslationEntry.Modify(true);
    end;

    local procedure CountAIReviewReason(ReviewReason: Text)
    var
        Category: Text;
        Occurrences: Integer;
    begin
        case LowerCase(ReviewReason.Trim()) of
            'ambiguous_source':
                Category := AmbiguousSourceLbl;
            'insufficient_context':
                Category := InsufficientContextLbl;
            'invalid_format':
                Category := InvalidFormatLbl;
            'length_limit':
                Category := LengthLimitLbl;
            'low_confidence':
                Category := LowConfidenceLbl;
            else
                Category := OtherReviewReasonLbl;
        end;

        if AIReviewReasonCounts.Get(Category, Occurrences) then
            AIReviewReasonCounts.Set(Category, Occurrences + 1)
        else
            AIReviewReasonCounts.Add(Category, 1);
    end;

    local procedure SetEligibleFilters(var TranslationEntry: Record "Translation Entry"; AppId: Guid; TargetLanguageCode: Code[10])
    begin
        TranslationEntry.SetCurrentKey("App ID", "Language Code", Status);
        TranslationEntry.SetRange("App ID", AppId);
        TranslationEntry.SetRange("Language Code", TargetLanguageCode);
        TranslationEntry.SetRange(Obsolete, false);
        TranslationEntry.SetRange("Target Text", '');
        TranslationEntry.SetFilter(Status, '%1|%2', TranslationEntry.Status::Pending, TranslationEntry.Status::Failed);
    end;

    local procedure SaveRunProgress(var RunLog: Record "Translation Log")
    var
        RunSummary: Text;
        ReviewReasons: Text;
        Category: Text;
    begin
        RunLog."Processed Count" := GlossaryCount + AITranslatedCount;
        RunSummary := StrSubstNo(RunSummaryMsg, GlossaryCount, AITranslatedCount, ReviewCount, FailedCount, SkippedCount, UnprocessedCount);

        foreach Category in AIReviewReasonCounts.Keys() do begin
            if ReviewReasons <> '' then
                ReviewReasons += '; ';
            ReviewReasons += StrSubstNo(ReviewReasonCountMsg, Category, AIReviewReasonCounts.Get(Category));
        end;

        if ReviewReasons <> '' then
            RunSummary += ' ' + StrSubstNo(AIReviewReasonsMsg, ReviewReasons);

        if AISkippedMissingKey then
            RunSummary += ' ' + AISkippedMissingKeyMsg;

        RunLog."Run Summary" := CopyStr(RunSummary, 1, MaxStrLen(RunLog."Run Summary"));
        RunLog."Error Message" := CopyStr(RunErrorText, 1, MaxStrLen(RunLog."Error Message"));
        RunLog.Modify();
    end;

    local procedure FinalizeUnexpectedFailure(var RunLog: Record "Translation Log")
    var
        SavedLog: Record "Translation Log";
    begin
        SavedLog.SetRange("App ID", RunLog."App ID");
        SavedLog.SetRange("Started At", RunLog."Started At");
        SavedLog.SetRange("Operation ID", RunLog."Operation ID");
        SavedLog.SetRange("Log Type", SavedLog."Log Type"::Translation);
        if SavedLog.FindFirst() then begin
            RunLog := SavedLog;
            RunLog.Status := RunLog.Status::Failed;
            RunLog."Finished At" := CurrentDateTime;
            RunLog."Error Message" := UnexpectedFailureErr;
            RunLog.Modify();
        end else begin
            RunLog."Finished At" := CurrentDateTime;
            RunLog."Error Message" := UnexpectedFailureErr;
            RunLog.Insert(true);
        end;

        if RunLog."Processed Count" > 0 then begin
            Commit();
            RecalculateStatistics(RunLog."App ID");
        end;
    end;

    local procedure RecalculateStatistics(AppId: Guid)
    var
        TranslationAppMgt: Codeunit "Translation App Mgt.";
    begin
        TranslationAppMgt.RecalculateAppStatistics(AppId);
    end;

    local procedure FormatRunResult(RunLog: Record "Translation Log"): Text
    begin
        if RunLog."Run Summary" = '' then
            exit(RunLog."Error Message");

        if RunLog."Error Message" = '' then
            exit(RunLog."Run Summary");

        exit(StrSubstNo(SummaryWithErrorMsg, RunLog."Run Summary", RunLog."Error Message"));
    end;

    var
        GlossaryCount: Integer;
        AITranslatedCount: Integer;
        ReviewCount: Integer;
        FailedCount: Integer;
        SkippedCount: Integer;
        UnprocessedCount: Integer;
        AISkippedMissingKey: Boolean;
        AIReviewReasonCounts: Dictionary of [Text, Integer];
        RunErrorText: Text;
        AISkippedMissingKeyMsg: Label 'AI translation was skipped because the selected provider has no API key.';
        MissingAppErr: Label 'Select an application before starting translation.';
        MissingLanguageErr: Label 'Select a valid target language in Translation Setup before starting translation.';
        MissingLanguageTagErr: Label 'Configure Translation XLF Code for the source and target languages before using the AI translation service.';
        InvalidThresholdErr: Label 'The AI confidence threshold must be between 0 and 1.';
        AmbiguousGlossaryMsg: Label 'Conflicting glossary terms require manual review.';
        UnexpectedFailureErr: Label 'Translation stopped unexpectedly. Results saved before the failure were kept.';
        FailureLogErr: Label 'Translation could not finish recording its result. Check Translation Logs for any saved progress.';
        RunSummaryMsg: Label 'Glossary: %1. AI: %2. Needs review: %3. Failed: %4. Skipped: %5. Not processed: %6.', Comment = '%1 = glossary translations, %2 = AI translations, %3 = entries needing review, %4 = failed entries, %5 = skipped entries, %6 = unprocessed entries';
        AIReviewReasonsMsg: Label 'AI review reasons: %1.', Comment = '%1 = list of review reasons and counts';
        ReviewReasonCountMsg: Label '%1 (%2)', Comment = '%1 = review reason, %2 = number of entries';
        AmbiguousSourceLbl: Label 'Ambiguous source';
        InsufficientContextLbl: Label 'Insufficient context';
        InvalidFormatLbl: Label 'Invalid format';
        LengthLimitLbl: Label 'Length limit';
        LowConfidenceLbl: Label 'Low confidence';
        OtherReviewReasonLbl: Label 'Other or unspecified';
        SummaryWithErrorMsg: Label '%1\%2', Comment = '%1 = counts from the translation run, %2 = error or warning';
}
