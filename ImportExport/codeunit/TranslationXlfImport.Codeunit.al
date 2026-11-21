codeunit 50004 "Translation XLF Import"
{
    Access = Internal;
    Permissions = tabledata Language = R,
                  tabledata "Translation Setup" = R,
                  tabledata "Translation App" = RM,
                  tabledata "Translation Entry" = RIMD;

    procedure ImportZipPackage(SourceTempBlob: Codeunit "Temp Blob"; AppId: Guid; var ProcessedCount: Integer; var ErrorText: Text): Boolean
    var
        DataCompression: Codeunit "Data Compression";
        ZipInStream: InStream;
        XlfInStream: InStream;
        XlfTempBlob: Codeunit "Temp Blob";
        EntryNames: List of [Text];
        EntryName, SelectedEntryName, SourceOnlyEntryName : Text;
        TargetFileCount, SourceOnlyFileCount : Integer;
        IsPriorityTarget: Boolean;
        ResourceValid: Boolean;
    begin
        ProcessedCount := 0;
        Clear(ErrorText);

        SourceTempBlob.CreateInStream(ZipInStream);
        DataCompression.OpenZipArchive(ZipInStream, false);
        DataCompression.GetEntryList(EntryNames);

        foreach EntryName in EntryNames do
            if IsXlfFile(EntryName) then begin
                ResourceValid := TryExtractXlfResource(DataCompression, EntryName, XlfTempBlob);

                if ResourceValid then begin
                    XlfTempBlob.CreateInStream(XlfInStream);
                    ResourceValid := ClassifyXlfResource(XlfInStream, IsPriorityTarget);
                end;

                if ResourceValid then begin
                    if IsPriorityTarget then begin
                        TargetFileCount += 1;
                        SelectedEntryName := EntryName;
                    end else begin
                        SourceOnlyFileCount += 1;
                        SourceOnlyEntryName := EntryName;
                    end;
                end;
            end;

        if TargetFileCount > 1 then
            ErrorText := PriorityXlfAmbiguousErr
        else
            if TargetFileCount = 0 then
                case SourceOnlyFileCount of
                    0:
                        ErrorText := NoValidXlfErr;
                    1:
                        SelectedEntryName := SourceOnlyEntryName;
                    else
                        ErrorText := SourceOnlyXlfAmbiguousErr;
                end;

        if ErrorText = '' then
            if not TryExtractXlfResource(DataCompression, SelectedEntryName, XlfTempBlob) then
                ErrorText := SelectedXlfExtractionErr;

        DataCompression.CloseZipArchive();
        if ErrorText <> '' then
            exit(false);

        exit(ImportSingleXlfFile(XlfTempBlob, SelectedEntryName, AppId, ProcessedCount, ErrorText));
    end;

    procedure ImportSingleXlfFile(XlfTempBlob: Codeunit "Temp Blob"; XlfFileName: Text; AppId: Guid; var ProcessedCount: Integer; var ErrorText: Text): Boolean
    var
        XlfXmlBuffer: Record "XML Buffer" temporary;
        TranslationApp: Record "Translation App";
        TranslationAppMgt: Codeunit "Translation App Mgt.";
        TranslationEntry: Record "Translation Entry";
        TranslationUnitIds: Dictionary of [Text, Boolean];
        XlfInStream: InStream;
        LanguageCode, SourceLanguageCode : Code[10];
        XlfValid: Boolean;
    begin
        ProcessedCount := 0;
        Clear(ErrorText);
        LanguageCode := TranslationAppMgt.GetTargetLanguageCode();

        TranslationApp.ReadIsolation := IsolationLevel::UpdLock;
        if not TranslationApp.Get(AppId) then begin
            ErrorText := StrSubstNo(TranslationAppNotFoundErr, AppId);
            exit(false);
        end;

        TranslationEntry.LockTable();

        XlfTempBlob.CreateInStream(XlfInStream);
        XlfValid := TryLoadXlfXml(XlfXmlBuffer, XlfInStream);
        if XlfValid then
            XlfValid := ValidateSourceLanguage(XlfXmlBuffer, TranslationApp, SourceLanguageCode);

        if not XlfValid then begin
            ErrorText := StrSubstNo(XlfValidationFailedErr, XlfFileName);
            exit(false);
        end;

        if not ProcessTranslationUnits(XlfXmlBuffer, AppId, LanguageCode, true, ProcessedCount, TranslationUnitIds, ErrorText) then
            exit(false);

        if not ProcessTranslationUnits(XlfXmlBuffer, AppId, LanguageCode, false, ProcessedCount, TranslationUnitIds, ErrorText) then
            exit(false);

        if TranslationApp."Source Language Code" = '' then begin
            TranslationApp."Source Language Code" := SourceLanguageCode;
            TranslationApp.Modify();
        end;

        SynchronizeObsoleteRecords(AppId, LanguageCode, TranslationUnitIds);

        exit(true);
    end;

    local procedure ClassifyXlfResource(XlfInStream: InStream; var IsPriorityTarget: Boolean): Boolean
    var
        XlfXmlBuffer: Record "XML Buffer" temporary;
        SourceLanguage, TargetLanguage : Text;
    begin
        IsPriorityTarget := false;

        if not TryLoadXlfXml(XlfXmlBuffer, XlfInStream) then
            exit(false);

        XlfXmlBuffer.SetRange(Type, XlfXmlBuffer.Type::Element);
        XlfXmlBuffer.SetRange(Path, '/xliff/file');

        if not XlfXmlBuffer.FindFirst() then
            exit(false);

        SourceLanguage := XlfXmlBuffer.GetAttributeValueAsText('source-language').Trim();
        TargetLanguage := XlfXmlBuffer.GetAttributeValueAsText('target-language').Trim();

        if (SourceLanguage = '') or (TargetLanguage = '') then
            exit(false);

        IsPriorityTarget := LowerCase(SourceLanguage) <> LowerCase(TargetLanguage);

        exit(true);
    end;

    local procedure ProcessTranslationUnits(var XlfXmlBuffer: Record "XML Buffer" temporary; AppId: Guid; LanguageCode: Code[10]; ValidateOnly: Boolean; var ProcessedCount: Integer; var TranslationUnitIds: Dictionary of [Text, Boolean]; var ErrorText: Text): Boolean
    var
        ChildXmlBuffer: Record "XML Buffer" temporary;
        TranslationEntry: Record "Translation Entry";
        TranslationUnitId: Text;
        SourceText, TargetText : Text;
        XlfContext: Text[500];
        HasSource: Boolean;
    begin
        XlfXmlBuffer.Reset();
        XlfXmlBuffer.SetRange(Type, XlfXmlBuffer.Type::Element);
        XlfXmlBuffer.SetRange(Path, '/xliff/file/body/group/trans-unit');

        if not XlfXmlBuffer.FindSet() then begin
            ErrorText := NoTranslationUnitsErr;
            exit(false);
        end;

        repeat
            TranslationUnitId := XlfXmlBuffer.GetAttributeValueAsText('id');
            if ValidateOnly then begin
                if (TranslationUnitId = '') or (StrLen(TranslationUnitId) > MaxStrLen(TranslationEntry."Translation Unit ID")) then begin
                    ErrorText := InvalidTranslationUnitIdErr;
                    exit(false);
                end;

                if TranslationUnitIds.ContainsKey(TranslationUnitId) then begin
                    ErrorText := StrSubstNo(DuplicateTranslationUnitIdErr, TranslationUnitId);
                    exit(false);
                end;
            end;

            Clear(SourceText);
            Clear(TargetText);
            Clear(XlfContext);
            HasSource := false;

            ChildXmlBuffer.Reset();
            if XlfXmlBuffer.FindChildElements(ChildXmlBuffer) then
                if ChildXmlBuffer.FindSet() then
                    repeat
                        case ChildXmlBuffer.Name of
                            'source':
                                begin
                                    SourceText := ChildXmlBuffer.GetValue();
                                    HasSource := true;
                                end;
                            'target':
                                TargetText := ChildXmlBuffer.GetValue();
                            'note':
                                if not ValidateOnly then
                                    if ChildXmlBuffer.GetAttributeValueAsText('from') = 'Xliff Generator' then
                                        AppendXlfNote(XlfContext, ChildXmlBuffer.GetValue());
                        end;
                    until ChildXmlBuffer.Next() = 0;

            if ValidateOnly then begin
                if not HasSource or (StrLen(SourceText) > MaxStrLen(TranslationEntry."Source Text")) then begin
                    ErrorText := StrSubstNo(InvalidTranslationUnitSourceTextErr, TranslationUnitId);
                    exit(false);
                end;

                if StrLen(TargetText) > MaxStrLen(TranslationEntry."Target Text") then begin
                    ErrorText := StrSubstNo(TranslationUnitTargetTextTooLongErr, TranslationUnitId);
                    exit(false);
                end;
                TranslationUnitIds.Add(TranslationUnitId, true);
            end else
                UpsertTranslationEntry(AppId, TranslationUnitId, SourceText, TargetText, XlfContext, LanguageCode, ProcessedCount);
        until XlfXmlBuffer.Next() = 0;

        exit(true);
    end;

    local procedure ValidateSourceLanguage(var XlfXmlBuffer: Record "XML Buffer" temporary; TranslationApp: Record "Translation App"; var SourceLanguageCode: Code[10]): Boolean
    var
        Language: Record Language;
        XlfLanguageCode: Text;
    begin
        Clear(SourceLanguageCode);

        XlfXmlBuffer.Reset();
        XlfXmlBuffer.SetRange(Type, XlfXmlBuffer.Type::Element);
        XlfXmlBuffer.SetRange(Path, '/xliff/file');

        if not XlfXmlBuffer.FindFirst() then
            exit(false);

        XlfLanguageCode := XlfXmlBuffer.GetAttributeValueAsText('source-language').Trim();

        if XlfLanguageCode = '' then
            exit(false);

        if StrLen(XlfLanguageCode) > MaxStrLen(Language."Translation XLF Code") then
            exit(false);

        Language.SetLoadFields(Code);
        Language.SetRange("Translation XLF Code", XlfLanguageCode);
        if not Language.FindFirst() then
            exit(false);

        SourceLanguageCode := Language.Code;

        if (TranslationApp."Source Language Code" <> '') and
           (TranslationApp."Source Language Code" <> SourceLanguageCode)
        then begin
            Clear(SourceLanguageCode);
            exit(false);
        end;

        exit(true);
    end;

    local procedure SynchronizeObsoleteRecords(AppId: Guid; LanguageCode: Code[10]; TranslationUnitIds: Dictionary of [Text, Boolean])
    var
        TranslationEntry: Record "Translation Entry";
        IsObsolete: Boolean;
    begin
        TranslationEntry.SetRange("App ID", AppId);
        TranslationEntry.SetRange("Language Code", LanguageCode);
        if not TranslationEntry.FindSet(true) then
            exit;

        repeat
            IsObsolete := not TranslationUnitIds.ContainsKey(TranslationEntry."Translation Unit ID");
            if TranslationEntry.Obsolete <> IsObsolete then begin
                TranslationEntry.Obsolete := IsObsolete;
                TranslationEntry.Modify();
            end;
        until TranslationEntry.Next() = 0;
    end;

    [TryFunction]
    local procedure TryLoadXlfXml(var XlfXmlBuffer: Record "XML Buffer" temporary; XlfInStream: InStream)
    begin
        XlfXmlBuffer.LoadFromStream(XlfInStream);
    end;

    local procedure AppendXlfNote(var XlfContext: Text[500]; Note: Text)
    begin
        Note := Note.Trim();
        if Note = '' then
            exit;

        if XlfContext = '' then
            XlfContext := CopyStr(Note, 1, MaxStrLen(XlfContext))
        else
            XlfContext := CopyStr(XlfContext + ' | ' + Note, 1, MaxStrLen(XlfContext));
    end;

    local procedure UpsertTranslationEntry(AppId: Guid; TranslationUnitId: Text; SourceText: Text; TargetText: Text; XlfContext: Text[500]; LanguageCode: Code[10]; var ProcessedCount: Integer)
    var
        TranslationEntry: Record "Translation Entry";
        SourceChanged: Boolean;
        ContextChanged: Boolean;
        ImportTarget: Boolean;
    begin
        TranslationEntry.SetRange("App ID", AppId);
        TranslationEntry.SetRange("Translation Unit ID", TranslationUnitId);
        TranslationEntry.SetRange("Language Code", LanguageCode);
        if TranslationEntry.FindFirst() then begin
            SourceChanged := TranslationEntry."Source Text" <> SourceText;
            ContextChanged := (XlfContext <> '') and (TranslationEntry."XLF Context" <> XlfContext);
            ImportTarget := (TargetText <> '') and (SourceChanged or (TranslationEntry."Target Text" = ''));
            if SourceChanged or ContextChanged or ImportTarget or TranslationEntry.Obsolete then begin
                if SourceChanged then begin
                    TranslationEntry."Source Text" := SourceText;
                    Clear(TranslationEntry."Target Text");
                    Clear(TranslationEntry."AI Suggestion");
                    Clear(TranslationEntry."AI Score");
                    TranslationEntry.Status := TranslationEntry.Status::Pending;
                end;

                if ImportTarget then
                    TranslationEntry.Validate("Target Text", TargetText);

                if ContextChanged then
                    TranslationEntry."XLF Context" := XlfContext;

                TranslationEntry.Obsolete := false;
                TranslationEntry.Modify();
            end;
        end else begin
            TranslationEntry.Init();
            TranslationEntry."App ID" := AppId;
            TranslationEntry."Translation Unit ID" := TranslationUnitId;
            TranslationEntry."Source Text" := SourceText;
            TranslationEntry."XLF Context" := XlfContext;
            TranslationEntry."Language Code" := LanguageCode;
            TranslationEntry.Status := TranslationEntry.Status::Pending;
            if TargetText <> '' then
                TranslationEntry.Validate("Target Text", TargetText);
            TranslationEntry.Obsolete := false;
            TranslationEntry."Created At" := CurrentDateTime;
            TranslationEntry.Insert(true);
        end;

        ProcessedCount += 1;
    end;

    local procedure IsXlfFile(EntryName: Text): Boolean
    begin
        if StrLen(EntryName) < 4 then
            exit(false);

        exit(LowerCase(CopyStr(EntryName, StrLen(EntryName) - 3, 4)) = '.xlf');
    end;

    [TryFunction]
    local procedure TryExtractXlfResource(var DataCompression: Codeunit "Data Compression"; EntryName: Text; var XlfTempBlob: Codeunit "Temp Blob")
    begin
        Clear(XlfTempBlob);
        DataCompression.ExtractEntry(EntryName, XlfTempBlob);
    end;

    var
        PriorityXlfAmbiguousErr: Label 'The ZIP contains multiple priority XLF files with different source-language and target-language codes; the import file is ambiguous.';
        NoValidXlfErr: Label 'The ZIP contains no valid XLF file to import.';
        SourceOnlyXlfAmbiguousErr: Label 'The ZIP contains multiple source-only XLF files with equal source-language and target-language codes; the import file is ambiguous.';
        SelectedXlfExtractionErr: Label 'Could not extract the selected XLF file.';
        TranslationAppNotFoundErr: Label 'Translation App %1 was not found.', Comment = '%1 = Translation App ID';
        XlfValidationFailedErr: Label 'XLF file %1 could not be validated.', Comment = '%1 = XLF file name';
        NoTranslationUnitsErr: Label 'The XLF file contains no translation units.';
        InvalidTranslationUnitIdErr: Label 'The XLF file contains a missing or too long translation unit ID.';
        DuplicateTranslationUnitIdErr: Label 'Translation unit ID %1 occurs more than once in the XLF file.', Comment = '%1 = translation unit ID';
        InvalidTranslationUnitSourceTextErr: Label 'Translation unit %1 has missing or too long source text.', Comment = '%1 = translation unit ID';
        TranslationUnitTargetTextTooLongErr: Label 'Translation unit %1 has too long target text.', Comment = '%1 = translation unit ID';
}
