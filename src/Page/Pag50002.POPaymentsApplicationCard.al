namespace Alumco.Alumco;
using Microsoft.Finance.GeneralLedger.Journal;
using Microsoft.Purchases.Setup;
using Microsoft.Finance.Currency;

page 50002 "PO Payments Application Card"
{
    PageType = Worksheet;
    ApplicationArea = All;
    UsageCategory = Lists;
    SourceTable = "PO Payments";
    DeleteAllowed = false;
    InsertAllowed = false;
    layout
    {
        area(Content)
        {

            group("Payment Request")
            {
                field(CurrPaymentNo; CurrPaymentNo) { ApplicationArea = All; Editable = false; }
                field(TotalPaymentAmount; UnpostedAppliedAmount) { ApplicationArea = All; Editable = false; }
            }
            repeater("Payments Lines")
            {

                field("Document No."; Rec."Document No.")
                {
                    ApplicationArea = All;
                    Caption = 'PO No.';
                    Editable = false;
                }

                field("Payment Type"; Rec."Payment Type") { ApplicationArea = All; Editable = false; }

                field(Percentage; Rec.Percentage) { ApplicationArea = All; Editable = false; }

                field("Payment Term"; Rec."Payment Term") { ApplicationArea = All; Editable = false; }

                field("Due Date"; Rec."Due Date") { ApplicationArea = All; Editable = false; }

                field(Description; Rec.Description) { ApplicationArea = All; Editable = false; }

                field("Curr. Code"; Rec."Curr. Code") { ApplicationArea = All; Editable = false; }

                field(Amount; Rec.Amount) { ApplicationArea = All; Editable = false; }

                field("Amount (LCY)"; Rec."Amount (LCY)") { ApplicationArea = All; }

                field(Remaining; Rec.Remaining) { ApplicationArea = All; Editable = false; }

                field("Max Available Amount"; Rec."Max Available Amount") { ApplicationArea = All; Editable = false; }

                field("Amount To Apply"; Rec."Amount To Apply")
                {
                    ApplicationArea = All;
                    Editable = true;
                    trigger OnValidate()
                    var
                        AdvPayHeadRec: Record "Payment Request Header";
                        POPaymentRec: Record "PO Payments";
                    begin
                        if Rec."Amount To Apply" = 0 then begin
                            Rec.Validate("Payment No.", '');
                            Rec.Validate("Payment Posting Date", 0D);
                        end
                        else begin
                            // fill payment no
                            Rec.Validate("Payment No.", CurrPaymentNo);
                            // fill payment posting date from adv pay header
                            clear(AdvPayHeadRec);
                            if AdvPayHeadRec.Get(CurrPaymentNo) then
                                Rec.Validate("Payment Posting Date", AdvPayHeadRec."Payment Date");
                        end;
                        CalculateAppliedAmount(Rec);
                        CurrPage.Update(true);
                    end;
                }
                field("Amount to Apply (LCY)"; Rec."Amount to Apply (LCY)") { ApplicationArea = All; }

                field("Payment No."; Rec."Payment No.") { ApplicationArea = All; Editable = false; }
            }

        }
        area(Factboxes)
        {

        }
    }

    actions
    {
        area(Processing)
        {

        }

    }


    trigger OnClosePage()
    var
        GenJrnLineRec: Record "Gen. Journal Line";
        POPaymentsRec: Record "PO Payments";
        POPQuery: Query "PO Payments Sum By Amount ";
        AdvPaymentCard: Page "Payment Request Card";
        AdvPayLine: Record "Payment Request Line";
        GenJrnlBatch: Record "Gen. Journal Batch";
        AdvpayHeader: Record "Payment Request Header";
    begin
        // Update amount in gen journal line associated with this adv payment header

        Clear(GenJrnLineRec);
        GenJrnLineRec.SetFilter("Journal Template Name", 'PAYMENT');
        GenJrnLineRec.SetFilter("Journal Batch Name", PurchSetup."Adv. Payment Batch Name");
        GenJrnLineRec.SetFilter("Account Type", '=%1', GenJrnLineRec."Account Type"::Vendor);
        GenJrnLineRec.SetFilter("Document No.", '=%1', CurrPaymentNo);
        if GenJrnLineRec.FindSet() then begin
            GenJrnLineRec.Validate("Debit Amount", UnpostedAppliedAmount);
            GenJrnLineRec.Modify();
        end;

        PurchSetup.Get();
        // Delete adv pay line with empty payment type
        DeleteAdvPayLine(PurchaseSetup."Adv. Payment Batch Name");
        // update pop lines and insert them only if the payment request is not posted
        clear(AdvpayHeader);
        if AdvpayHeader.Get(CurrPaymentNo) and (not AdvpayHeader.Posted) then begin
            PurchaseSetup.get();
            GenJrnlBatch.GET('PAYMENT', PurchaseSetup."Adv. Payment Batch Name");
            // Insert/Update Adv header lines
            POPQuery.SetFilter(POPQuery.Payment_No_, Rec.GetFilter("Payment No."));
            POPQuery.SetFilter(POPQuery.Vendor_No_, Rec.GetFilter("Vendor No."));
            if POPQuery.Open() then
                while POPQuery.Read() do begin
                    InsertOrUpdateAdvPayLine(POPQuery, PurchaseSetup."Adv. Payment Batch Name");
                end;
            POPQuery.Close();
        end;
    end;

    // Get payment No and applied amount from adv payment header before page open
    procedure SetPaymentNoAndAppliedAmount(PaymentNo: Code[20]; AppliedAmount: Decimal)
    var
    begin
        CurrPaymentNo := PaymentNo;
        UnpostedAppliedAmount := AppliedAmount;
        CurrPage.Update(true);
    end;



    procedure CalculateAppliedAmount(var POPaymentsRec: Record "PO Payments")
    var
        POPaymentLines: Record "PO Payments";
        AdvPayHeadRec: Record "Payment Request Header";
        oldAmount: Decimal;
    begin
        // fill currpaymentno
        if CurrPaymentNo = '' then begin
            Clear(AdvPayHeadRec);
            if AdvPayHeadRec.Get(POPaymentsRec."Payment No.") then
                CurrPaymentNo := AdvPayHeadRec."No.";
        end;
        // if filling failed
        if CurrPaymentNo = '' then
            exit;
        // find the old amount of the current modified record
        Clear(POPaymentLines);
        POPaymentLines.SetFilter("Payment No.", '=%1', CurrPaymentNo);
        POPaymentLines.SetFilter("Document No.", '=%1', POPaymentsRec."Document No.");
        POPaymentLines.SetFilter("Line No.", '=%1', POPaymentsRec."Line No.");
        if POPaymentLines.FindSet() then
            oldAmount := POPaymentLines."Amount To Apply";
        Clear(POPaymentLines);
        POPaymentLines.SetFilter("Payment No.", '=%1', CurrPaymentNo);
        // POPaymentLines.SetFilter("Vendor No.", POPaymentsRec."Vendor No.");
        Clear(AdvPayHeadRec);
        POPaymentLines.CalcSums("Amount To Apply");
        // compute all the amount to apply, remove the old amount to apply of the curr record because its not updated yet,and add the current updated one
        UnpostedAppliedAmount := POPaymentLines."Amount To Apply" - oldAmount + POPaymentsRec."Amount To Apply";
        if AdvPayHeadRec.Get(CurrPaymentNo) then begin
            AdvPayHeadRec.Validate("Unposted Applied Amount", UnpostedAppliedAmount);
            AdvPayHeadRec.Modify();

            // SetPaymentNoAndAppliedAmount(AdvPayHeadRec."No.", AdvPayHeadRec."Unposted Applied Amount");
        end;
    end;



    local procedure InsertOrUpdateAdvPayLine(var query: Query "PO Payments Sum By Amount "; AdvPayBatchName: Code[10])
    var
        AdvPayLine: Record "Payment Request Line";
        NewAdvpayLine: Record "Payment Request Line";
        AdvPayHeader: Record "Payment Request Header";
        PaymentJrnlLine: Record "Gen. Journal Line";
        NewLineNo: Integer;
        AmountToApplyLCY: Decimal;
    begin
        // if line already exists 
        clear(AdvPayHeader);
        if AdvPayHeader.Get(CurrPaymentNo) then begin
            Clear(AdvPayLine);
            AdvPayLine.SetFilter("Document No.", '=%1', AdvPayHeader."No.");
            if AdvPayLine.FindLast() then
                NewLineNo := AdvPayLine."Line No." + 10000
            else
                NewLineNo := 10000;

            AmountToApplyLCY := CurrencyExchangeRate.ExchangeAmtFCYToLCY(AdvPayHeader."Payment Date", query.Curr__Code, query.Amount_To_Apply, CurrencyExchangeRate.GetCurrentCurrencyFactor(query.Curr__Code));

            Clear(AdvPayLine);
            AdvPayLine.SetFilter("Document No.", AdvPayHeader."No.");
            AdvPayLine.SetFilter("Payment Type", query.Payment_Type);
            if AdvPayLine.FindSet() then begin

                // if amount to apply =0 advpayline is useless
                if AmountToApplyLCY = 0 then begin
                    // AdvPayLine.HandlePayReqLineInJournal(AdvPayLine, Type::Delete, AdvPayHeader);
                    AdvPayLine.Delete();
                end
                else begin
                    // else update amount in both adv pay line and paym jrnl line
                    AdvPayLine.Validate("Amount (LCY)", AmountToApplyLCY);
                    // AdvPayLine."Payment Jrnl Line No." := AdvPayLine.PaymentJournalFromLines(AdvPayLine, type::Update, AdvPayHeader);
                    AdvPayLine.Modify();
                end;
            end
            else begin
                // if line doesn't exist and amount to apply <> 0, insert it
                if AmountToApplyLCY <> 0 then begin
                    // NewAdvpayLine."Payment Jrnl Line No." := NewAdvpayLine.PaymentJournalFromLines(AdvPayLine, Type::Update, AdvPayHeader);
                    NewAdvpayLine.Init();
                    NewAdvpayLine.Validate("Line No.", NewLineNo);
                    NewAdvpayLine.Validate("Document No.", AdvPayHeader."No.");
                    NewAdvpayLine.Validate("Payment Type", query.Payment_Type);
                    NewAdvpayLine.Validate("Amount (LCY)", AmountToApplyLCY);
                    // NewAdvpayLine.Validate("Payment Jrnl Line No.", GetLastPaymentJournalLineNo(AdvPayBatchName));
                    NewAdvpayLine.Insert();
                end;
            end
        end;
    end;

    procedure GetLastPaymentJournalLineNo(BatchName: Code[10]): Integer
    var
        PaymentJrnl: Record "Gen. Journal Line";
    begin
        PaymentJrnl.SETFILTER("Journal Batch Name", BatchName);
        PaymentJrnl.SETFILTER("Journal Template Name", 'PAYMENT');
        IF PaymentJrnl.FINDLAST THEN
            exit(PaymentJrnl."Line No.")
        ELSE
            exit(10000);
    end;


    local procedure DeleteAdvPayLine(BatchName: Code[10])
    var
        AdvPayLine: Record "Payment Request Line";
        PaymentJrnl: Record "Gen. Journal Line";
    begin
        Clear(AdvPayLine);
        AdvPayLine.SetFilter("Document No.", '=%1', CurrPaymentNo);
        AdvPayLine.SetFilter("Payment Type", '=%1', '');
        // AdvPayLine.DeleteAll();
        if AdvPayLine.FindFirst() then begin
            repeat
                PurchSetup.Get();
                Clear(PaymentJrnl);
                if PaymentJrnl.Get('PAYMENT', PurchSetup."Adv. Payment Batch Name", AdvPayLine."Payment Jrnl Line No.") then
                    PaymentJrnl.Delete();
                AdvPayLine.Delete();
            until AdvPayLine.Next() = 0;
        end;
    end;

    var
        CurrPaymentNo: Code[20];
        UnpostedAppliedAmount: Decimal;
        PurchSetup: Record "Purchases & Payables Setup";

        Type: Option Update,Delete;
        PurchaseSetup: Record "Purchases & Payables Setup";
        CurrencyExchangeRate: Record "Currency Exchange Rate";
}
