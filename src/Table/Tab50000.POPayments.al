table 50000 "PO Payments"
{
    Caption = 'PO Payments';
    DataClassification = ToBeClassified;
    fields
    {
        field(1; "Line No."; Integer)
        {
            DataClassification = ToBeClassified;
            NotBlank = true;
        }

        field(2; "Document Type"; Enum Microsoft.Purchases.Document."Purchase Document Type")
        {
            DataClassification = ToBeClassified;
            NotBlank = true;
        }

        field(3; "Document No."; Code[20])
        {
            DataClassification = ToBeClassified;
            NotBlank = true;
        }
        field(4; "Payment Type"; Code[20])
        {
            DataClassification = ToBeClassified;
            TableRelation = "Lookup Data".Code where(Type = const("PO Payment Type"));
            NotBlank = true;
        }

        field(5; Percentage; Decimal)
        {
            DataClassification = ToBeClassified;
            DecimalPlaces = 2;
            MinValue = 0;
            MaxValue = 100;
            NotBlank = true;
        }

        field(6; "Payment Term"; Code[20])
        {
            DataClassification = ToBeClassified;
            TableRelation = "Payment Terms";
            trigger OnValidate()
            var
                POHeader: Record "Purchase Header";
                PaymentTermRec: Record "Payment Terms";
            begin
                Clear(POHeader);
                if POHeader.Get("Document Type", "Document No.") then
                    if PaymentTermRec.Get("Payment Term") then begin
                        if Format(PaymentTermRec."Due Date Calculation") <> '' then
                            "Due Date" := CalcDate(PaymentTermRec."Due Date Calculation", POHeader."Posting Date");
                    end;
            end;
        }

        field(7; "Due Date"; Date)
        {
            DataClassification = ToBeClassified;
        }

        field(8; "Description"; Text[100])
        {
            DataClassification = ToBeClassified;
        }

        field(9; "Curr. Code"; Code[20])
        {
            DataClassification = ToBeClassified;
            TableRelation = Currency.Code;
            Editable = false;
        }

        field(10; Amount; Decimal)
        {
            DataClassification = ToBeClassified;
            Editable = false;

            trigger OnValidate()
            var
            begin
                Remaining := Amount;
                FillAmountsLCY();
            end;
        }

        field(11; "Payment No."; Code[20])
        {
            DataClassification = ToBeClassified;
        }

        field(12; "Payment Posting Date"; Date)
        {
            DataClassification = ToBeClassified;
        }

        field(13; "Posted Doc No."; Code[20])
        {
            DataClassification = ToBeClassified;
        }

        field(14; Remaining; Decimal)
        {
            DataClassification = ToBeClassified;
        }

        field(15; "Amount To Apply"; Decimal)
        {
            DataClassification = ToBeClassified;

            trigger OnValidate()
            begin
                FillAmountsLCY();
            end;
        }

        field(17; "Vendor No."; Code[20])
        {
            DataClassification = ToBeClassified;
        }

        field(18; Paid; Boolean)
        {
            DataClassification = ToBeClassified;
        }

        field(19; "Partially Paid"; Boolean)
        {
            DataClassification = ToBeClassified;
        }

        field(20; "Posted Payment Doc No."; Code[20])
        {
            DataClassification = ToBeClassified;
        }

        field(21; "Max Available Amount"; Decimal)
        {
            DataClassification = ToBeClassified;
        }

        field(22; "Original Payment"; Boolean)
        {
            DataClassification = ToBeClassified;
        }

        field(23; Reversed; Boolean)
        {
            DataClassification = ToBeClassified;
        }
        field(24; "Alum project No."; Code[20])
        {
            Caption = 'Project No.';
            FieldClass = FlowField;
            CalcFormula = lookup("Purchase Header"."Project No." where("Document Type" = field("Document Type"), "No." = field("Document No.")));
        }
        field(25; "Alum Project Manager"; Code[50])
        {
            Caption = 'Project Manager';
            FieldClass = FlowField;
            CalcFormula = lookup(Job."Project Manager" where("No." = field("Alum project No.")));
        }
        field(26; "Vendor Name"; Text[100])
        {
            FieldClass = FlowField;
            CalcFormula = lookup(Vendor.Name where("No." = field("Vendor No.")));
        }
        field(27; "Amount (LCY)"; Decimal)
        {
            DataClassification = ToBeClassified;
            Editable = false;
        }
        field(28; "Amount to Apply (LCY)"; Decimal)
        {
            DataClassification = ToBeClassified;
            Editable = false;
        }
    }

    keys
    {
        key(pk; "Line No.", "Document Type", "Document No.")
        {
            Clustered = true;
        }
    }



    trigger OnModify()
    begin
        if (Rec.Paid) or (Rec."Partially Paid") then
            Error('This payment term is either partially or completely paid, you can''t modify it');

        FillAmountsLCY();
    end;

    trigger OnInsert()
    begin
        FillAmountsLCY();
    end;

    trigger OnDelete()
    begin
        if (Rec.Paid) or (Rec."Partially Paid") then
            Error('This payment term is either partially or completely paid, you can''t delete it');
        RecalculateAppliedAmount(Rec);
    end;

    local procedure RecalculateAppliedAmount(var POPaymentRec: Record "PO Payments")
    var
        POPaymentLines: Record "PO Payments";
        AdvHeadRec: Record "Payment Request Header";
    begin
        Clear(AdvHeadRec);
        if POPaymentRec."Posted Payment Doc No." = '' then
            if AdvHeadRec.Get(POPaymentRec."Payment No.") then begin
                CLear(POPaymentLines);
                POPaymentLines.SetFilter("Payment No.", '=%1', AdvHeadRec."No.");
                POPaymentLines.SetFilter("Posted Payment Doc No.", '=%1', '');
                POPaymentLines.SetFilter("Line No.", '<>%1', POPaymentRec."Line No.");
                if POPaymentLines.FindSet() then begin
                    POPaymentLines.CalcSums("Amount To Apply");
                    AdvHeadRec."Unposted Applied Amount" := POPaymentLines."Amount To Apply";
                    AdvHeadRec.Modify(true);
                end;
            end;
    end;

    local procedure FillAmountsLCY()
    var
        PurchHeader: Record "Purchase Header";
    begin
        if PurchHeader.Get("Document Type", "Document No.") then begin
            Validate("Amount (LCY)", Round(CurrencyExchangeRate.ExchangeAmtFCYToLCY(PurchHeader."Posting Date", "Curr. Code", Amount, CurrencyExchangeRate.GetCurrentCurrencyFactor("Curr. Code"))));
            Validate("Amount to Apply (LCY)", Round(CurrencyExchangeRate.ExchangeAmtFCYToLCY(PurchHeader."Posting Date", "Curr. Code", "Amount To Apply", CurrencyExchangeRate.GetCurrentCurrencyFactor("Curr. Code"))));
        end;
    end;


    var
        CurrencyExchangeRate: Record "Currency Exchange Rate";

}
