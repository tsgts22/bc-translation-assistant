enum 50005 "Translation AI Provider Type" implements "Translation AI Provider"
{
    value(0; OpenAI)
    {
        Caption = 'OpenAI';
        Implementation = "Translation AI Provider" = "Translation OpenAI Provider";
    }
    value(1; Gemini)
    {
        Caption = 'Gemini';
        Implementation = "Translation AI Provider" = "Translation Gemini Provider";
    }
}
