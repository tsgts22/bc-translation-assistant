page 50004 "Translation App FactBox"
{
    Caption = 'Translation Statistics';
    PageType = CardPart;
    SourceTable = "Translation App";
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            group(Statistics)
            {
                Caption = 'Translation Statistics';

                field("Total Strings"; Rec."Total Strings")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the total number of strings in the application.';
                }
                field("Translated Strings"; Rec."Translated Strings")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of translated strings in the application.';
                }
                field("Coverage %"; Rec."Coverage %")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the translation coverage percentage of the application.';
                }
            }
        }
    }

    procedure RefreshStatistics(AppId: Guid)
    begin
        if Rec.Get(AppId) then
            CurrPage.Update(false);
    end;
}