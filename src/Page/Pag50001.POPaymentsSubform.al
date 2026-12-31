namespace Alumco.Alumco;
using Microsoft.Purchases.Document;

page 50001 "PO Payments Subform"
{
    ApplicationArea = All;
    Caption = 'PO Payments Subform';
    PageType = ListPart;
    SourceTable = "PO Payments";

    layout
    {
        area(Content)
        {
            repeater(General)
            {
                field("Payment Type"; Rec."Payment Type")
                {
                    ToolTip = 'Specifies the value of the Payment Type field.', Comment = '%';

                    trigger OnValidate()
                    var
                    begin
                        ValidateUniquePaymentType(Rec."Payment Type");
                    end;
                }
                field(Percentage; Rec.Percentage)
                {
                    ToolTip = 'Specifies the value of the Percentage field.', Comment = '%';
                    trigger OnValidate()
                    var
                        POPaymentsRec: Record "PO Payments";
                        POLine: Record "Purchase Line";
                        percSum: Decimal;
                        POLineTotalAmount: Decimal;
                    begin
                        // fill amount by percentage
                        UpdateLineAmount();
                        POPaymentsRec.SetFilter("Document Type", '=%1', Rec."Document Type");
                        POPaymentsRec.SetFilter("Document No.", '=%1', Rec."Document No.");
                        POPaymentsRec.SetFilter("Original Payment", '=%1', true);
                        POPaymentsRec.SetFilter("Line No.", '<>%1', Rec."Line No.");
                        if POPaymentsRec.FindSet() then begin
                            POPaymentsRec.CalcSums(Percentage);
                            percSum := POPaymentsRec.Percentage + Rec.Percentage;
                        end
                        else
                            percSum := Rec.Percentage;
                        if percSum < 100 then
                            // Insert new record with the remaining percentage
                            InsertNewPOPLine(percSum)
                        else if percSum > 100 then
                            Error('Percentage Sum cannot exceed 100%');
                    end;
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

                    trigger OnValidate()
                    var
                    begin
                        CurrPage.Update(true);
                    end;
                }
                field("Amount (LCY)";Rec."Amount (LCY)"){}
            }
        }
    }






    trigger OnInsertRecord(BelowxRec: Boolean): Boolean
    var
        CodEvents: Codeunit "PO Payments Codeunit";
        PurchaseHeaderRec: Record "Purchase Header";
        POPaymentLinesRec: Record "PO Payments";
    begin
        ValidateUniquePaymentType(Rec."Payment Type");

        CLear(POPaymentLinesRec);
        POPaymentLinesRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPaymentLinesRec.SetFilter("Document No.", Rec."Document No.");
        POPaymentLinesRec.SetFilter("Original Payment",'=%1',true);
        POPaymentLinesRec.CalcSums(Percentage);
        if POPaymentLinesRec.Percentage = 100 then
            Error('Cannot add more lines, the percentage sum is 100%');

        // fill percentage=100 and amount if this is the first line that's inserted
        Rec."Line No." := CodEvents.GetLastNo(Rec);
        if Rec."Line No." = 10000 then begin
            Rec.Validate(Percentage, 100);
            UpdateLineAmount();
        end;
        // fill vendor no in the payment term
        if Rec."Document No." <> '' then begin
            if PurchaseHeaderRec.Get(Rec."Document Type", Rec."Document No.") then begin
                Rec."Vendor No." := PurchaseHeaderRec."Buy-from Vendor No.";
            end;
        end;

        Rec.Validate("Original Payment", true);
    end;


    trigger OnDeleteRecord(): Boolean
    var
        AdvPayHeadRec: Record "Payment Request Header";
    begin
        if (Rec."Payment No." <> '') and (Rec."Amount To Apply" <> 0) then begin
            Clear(AdvPayHeadRec);
            if AdvPayHeadRec.Get(Rec."Payment No.") then begin
                AdvPayHeadRec.Validate("Unposted Applied Amount", 0);
                AdvPayHeadRec.Modify(true);
            end;
        end;
    end;


    trigger OnOpenPage()
    begin
        Rec.SetFilter("Original Payment", '=%1', true);
    end;

    // Insert new PO line
    local procedure InsertNewPOPLine(PercSum: Decimal)
    var
        NewPOPaymentRec: Record "PO Payments";
        POPaymentRec: Record "PO Payments";
        LookupDataPaymentTypes: Record "Lookup Data";
        Inserted: Boolean;
    begin
        Clear(LookupDataPaymentTypes);
        LookupDataPaymentTypes.SetFilter(Type, '=%1', LookupDataPaymentTypes.Type::"PO Payment Type");

        Inserted := false;
        Clear(POPaymentRec);
        POPaymentRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPaymentRec.SetFilter("Document No.", '=%1', Rec."Document No.");
        if LookupDataPaymentTypes.FindSet() then
            repeat
                POPaymentRec.SetFilter("Payment Type", '=%1', LookupDataPaymentTypes.Code);
                if not POPaymentRec.FindFirst() then begin
                    Clear(NewPOPaymentRec);
                    NewPOPaymentRec."Line No." := GetLastNo(Rec);
                    NewPOPaymentRec."Document No." := Rec."Document No.";
                    NewPOPaymentRec."Document Type" := Rec."Document Type";
                    NewPOPaymentRec."Payment Type" := LookupDataPaymentTypes.Code;
                    NewPOPaymentRec.Percentage := 100 - PercSum;
                    NewPOPaymentRec.Amount := (ComputPOLineTotalAmount(Rec) * NewPOPaymentRec.Percentage) / 100;
                    NewPOPaymentRec.Remaining := NewPOPaymentRec.Amount;
                    NewPOPaymentRec."Vendor No." := Rec."Vendor No.";
                    NewPOPaymentRec."Original Payment" := true;
                    NewPOPaymentRec."Payment Posting Date" := 0D;
                    NewPOPaymentRec.Insert(true);
                    Inserted := true;
                    break;
                end;
            until LookupDataPaymentTypes.Next() = 0;


        if not Inserted then
            Error('Cannot insert new line, all payment types are used')
        else
            CurrPage.Update(true);
    end;


    // Alaa 12/3/2025
    // a procedure to get a new line no for a new POPayments record
    procedure GetLastNo(POPRec: Record "PO Payments"): Integer
    var
        POPaymentRec: Record "PO Payments";
    begin
        clear(POPaymentRec);
        POPaymentRec.setFilter("Document Type", '=%1', POPRec."Document Type");
        POPaymentRec.SetFilter("Document No.", '=%1', POPRec."Document No.");
        if POPaymentRec.FindLast() then
            exit(POPaymentRec."Line No." + 10000)
        else
            exit(10000);
    end;


    // update amount in line
    local procedure UpdateLineAmount()
    var
        POLine: Record "Purchase Line";
        POLineTotalAmount: Decimal;
    begin
        POLineTotalAmount := ComputPOLineTotalAmount(Rec);
        Rec.Validate(Amount, Round((POLineTotalAmount * Rec.Percentage) / 100,0.01));
    end;


    local procedure ValidateUniquePaymentType(CurrPaymentType: Code[20])
    var
        POPPaymentsRec: Record "PO Payments";
    begin
        // to edit , use rec.payment type   
        if CurrPaymentType = '' then
            Error('Payment Type is mandatory');

        Clear(POPPaymentsRec);
        POPPaymentsRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPPaymentsRec.SetFilter("Document No.", Rec."Document No.");
        POPPaymentsRec.SetFilter("Payment Type", CurrPaymentType);
        if POPPaymentsRec.FindFirst() then
            Error('A payment line with this type already exist');

    end;

    // Alaa 16/3/2025
    // Compute POline total amount
    procedure ComputPOLineTotalAmount(POPaymentRec: Record "PO Payments"): Decimal
    var
        POLine: Record "Purchase Line";
    begin
        POLine.SetFilter("Document Type", '=%1', POPaymentRec."Document Type");
        POLine.SetFilter("Document No.", '=%1', POPaymentRec."Document No.");
        if POLine.FindSet() then begin
            POLine.CalcSums("Amount Including VAT");
            exit(POLine."Amount Including VAT");
        end;
    end;
}
