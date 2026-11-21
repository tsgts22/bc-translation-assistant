pageextension 50000 Languages extends Languages
{
    layout
    {
        addafter(Name)
        {
            field("Translation XLF Code"; Rec."Translation XLF Code")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies the language code used in XLF translation files.';
            }
        }
    }
}
