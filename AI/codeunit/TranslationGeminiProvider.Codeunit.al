codeunit 50012 "Translation Gemini Provider" implements "Translation AI Provider"
{
    Access = Internal;

    procedure HasApiKey(): Boolean
    var
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        ApiKey: SecretText;
    begin
        ApiKey := TranslationAIMgt.GetProviderApiKey(Enum::"Translation AI Provider Type"::Gemini);
        exit(not ApiKey.IsEmpty());
    end;

    [NonDebuggable]
    procedure TranslateBatch(SourceLanguage: Text; TargetLanguage: Text; ApplicationName: Text; PublisherName: Text; Entries: JsonArray; var Results: JsonObject; var ErrorText: Text; var RequestAttempted: Boolean): Boolean
    var
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        ProviderType: Enum "Translation AI Provider Type";
        Envelope: JsonObject;
        Payload: Text;
        ResponseText: Text;
        StructuredText: Text;
        StatusCode: Integer;
    begin
        Clear(Results);
        Clear(ErrorText);
        Clear(RequestAttempted);

        ProviderType := ProviderType::Gemini;
        Payload := BuildPayload(SourceLanguage, TargetLanguage, ApplicationName, PublisherName, Entries);
        if not TranslationAIMgt.TryPostJson(ProviderType, StrSubstNo(EndpointLbl, ModelLbl), 'x-goog-api-key', '%1', Payload, 90000, StatusCode, ResponseText, RequestAttempted, ErrorText) then
            exit(false);

        if (StatusCode < 200) or (StatusCode > 299) then begin
            case StatusCode of
                400:
                    if IsApiKeyError(ResponseText) then
                        ErrorText += ' ' + AuthenticationErr;
                401, 403:
                    ErrorText += ' ' + AuthenticationErr;
                402:
                    ErrorText += ' ' + BillingErr;
                429:
                    ErrorText += ' ' + RateLimitErr;
            end;
            exit(false);
        end;

        if not TranslationAIMgt.TryReadProviderJson(ProviderType, StatusCode, ResponseBodyLbl, ResponseText, Envelope, ErrorText) then
            exit(false);

        if not ReadOutputText(Envelope, StructuredText, ErrorText) then begin
            ErrorText := StrSubstNo(ResponseStructureErr, StatusCode, ErrorText);
            exit(false);
        end;

        exit(TranslationAIMgt.TryReadProviderJson(ProviderType, StatusCode, StructuredOutputLbl, StructuredText, Results, ErrorText));
    end;

    local procedure BuildPayload(SourceLanguage: Text; TargetLanguage: Text; ApplicationName: Text; PublisherName: Text; Entries: JsonArray): Text
    var
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        Contents: JsonArray;
        GenerationConfig: JsonObject;
        RequestBody: JsonObject;
        Payload: Text;
    begin
        Contents.Add(BuildTextContent(TranslationAIMgt.BuildBatchInput(SourceLanguage, TargetLanguage, ApplicationName, PublisherName, Entries)));
        GenerationConfig.Add('candidateCount', 1);
        GenerationConfig.Add('maxOutputTokens', 24000);
        GenerationConfig.Add('responseMimeType', 'application/json');
        GenerationConfig.Add('responseJsonSchema', TranslationAIMgt.BuildResultSchema());
        RequestBody.Add('systemInstruction', BuildTextContent(TranslationAIMgt.GetTranslationInstructions() + ' ' + ContextInstructionsLbl));
        RequestBody.Add('contents', Contents);
        RequestBody.Add('generationConfig', GenerationConfig);
        RequestBody.WriteTo(Payload);
        exit(Payload);
    end;

    local procedure BuildTextContent(Value: Text): JsonObject
    var
        Content: JsonObject;
        Part: JsonObject;
        Parts: JsonArray;
    begin
        Part.Add('text', Value);
        Parts.Add(Part);
        Content.Add('parts', Parts);
        exit(Content);
    end;

    local procedure ReadOutputText(Envelope: JsonObject; var StructuredText: Text; var ErrorText: Text): Boolean
    var
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        PromptFeedback: JsonObject;
        Candidate: JsonObject;
        Content: JsonObject;
        Part: JsonObject;
        Candidates: JsonArray;
        Parts: JsonArray;
        Token: JsonToken;
        Reason: Text;
        Thought: Text;
        PartText: Text;
    begin
        ErrorText := InvalidResponseErr;

        if Envelope.Get('promptFeedback', Token) then begin
            if not Token.IsObject() then
                exit(false);

            PromptFeedback := Token.AsObject();
            if PromptFeedback.Contains('blockReason') then begin
                if not TranslationAIMgt.ReadString(PromptFeedback, 'blockReason', Reason) or (Reason = '') then
                    exit(false);
                if Reason <> 'BLOCK_REASON_UNSPECIFIED' then begin
                    ErrorText := BlockedResponseErr;
                    exit(false);
                end;
            end;
        end;

        if not TranslationAIMgt.ReadArray(Envelope, 'candidates', Candidates) then
            exit(false);

        if Candidates.Count() <> 1 then
            exit(false);

        if not Candidates.Get(0, Token) or not Token.IsObject() then
            exit(false);

        Candidate := Token.AsObject();

        if not TranslationAIMgt.ReadString(Candidate, 'finishReason', Reason) then begin
            ErrorText := IncompleteResponseErr;
            exit(false);
        end;

        if Reason <> 'STOP' then begin
            case Reason of
                'SAFETY', 'RECITATION', 'BLOCKLIST', 'PROHIBITED_CONTENT', 'SPII', 'IMAGE_SAFETY', 'IMAGE_PROHIBITED_CONTENT', 'IMAGE_RECITATION', 'ESCALATION', 'PUP_LIMITED_DISABLED':
                    ErrorText := BlockedResponseErr;
                'MALFORMED_RESPONSE', 'MALFORMED_FUNCTION_CALL', 'UNEXPECTED_TOOL_CALL':
                    ErrorText := InvalidResponseErr;
                else
                    ErrorText := IncompleteResponseErr;
            end;
            exit(false);
        end;

        if not Candidate.Get('content', Token) or not Token.IsObject() then
            exit(false);

        Content := Token.AsObject();
        if not TranslationAIMgt.ReadArray(Content, 'parts', Parts) then
            exit(false);

        foreach Token in Parts do begin
            if not Token.IsObject() then
                exit(false);

            Part := Token.AsObject();
            Thought := 'false';
            if Part.Contains('thought') then begin
                if not TranslationAIMgt.ReadScalar(Part, 'thought', Thought) then
                    exit(false);
                if not (Thought in ['true', 'false']) then
                    exit(false);
            end;

            if Thought = 'false' then begin
                if not TranslationAIMgt.ReadString(Part, 'text', PartText) then
                    exit(false);
                StructuredText += PartText;
            end;
        end;

        if StructuredText = '' then
            exit(false);

        Clear(ErrorText);
        exit(true);
    end;

    [NonDebuggable]
    local procedure IsApiKeyError(ResponseText: Text): Boolean
    var
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        Envelope: JsonObject;
        Details: JsonArray;
        ErrorToken: JsonToken;
        Detail: JsonToken;
        Reason: Text;
    begin
        if not TranslationAIMgt.ReadJsonObject(ResponseText, Envelope) then
            exit(false);

        if not Envelope.Get('error', ErrorToken) or not ErrorToken.IsObject() then
            exit(false);

        if not TranslationAIMgt.ReadArray(ErrorToken.AsObject(), 'details', Details) then
            exit(false);

        foreach Detail in Details do
            if Detail.IsObject() then
                if TranslationAIMgt.ReadString(Detail.AsObject(), 'reason', Reason) then
                    if CopyStr(Reason, 1, 8) = 'API_KEY_' then
                        exit(true);
        exit(false);
    end;

    var
        EndpointLbl: Label 'https://generativelanguage.googleapis.com/v1beta/models/%1:generateContent', Locked = true, Comment = '%1 = Gemini model ID';
        ModelLbl: Label 'gemini-3.5-flash-lite', Locked = true;
        ContextInstructionsLbl: Label 'Translate only each entry''s sourceText into targetLanguage. Use only that entry''s context to clarify it; do not translate or return context, application, publisher, or other metadata. Never invent missing source information.', Locked = true;
        AuthenticationErr: Label 'Check the API key and model access.';
        BillingErr: Label 'Check billing and available credits.';
        RateLimitErr: Label 'The rate limit or usage quota was reached.';
        ResponseBodyLbl: Label 'response body';
        StructuredOutputLbl: Label 'structured output';
        ResponseStructureErr: Label 'Gemini HTTP %1 (response structure): %2', Comment = '%1 = HTTP status code, %2 = response error';
        InvalidResponseErr: Label 'The JSON did not match the expected Gemini response structure.';
        IncompleteResponseErr: Label 'Gemini did not complete the translation response.';
        BlockedResponseErr: Label 'Gemini blocked the translation request or response.';
}
