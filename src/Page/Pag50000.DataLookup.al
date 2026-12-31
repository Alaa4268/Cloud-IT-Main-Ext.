namespace Alumco.Alumco;

page 50000 "Data Lookup"
{
    ApplicationArea = All;
    Caption = 'Data Lookup';
    PageType = List;
    SourceTable = "Lookup Data";
    UsageCategory = Administration;
    
    layout
    {
        area(Content)
        {
            repeater(Info)
            {
                field(Type; Rec.Type)
                {
                    Visible = false;
                }
                field(Code; Rec.Code)
                {
                    ApplicationArea = All;
                }

                field(Description; Rec.Description)
                {
                    ApplicationArea = All;
                }

                field("Is Delivery Payment"; Rec."Is Delivery Payment")
                {
                    ApplicationArea = All;

                }
            }
        }
    }
}
