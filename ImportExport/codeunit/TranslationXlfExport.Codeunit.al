codeunit 50006 "Translation XLF Export"
{
    Access = Internal;
    Permissions = tabledata Language = R,
                  tabledata "Translation Setup" = R,
                  tabledata "Translation App" = R,
                  tabledata "Translation Entry" = R;

    procedure ExportAppXlf(AppId: Guid)
    var
        TranslationApp: Record "Translation App";
        TranslationSetup: Record "Translation Setup";
        TranslationEntry: Record "Translation Entry";
        Language: Record Language;
        XlfTempBlob: Codeunit "Temp Blob";
        XlfDocument: XmlDocument;
        XlfDeclaration: XmlDeclaration;
        XliffElement: XmlElement;
        FileElement: XmlElement;
        BodyElement: XmlElement;
        GroupElement: XmlElement;
        TranslationUnitElement: XmlElement;
        SourceElement: XmlElement;
        TargetElement: XmlElement;
        NoteElement: XmlElement;
        XmlTextNode: XmlText;
        XlfOutStream: OutStream;
        XlfInStream: InStream;
        SourceLanguageCode, TargetLanguageCode : Text[10];
        FileName: Text;
    begin
        TranslationApp.SetLoadFields(TranslationApp."App Name", TranslationApp."Source Language Code");
        if not TranslationApp.Get(AppId) then
            Error(TranslationAppNotFoundErr);

        if TranslationApp."Source Language Code" = '' then
            Error(SourceLanguageMissingErr, TranslationApp."App Name");

        Language.SetLoadFields(Language."Translation XLF Code");
        if not Language.Get(TranslationApp."Source Language Code") then
            Error(SourceLanguageNotConfiguredErr, TranslationApp."App Name");
        SourceLanguageCode := FormatXlfLanguageCode(Language."Translation XLF Code");
        if SourceLanguageCode = '' then
            Error(SourceXlfCodeMissingErr, TranslationApp."App Name");

        TranslationSetup.SetLoadFields(TranslationSetup."Default Language");
        if not TranslationSetup.GetSetup() then
            Error(TargetLanguageSetupErr);
        if TranslationSetup."Default Language" = '' then
            Error(InvalidTargetLanguageErr);

        if not Language.Get(TranslationSetup."Default Language") then
            Error(TargetLanguageNotConfiguredErr);
        TargetLanguageCode := FormatXlfLanguageCode(Language."Translation XLF Code");
        if TargetLanguageCode = '' then
            Error(TargetXlfCodeMissingErr, TranslationSetup."Default Language");

        TranslationEntry.SetLoadFields(TranslationEntry."Translation Unit ID", TranslationEntry."Source Text", TranslationEntry."Target Text", TranslationEntry."XLF Context");
        TranslationEntry.SetCurrentKey("App ID", "Language Code", Obsolete, "Target Text");
        TranslationEntry.SetRange("App ID", AppId);
        TranslationEntry.SetRange("Language Code", TranslationSetup."Default Language");
        TranslationEntry.SetRange(Obsolete, false);
        if not TranslationEntry.FindSet() then begin
            Message(NoTranslationEntriesMsg);
            exit;
        end;

        XlfDocument := XmlDocument.Create();
        XlfDeclaration := XmlDeclaration.Create('1.0', 'UTF-8', 'yes');
        XlfDocument.SetDeclaration(XlfDeclaration);

        XliffElement := XmlElement.Create('xliff', XliffNamespace);
        XliffElement.SetAttribute('version', '1.2');

        FileElement := XmlElement.Create('file', XliffNamespace);
        FileElement.SetAttribute('datatype', 'xml');
        FileElement.SetAttribute('source-language', SourceLanguageCode);
        FileElement.SetAttribute('target-language', TargetLanguageCode);
        FileElement.SetAttribute('original', TranslationApp."App Name");

        BodyElement := XmlElement.Create('body', XliffNamespace);
        GroupElement := XmlElement.Create('group', XliffNamespace);
        GroupElement.SetAttribute('id', 'body');

        repeat
            TranslationUnitElement := XmlElement.Create('trans-unit', XliffNamespace);
            TranslationUnitElement.SetAttribute('id', TranslationEntry."Translation Unit ID");
            TranslationUnitElement.SetAttribute('size-unit', 'char');
            TranslationUnitElement.SetAttribute('translate', 'yes');
            TranslationUnitElement.SetAttribute('space', XmlNamespace, 'preserve');

            SourceElement := XmlElement.Create('source', XliffNamespace);
            XmlTextNode := XmlText.Create(TranslationEntry."Source Text");
            SourceElement.Add(XmlTextNode);
            TargetElement := XmlElement.Create('target', XliffNamespace);
            XmlTextNode := XmlText.Create(TranslationEntry."Target Text");
            TargetElement.Add(XmlTextNode);
            TranslationUnitElement.Add(SourceElement);
            TranslationUnitElement.Add(TargetElement);

            if TranslationEntry."XLF Context" <> '' then begin
                NoteElement := XmlElement.Create('note', XliffNamespace);
                NoteElement.SetAttribute('from', 'Xliff Generator');
                NoteElement.SetAttribute('annotates', 'general');
                NoteElement.SetAttribute('priority', '3');
                XmlTextNode := XmlText.Create(TranslationEntry."XLF Context");
                NoteElement.Add(XmlTextNode);
                TranslationUnitElement.Add(NoteElement);
            end;

            GroupElement.Add(TranslationUnitElement);
        until TranslationEntry.Next() = 0;

        BodyElement.Add(GroupElement);
        FileElement.Add(BodyElement);
        XliffElement.Add(FileElement);
        XlfDocument.Add(XliffElement);

        XlfTempBlob.CreateOutStream(XlfOutStream, TextEncoding::UTF8);
        XlfDocument.WriteTo(XlfOutStream);
        XlfTempBlob.CreateInStream(XlfInStream);
        FileName := StrSubstNo('%1.%2.xlf', DelChr(TranslationApp."App Name", '=', '.\/:*?"<>|'), TargetLanguageCode);
        DownloadFromStream(XlfInStream, '', '', 'XLF files (*.xlf)|*.xlf', FileName);
    end;

    local procedure FormatXlfLanguageCode(XlfLanguageCode: Code[10]): Text[10]
    var
        HyphenPosition: Integer;
    begin
        HyphenPosition := StrPos(XlfLanguageCode, '-');
        if HyphenPosition = 0 then
            exit(XlfLanguageCode);

        exit(LowerCase(CopyStr(XlfLanguageCode, 1, HyphenPosition - 1)) + CopyStr(XlfLanguageCode, HyphenPosition));
    end;

    var
        XliffNamespace: Label 'urn:oasis:names:tc:xliff:document:1.2';
        XmlNamespace: Label 'http://www.w3.org/XML/1998/namespace';
        TranslationAppNotFoundErr: Label 'The Translation App was not found.';
        SourceLanguageMissingErr: Label 'The source language has not been set for Translation App %1.', Comment = '%1 = Translation App name';
        SourceLanguageNotConfiguredErr: Label 'The source language for Translation App %1 is not configured.', Comment = '%1 = Translation App name';
        SourceXlfCodeMissingErr: Label 'The XLF language code is not configured for the source language of Translation App %1.', Comment = '%1 = Translation App name';
        TargetLanguageSetupErr: Label 'Set up the target language in Translation Setup before exporting XLF files.';
        InvalidTargetLanguageErr: Label 'Select a valid target language in Translation Setup before exporting XLF files.';
        TargetLanguageNotConfiguredErr: Label 'The target language selected in Translation Setup is not configured.';
        TargetXlfCodeMissingErr: Label 'The XLF language code is not configured for target language %1.', Comment = '%1 = target language code';
        NoTranslationEntriesMsg: Label 'There are no translation entries to export for this app and target language.';
}
