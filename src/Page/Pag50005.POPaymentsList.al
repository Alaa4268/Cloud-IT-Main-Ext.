namespace Alumco.Alumco;

page 50005 "PO Payments List"
{
    ApplicationArea = All;
    Caption = 'Purchase Order Payments List';
    PageType = List;
    SourceTable = "PO Payments";
    UsageCategory = Lists;
    // Editable=false;
    layout
    {
        area(Content)
        {
            repeater(General)
            {
                field("Document No."; Rec."Document No.")
                {
                    ToolTip = 'Specifies the value of the Document No. field.', Comment = '%';
                }
                field("Payment Type"; Rec."Payment Type")
                {
                    ToolTip = 'Specifies the value of the Payment Type field.', Comment = '%';
                }

                field("Vendor No."; Rec."Vendor No.") { ApplicationArea = All; }
                field("Vendor Name"; Rec."Vendor Name") { ApplicationArea = All; }
                field(Percentage; Rec.Percentage)
                {
                    ToolTip = 'Specifies the value of the Percentage field.', Comment = '%';
                }
                field("Payment Term"; Rec."Payment Term")
                {
                    ToolTip = 'Specifies the value of the Payment Term field.', Comment = '%';
                }
                field("Due Date"; Rec."Due Date")
                {
                    ToolTip = 'Specifies the value of the Due Date field.', Comment = '%';
                }
                field(Description; Rec.Description)
                {
                    ToolTip = 'Specifies the value of the Description field.', Comment = '%';
                }
                field("Curr. Code"; Rec."Curr. Code")
                {
                    ToolTip = 'Specifies the value of the Curr. Code field.', Comment = '%';
                }
                field(Amount; Rec.Amount)
                {
                    ToolTip = 'Specifies the value of the Amount field.', Comment = '%';
                }
                field("Amount (LCY)"; Rec."Amount (LCY)") { }
                field(Remaining; Rec.Remaining) { }

                field("Max Available Amount"; Rec."Max Available Amount") { }
                field("Amount To Apply"; Rec."Amount To Apply") { }
                field("Amount to Apply (LCY)"; Rec."Amount to Apply (LCY)") { }
                field("Payment No."; Rec."Payment No.")
                {
                    ToolTip = 'Specifies the value of the Payment No. field.', Comment = '%';

                    trigger OnDrillDown()
                    var
                        PayReqCard: Page "Payment Request Card";
                        PayReq: Record "Payment Request Header";
                    begin
                        clear(PayReq);
                        if PayReq.Get(Rec."Payment No.") then begin
                            PayReqCard.SetRecord(PayReq);
                            PayReqCard.Run();
                        end;

                    end;
                }
                field("Payment Posting Date"; Rec."Payment Posting Date")
                {
                    ToolTip = 'Specifies the value of the Payment Posting Date field.', Comment = '%';
                }
                field("Posted Doc No."; Rec."Posted Doc No.")
                {
                    ToolTip = 'Specifies the value of the Posted Doc No. field.', Comment = '%';
                }

                field("Posted Payment Doc No."; Rec."Posted Payment Doc No.") { }

                field(Paid; Rec.Paid) { }
                field("Partially Paid"; Rec."Partially Paid") { }
                field("Original Payment"; Rec."Original Payment") { }
                field(Reversed; Rec.Reversed) { }
            }
        }
    }

    actions
    {
        area(Reporting)
        {
            action("Request Payment")
            {
                ApplicationArea = All;
                Image = Payment;
                // RunObject = report "Request For Payment";

                trigger OnAction()
                var
                    POPayments: Record "PO Payments";
                begin
                    Clear(POPayments);
                    if POPayments.Get(Rec."Line No.", Rec."Document Type", Rec."Document No.") then begin
                        CurrPage.SetSelectionFilter(POPayments);
                        Report.Run(Report::"Request For Payment", true, false, POPayments);
                    end;

                end;
            }
        }
    }
}
