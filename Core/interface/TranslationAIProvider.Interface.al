interface "Translation AI Provider"
{
    procedure HasApiKey(): Boolean

    procedure TranslateBatch(SourceLanguage: Text; TargetLanguage: Text; ApplicationName: Text; PublisherName: Text; Entries: JsonArray; var Results: JsonObject; var ErrorText: Text; var RequestAttempted: Boolean): Boolean
}
