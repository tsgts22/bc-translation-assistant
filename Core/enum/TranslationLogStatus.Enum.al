enum 50001 "Translation Log Status"
{
    Access = Internal;

    value(0; Pending)
    {
        Caption = 'Pending';
    }
    value(1; Running)
    {
        Caption = 'Running';
    }
    value(2; Completed)
    {
        Caption = 'Completed';
    }
    value(3; "Needs Review")
    {
        Caption = 'Needs Review';
    }
    value(4; Failed)
    {
        Caption = 'Failed';
    }
}
