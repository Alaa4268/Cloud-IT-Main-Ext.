namespace Alumco.Alumco;

query 50000 "PO Payments Sum By Amount "
{
    Caption = 'PO Payments Sum By Amount ';
    QueryType = Normal;
    
   elements
    {
        dataitem(POPayments; "PO Payments")
        {
    
            column(Payment_No_; "Payment No.")
            {

            }
            column(Payment_Type; "Payment Type")
            {

            }

            column(Amount_To_Apply; "Amount To Apply")
            {
                Method = Sum;
            }

            column(Vendor_No_; "Vendor No.") { }
            column(Curr__Code;"Curr. Code"){}

        }
    }
    
    trigger OnBeforeOpen()
    begin
    
    end;
}
