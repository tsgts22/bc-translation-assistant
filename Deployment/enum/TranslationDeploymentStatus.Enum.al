enum 50004 "Translation Deployment Status"
{
    Access = Internal;

    value(0; Unknown)
    {
        Caption = 'Unknown';
    }
    value(1; InProgress)
    {
        Caption = 'In Progress';
    }
    value(2; Failed)
    {
        Caption = 'Failed';
    }
    value(3; Completed)
    {
        Caption = 'Completed';
    }
    value(4; NotFound)
    {
        Caption = 'Not Found';
    }
}
