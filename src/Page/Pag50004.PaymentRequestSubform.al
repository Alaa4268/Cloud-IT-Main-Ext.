namespace Alumco.Alumco;
using System.Security.User;

page 50004 "Payment Request Subform"
{
    PageType = ListPart;
    Caption = 'Payment Request Lines';
    SourceTable = "Payment Request Line";
    AutoSplitKey = true;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {

                field("Payment Type"; Rec."Payment Type")
                {
                    ApplicationArea = All;

                    trigger OnValidate()
                    begin
                        ValidateUniquePaymentType();
                    end;
                }
                field("Account Type"; Rec."Account Type")
                {
                    ApplicationArea = All;
                }
                field("Account No."; Rec."Account No.") { ApplicationArea = All; }
                field("Account Description"; Rec."Account Description") { ApplicationArea = All; }
                field(currency; Rec."Currency Code") { ApplicationArea = All; }
                field(Amount; Rec.Amount)
                {
                    ApplicationArea = All;
                    Editable = PaymentisEditable;
                    trigger OnValidate()
                    var
                        AdvPayheader: Record "Payment Request Header";
                    begin
                        Clear(AdvPayheader);
                        if (AdvPayheader.Get(Rec."Document No.")) and (AdvPayheader."Unposted Applied Amount" <> 0) then
                            Error('You can''t manually change the amount, Please navigate to the "Apply Payments" page and edit the "Amount to apply" field.');
                    end;
                }
                field("Amount (LCY)"; Rec."Amount (LCY)") { ApplicationArea = All; }
                field("Shortcut Dimension 1 Code"; Rec."Shortcut Dimension 1 Code") { }
                field("Shortcut Dimension 2 Code"; Rec."Shortcut Dimension 2 Code") { }
            }
            group("Total")
            {
                field("Total Amount (LCY)"; TotalPaymentLines."Amount (LCY)") { ApplicationArea = all; Editable = FALSE; }
            }
        }


    }


    actions
    {
        area(Processing)
        {

            action("Apply Payments")
            {
                ApplicationArea = All;
                Image = Payment;
                trigger OnAction()
                var
                    ApplyPOPaymentsCard: page "PO Payments Application Card";
                    POPaymentsRec: Record "PO Payments";
                    AdvpayLine: Record "Payment Request Line";
                    AdvpayHeader: Record "Payment Request Header";
                    AdvPaymentCard: Page "Payment Request Card";
                begin
                    // Raise an error if vendor no is empty or if the user already applied entries
                    // "if" condition because if the lines are empty , document no is empty.
                    if AdvpayHeader.Get(Rec."Document No.") then begin

                        AdvpayHeader.TestField("Vendor No.");

                        if AdvpayHeader."Applied Amount" <> 0 then
                            error('You can''t apply payments because you''re already applying entries');
                    end;

                    // Update payment No and applied amount in the application page before opening it
                    ApplyPOPaymentsCard.SetPaymentNoAndAppliedAmount(AdvpayHeader."No.", AdvpayHeader."Unposted Applied Amount");

                    // if payment request is posted show only the related PO payment lines and make the page uneditable
                    if AdvpayHeader.Posted then begin
                        clear(POPaymentsRec);
                        POPaymentsRec.SetFilter("Posted Payment Doc No.", '=%1', AdvpayHeader."No.");
                        POPaymentsRec.SetFilter("Vendor No.", AdvpayHeader."Vendor No.");
                        ApplyPOPaymentsCard.Editable := false;
                    end
                    else begin
                        clear(POPaymentsRec);
                        // Payment line either not linked to a payment request or linked to the curr one.
                        POPaymentsRec.SetFilter("Payment No.", '%1|%2', '', AdvpayHeader."No.");
                        POPaymentsRec.SetFilter("Vendor No.", AdvpayHeader."Vendor No.");
                        if Rec."Payment Type" <> '' then
                            POPaymentsRec.SetFilter("Payment Type", Rec."Payment Type");
                        POPaymentsRec.SetFilter("Document No.", '=%1', AdvpayHeader."Purch. Order No.");
                    end;
                    // Done filtering

                    // if not POPaymentsRec.FindSet() then  
                    ApplyPOPaymentsCard.SetTableView(POPaymentsRec);
                    ApplyPOPaymentsCard.RunModal();
                    CurrPage.Update(true);
                end;
            }

        }
    }

    trigger OnAfterGetCurrRecord()
    begin
        TotalPaymentLines.SETRANGE("Document No.", Rec."Document No.");
        if TotalPaymentLines.FindSet() then
            TotalPaymentLines.CALCSUMS("Amount (LCY)");
    end;

    // prevent manual delete
    trigger OnDeleteRecord(): Boolean
    var
        AdvPayHeadRec: Record "Payment Request Header";
    begin
        Clear(AdvPayHeadRec);
        if AdvPayHeadRec.Get(Rec."Document No.") then begin
            if AdvPayHeadRec."Unposted Applied Amount" <> 0 then
                Error('You cannot delete a record. If you''re intending to change the payment terms, Please update the amount to apply inside the "Apply PO Payments" Page. ');

        end;
    end;


    local procedure ValidateUniquePaymentType()
    var
        AdvPayLine: Record "Payment Request Line";
    begin
        // Alaa 25/3/2025
        // validate unique payment type
        Clear(AdvPayLine);
        AdvPayLine.SetFilter("Document No.", '=%1', Rec."Document No.");
        AdvPayLine.SetFilter("Payment Type", Rec."Payment Type");
        if AdvPayLine.FindFirst() then
            Error('Another record already have this payment type!');
    end;

    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    begin
        AdvPayHeader.Get(Rec."Document No.");
        AdvPayHeader.TestField("Purch. Order No.", '');
    end;

    var

        TotalPaymentLines: Record "Payment Request Line";
        UserSetupRec: Record "User Setup";
        PaymentisEditable: Boolean;
        AdvPayHeader: Record "Payment Request Header";

}
