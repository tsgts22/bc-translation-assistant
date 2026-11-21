codeunit 50011 "Translation OpenAI Provider" implements "Translation AI Provider"
{
    Access = Internal;

    procedure HasApiKey(): Boolean
    var
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        ApiKey: SecretText;
    begin
        ApiKey := TranslationAIMgt.GetProviderApiKey(Enum::"Translation AI Provider Type"::OpenAI);
        exit(not ApiKey.IsEmpty());
    end;

    [NonDebuggable]
    procedure TranslateBatch(SourceLanguage: Text; TargetLanguage: Text; ApplicationName: Text; PublisherName: Text; Entries: JsonArray; var Results: JsonObject; var ErrorText: Text; var RequestAttempted: Boolean): Boolean
    var
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        Envelope: JsonObject;
        Payload: Text;
        ResponseText: Text;
        StructuredText: Text;
        StatusCode: Integer;
        ProviderType: Enum "Translation AI Provider Type";
    begin
        Clear(Results);
        Clear(ErrorText);
        Clear(RequestAttempted);

        ProviderType := ProviderType::OpenAI;
        Payload := BuildPayload(SourceLanguage, TargetLanguage, ApplicationName, PublisherName, Entries);
        if not TranslationAIMgt.TryPostJson(ProviderType, EndpointLbl, 'Authorization', 'Bearer %1', Payload, 30000, StatusCode, ResponseText, RequestAttempted, ErrorText) then
            exit(false);

        if (StatusCode < 200) or (StatusCode > 299) then begin
            case StatusCode of
                401, 403:
                    ErrorText += ' ' + AuthenticationErr;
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
        OutputFormat: JsonObject;
        TextConfig: JsonObject;
        RequestBody: JsonObject;
        Payload: Text;
    begin
        OutputFormat.Add('type', 'json_schema');
        OutputFormat.Add('name', 'translation_results');
        OutputFormat.Add('strict', true);
        OutputFormat.Add('schema', TranslationAIMgt.BuildResultSchema());
        TextConfig.Add('format', OutputFormat);

        RequestBody.Add('model', ModelLbl);
        RequestBody.Add('instructions', TranslationAIMgt.GetTranslationInstructions());
        RequestBody.Add('input', TranslationAIMgt.BuildBatchInput(SourceLanguage, TargetLanguage, ApplicationName, PublisherName, Entries));
        RequestBody.Add('text', TextConfig);
        RequestBody.Add('store', false);
        RequestBody.Add('max_output_tokens', 12000);
        RequestBody.WriteTo(Payload);
        exit(Payload);
    end;

    local procedure ReadOutputText(Envelope: JsonObject; var StructuredText: Text; var ErrorText: Text): Boolean
    var
        TranslationAIMgt: Codeunit "Translation AI Mgt.";
        Output: JsonArray;
        Item: JsonToken;
        ItemObject: JsonObject;
        Content: JsonArray;
        Part: JsonToken;
        PartObject: JsonObject;
        OutputStatus: Text;
        OutputType: Text;
        ContentType: Text;
        PartText: Text;
    begin
        ErrorText := InvalidResponseErr;

        if not TranslationAIMgt.ReadString(Envelope, 'status', OutputStatus) then
            exit(false);

        if OutputStatus = 'incomplete' then begin
            ErrorText := IncompleteResponseErr;
            exit(false);
        end;

        if OutputStatus <> 'completed' then
            exit(false);

        if not TranslationAIMgt.ReadArray(Envelope, 'output', Output) then
            exit(false);

        foreach Item in Output do begin
            if not Item.IsObject() then
                exit(false);

            ItemObject := Item.AsObject();
            if not TranslationAIMgt.ReadString(ItemObject, 'type', OutputType) then
                exit(false);

            if OutputType = 'message' then begin
                if not TranslationAIMgt.ReadArray(ItemObject, 'content', Content) then
                    exit(false);

                foreach Part in Content do begin
                    if not Part.IsObject() then
                        exit(false);

                    PartObject := Part.AsObject();
                    if not TranslationAIMgt.ReadString(PartObject, 'type', ContentType) then
                        exit(false);

                    case ContentType of
                        'refusal':
                            begin
                                ErrorText := RefusalErr;
                                exit(false);
                            end;
                        'output_text':
                            begin
                                if not TranslationAIMgt.ReadString(PartObject, 'text', PartText) then
                                    exit(false);
                                StructuredText += PartText;
                            end;
                    end;
                end;
            end;
        end;

        if StructuredText = '' then
            exit(false);

        Clear(ErrorText);
        exit(true);
    end;

    var
        EndpointLbl: Label 'https://api.openai.com/v1/responses', Locked = true;
        ModelLbl: Label 'gpt-5.4-mini', Locked = true;
        AuthenticationErr: Label 'Check the API key and model access.';
        RateLimitErr: Label 'The rate limit or usage quota was reached.';
        ResponseBodyLbl: Label 'response body';
        StructuredOutputLbl: Label 'structured output';
        ResponseStructureErr: Label 'OpenAI HTTP %1 (response structure): %2', Comment = '%1 = HTTP status code, %2 = response error';
        InvalidResponseErr: Label 'The JSON did not match the expected OpenAI response structure.';
        IncompleteResponseErr: Label 'OpenAI returned an incomplete translation response.';
        RefusalErr: Label 'OpenAI refused to process the translation batch.';
}
