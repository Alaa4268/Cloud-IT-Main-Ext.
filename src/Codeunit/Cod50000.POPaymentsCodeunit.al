
codeunit 50000 "PO Payments Codeunit"
{

    [EventSubscriber(ObjectType::Table, database::"PO Payments", OnAfterValidateEvent, Amount, false, false)]
    procedure RecalculateAmountToApplyOnAmountValidation(var Rec: Record "PO Payments"; var xRec: Record "PO Payments")
    var
        OldPercentage: Decimal;
    begin
        if (Rec.Amount <> xRec.Amount) and (xRec.Amount <> 0) and (Rec."Line No." <> 10000) then begin
            OldPercentage := 0;
            OldPercentage := xRec."Amount To Apply" / xRec.Amount;
            Rec.Validate("Amount To Apply", Round(Rec.Amount * OldPercentage));
            rec.Modify(true);
        end;
        Rec.Validate(Remaining, Rec.Amount - Rec."Amount To Apply");
    end;

    [EventSubscriber(ObjectType::Table, database::"PO Payments", OnAfterValidateEvent, "Amount To Apply", false, false)]
    procedure ValidateAmountToApply(var Rec: Record "PO Payments"; var xRec: Record "PO Payments")
    var
        AvailableAmount: Decimal;
        AvailableDeliveryAmount: Decimal;
    begin
        // Calculate available amounts with rounding to prevent precition issues
        AvailableAmount := 0;
        AvailableAmount := Round(xRec.Remaining + xRec."Amount To Apply");
        AvailableDeliveryAmount := Round(xRec."Max Available Amount" + xRec."Amount To Apply");
        if CheckIFDLV(Rec) then begin
            if Rec."Amount To Apply" > AvailableDeliveryAmount then
                Error('Amount to apply cannot exceed max available amount');
            Rec.Validate("Max Available Amount", AvailableDeliveryAmount - Rec."Amount To Apply");
        end
        else
            if Rec."Amount To Apply" > AvailableAmount then
                Error('Amount to apply cannot exceed the remaining amount.');
        Rec.Validate(Remaining, AvailableAmount - Rec."Amount To Apply");
        Rec.Modify(true);
    end;


    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Purch.-Post", OnAfterPostPurchaseDoc, '', true, true)]
    local procedure "Purchase-Post_OnAfterPostPurchaseDoc"(var PurchaseHeader: Record "Purchase Header"; PurchInvHdrNo: Code[20])
    begin
        // Fill posted doc no in related payment terms
        FillPostedDocNo(PurchaseHeader);
        // Update max available amount field in delivery type payment terms when PO is posted
        UpdateMaxAvlAmount(PurchaseHeader);
    end;


    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Gen. Jnl.-Apply", OnApplyVendorLedgerEntryOnBeforeModify, '', false, false)]
    local procedure OnApplyVendorLedgerEntryOnBeforeModify(var GenJournalLine: Record "Gen. Journal Line"; VendorLedgerEntry: Record "Vendor Ledger Entry"; VendorLedgerEntryLocal: Record "Vendor Ledger Entry")
    var
        PaymentRequestHeader: Record "Payment Request Header";
        VendLedgerEntry: Record "Vendor Ledger Entry";
        AppliedAmount: Decimal;
    begin
        GenJournalLine.Validate(Amount, 0);
        GenJournalLine.Modify();
        AppliedAmount := 0;
        PaymentRequestHeader.SetFilter("No.", GenJournalLine."Document No.");
        if PaymentRequestHeader.FindFirst() then begin
            VendLedgerEntry.Copy(VendorLedgerEntry);
            VendorLedgerEntry.SetFilter("Vendor No.", PaymentRequestHeader."Vendor No.");
            VendLedgerEntry.SetFilter("Applies-to ID", PaymentRequestHeader."No.");
            IF VendLedgerEntry.FindFirst() THEN BEGIN
                repeat
                    AppliedAmount := AppliedAmount + VendLedgerEntry."Amount to Apply";
                UNTIL VendLedgerEntry.Next() = 0;
                PaymentRequestHeader."Applied Amount" := AppliedAmount * -1;
            END else
                PaymentRequestHeader."Applied Amount" := 0;
            PaymentRequestHeader.Modify();

            GenJournalLine.Validate(Amount, AppliedAmount * -1);
            GenJournalLine.Modify();
        end;
    end;


    // prevent posting a PO if the percentages in purchase payment lines are not of total 100
    [EventSubscriber(ObjectType::Table, database::"Purchase Header", OnBeforeSendToPosting, '', false, false)]
    local procedure ValidationBeforePostPurchaseDoc(var PurchaseHeader: Record "Purchase Header"; var IsHandled: Boolean)
    var
        POPaymentRec: Record "PO Payments";
    begin
        Clear(POPaymentRec);
        POPaymentRec.SetFilter("Document Type", '=%1', PurchaseHeader."Document Type");
        POPaymentRec.SetFilter("Document No.", '=%1', PurchaseHeader."No.");
        POPaymentRec.SetFilter("Original Payment", '=%1', true);
        // validate percentage
        if POPaymentRec.FindSet() then begin
            POPaymentRec.CalcSums(Percentage);
            if POPaymentRec.Percentage <> 100 then
                Error('The payments should total 100%.');
        end;
    end;

    // update amounts in PO payment lines after Amount including Vat validation in Purchase line
    [EventSubscriber(ObjectType::Table, database::"Purchase Line", OnAfterModifyEvent, '', false, false)]
    local procedure UpdatePOPaymentsAmountsOnTotalAmountValidation(var Rec: Record "Purchase Line"; var xRec: Record "Purchase Line")
    begin
        if (Rec."Line Amount" <> xRec."Line Amount") or (Rec."Direct Unit Cost" <> xRec."Direct Unit Cost") or (xRec.Quantity <> Rec.Quantity) then
            UpdatePOPLinesAmount(Rec);
    end;


    // update amounts in PO payment lines after a Purchase line is deleted, thus the total amount is changed
    [EventSubscriber(ObjectType::Table, database::"Purchase Line", OnAfterDeleteEvent, '', false, false)]
    local procedure UpdatePOPaymentsAmountsOnPurLineDel(var Rec: Record "Purchase Line")
    var
        PurchHeader: Record "Purchase Header";
    begin
        if PurchHeader.Get(Rec."Document Type", Rec."Document No.") then
            UpdatePOPLinesAmount(Rec)
        else
            DeleteLinkedPayments(Rec."Document Type", Rec."Document No.");
    end;


    // fill the posted payment doc no with the doc no of the resulted gl entry after payment journal posting
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Gen. Jnl.-Post Line", OnAfterPostGenJnlLine, '', false, false)]
    local procedure OnAfterPostJournalLine(var GenJournalLine: Record "Gen. Journal Line")
    var
        AdvPayHeader: Record "Payment Request Header";
        POPaymentsRec: Record "PO Payments";
        TempPOPaymentsRec: Record "PO Payments";
        Temp2POPaymentsRec: Record "PO Payments";
        GLEntry: Record "G/L Entry";
    begin
        Clear(AdvPayHeader);
        if AdvPayHeader.Get(GenJournalLine."Document No.") then begin
            // Update and insert new lines into payment terms related to the posted payment request
            clear(POPaymentsRec);
            POPaymentsRec.SetFilter("Payment No.", '=%1', AdvPayHeader."No.");
            POPaymentsRec.SetFilter(Paid, '=%1', false);
            POPaymentsRec.SetFilter("Partially Paid", '=%1', false);
            if POPaymentsRec.FindSet() then begin
                repeat
                    TempPOPaymentsRec.CopyFilters(POPaymentsRec);
                    if TempPOPaymentsRec.FindSet() then
                        UpdatePaidAndNos(TempPOPaymentsRec);
                    Clear(Temp2POPaymentsRec);
                    Temp2POPaymentsRec.SetFilter("Payment No.", '=%1', AdvPayHeader."No.");
                    Temp2POPaymentsRec.SetFilter("Partially Paid", '=%1', true);
                    if Temp2POPaymentsRec.FindSet() then
                        InsertNewPOPLine(Temp2POPaymentsRec);
                until POPaymentsRec.Next() = 0;
            end;     
        end;
    end;


    // Reset all payment terms related to the reversed payment request
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Gen. Jnl.-Post Reverse", OnAfterReverseGLEntry, '', false, false)]
    local procedure ResetRelatedPOPaymentTerms(var GLEntry: Record "G/L Entry")
    var
        POPaymentsRec: Record "PO Payments";
        POPaymentsRecByPO: Record "PO Payments";
        TotalAppliedAmount: Decimal;
        PrevPerc: decimal;
        AdvPayHeader: Record "Payment Request Header";
        TempPOPaymentsRec: Record "PO Payments";
        PurHeader: Record "Purchase Header";
    begin
        if GLEntry."Document Type" = GLEntry."Document Type"::Payment then begin

            // Set the Payment request header related to the GL entry to reversed
            ReverseAdvPayHeader(AdvPayHeader, GLEntry."External Document No.");
            clear(POPaymentsRec);
            POPaymentsRec.SetFilter("Payment No.", '=%1', GLEntry."External Document No.");
            if POPaymentsRec.FindSet() then begin
                repeat
                    // skip the payment term if its PO is posted
                    if not PurHeader.Get(PurHeader."Document Type"::Order, POPaymentsRec."Document No.") then
                        exit;
                    PrevPerc := POPaymentsRec.Percentage;
                    // Calculate Applied amount older than the current to-reverse payment term
                    TotalAppliedAmount := CalculateOlderAppliedAmount(POPaymentsRec);
                    // Update payment terms affected by this reverse
                    Clear(POPaymentsRecByPO);
                    POPaymentsRecByPO.SetFilter("Document Type", '=%1', POPaymentsRec."Document Type");
                    POPaymentsRecByPO.SetFilter("Document No.", '=%1', POPaymentsRec."Document No.");
                    POPaymentsRecByPO.SetFilter("Line No.", '>%1', POPaymentsRec."Line No.");
                    POPaymentsRecByPO.SetFilter("Payment Type", '=%1', POPaymentsRec."Payment Type");
                    POPaymentsRecByPO.SetFilter(Reversed, '=%1', false);
                    if POPaymentsRecByPO.FindSet() then begin
                        repeat
                            POPaymentsRecByPO.Validate(Remaining, POPaymentsRecByPO.Amount - POPaymentsRecByPO."Amount To Apply" - TotalAppliedAmount);
                            POPaymentsRecByPO.Validate(Percentage, PrevPerc);
                            if CheckIFDLV(POPaymentsRecByPO) then begin
                                POPaymentsRecByPO.Validate("Max Available Amount", POPaymentsRecByPO."Max Available Amount" + POPaymentsRec."Amount To Apply");
                            end;
                            POPaymentsRecByPO.Modify(true);
                            TotalAppliedAmount += POPaymentsRecByPO."Amount To Apply";
                            PrevPerc := Round((POPaymentsRecByPO.Remaining * POPaymentsRecByPO.Percentage) / POPaymentsRec.Amount);
                        until POPaymentsRecByPO.Next() = 0;
                    end;

                    // Set PO payment term as reversed
                    POPaymentsRec.Validate(Reversed, true);
                    POPaymentsRec.Modify(true);
                    // Insert or update 
                    clear(TempPOPaymentsRec);
                    TempPOPaymentsRec.SetFilter("Document Type", '=%1', POPaymentsRec."Document Type");
                    TempPOPaymentsRec.SetFilter("Document No.", '=%1', POPaymentsRec."Document No.");
                    TempPOPaymentsRec.SetFilter("Payment Type", '=%1', POPaymentsRec."Payment Type");
                    TempPOPaymentsRec.SetFilter("Posted Payment Doc No.", '=%1', '');
                    //if no new line in payment terms exist, insert one, it represents the new line to be applied later 
                    if not TempPOPaymentsRec.FindFirst() then begin
                        InsertOrUpdateNewPOPLineAfterReverse(POPaymentsRec, Type::Insert, TempPOPaymentsRec);
                    end
                until POPaymentsRec.Next() = 0;
            end;
        end;
    end;


    // Generate errors and confirmation messages to alert about linekd payment requests 
    [EventSubscriber(ObjectType::Table, database::"Purchase Header", OnBeforeOnDelete, '', false, false)]
    local procedure DeleteOrCheckPaymentRequestsbeforePODelete(var PurchaseHeader: Record "Purchase Header"; var IsHandled: Boolean)
    var
        POPaymentsRec: Record "PO Payments";
    begin
        // generate an error if posted payment requests are linked to the PO to be deleted, and a confirmation message if only unposted payment requests exist.
        Clear(POPaymentsRec);
        POPaymentsRec.SetFilter("Document Type", '=%1', PurchaseHeader."Document Type");
        POPaymentsRec.SetFilter("Document No.", '=%1', PurchaseHeader."No.");
        POPaymentsRec.SetFilter("Posted Payment Doc No.", '<>%1', '');
        POPaymentsRec.SetFilter(Reversed, '=%1', false);
        if POPaymentsRec.FindSet() then
            Error('This Purchase Order cannot be deleted because it is linked to one or more posted payment requests. If this is not a mistake, reverse all linked payment requests for this order to proceed with deletion. Detected Payment Request: %1', POPaymentsRec."Posted Payment Doc No.")
        else begin
            POPaymentsRec.SetRange("Posted Payment Doc No.");
            POPaymentsRec.SetRange(Reversed);
            POPaymentsRec.SetFilter("Payment No.", '<>%1', '');
            if POPaymentsRec.FindFirst() then
                if not Confirm('Deleting this Purchase Order will also delete all corresponding payment requests. Are you sure you want to continue?') then
                    Error('Deletion process is canceled!');
        end;
    end;


    // after every purchase receipt line being reversed, Update max available amount for the related payment terms
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Undo Purchase Receipt Line", OnAfterCode, '', false, false)]
    local procedure OnAfterUndoReceipt(var PurchRcptLine: Record "Purch. Rcpt. Line")
    var
        PurchHeader: Record "Purchase Header";
    begin
        if PurchHeader.Get(PurchHeader."Document Type"::Order, PurchRcptLine."Order No.") then begin
            repeat
                UpdateMaxAvlAmount(PurchHeader);
            until PurchRcptLine.Next() = 0;
        end;
    end;



    /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
    /////////////////////////////////////////////////////////////// PROCEDURES ////////////////////////////////////////////////////////////
    /////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////


    local procedure DeleteLinkedPayments(DocumentType: Enum Microsoft.Purchases.Document."Purchase Document Type"; DocumentNo: Code[20])
    var
        POPayments: Record "PO Payments";
    begin
        clear(POPayments);
        POPayments.SetFilter("Document Type", '=%1', DocumentType);
        POPayments.SetFilter("Document No.", '=%1', DocumentNo);
        POPayments.DeleteAll();
    end;


    procedure SetModifiedByUser(var ModifiedByField: Text[100]; ModifiedByID: Guid)
    var
        UserRec: Record User;
    begin
        if UserRec.Get(ModifiedByID) then
            ModifiedByField := UserRec."User Name";
    end;

    local procedure InsertOrUpdateNewPOPLineAfterReverse(var POPaymentsRec: Record "PO Payments"; Type: Option Insert,Update; var ToUpdatePOPRec: Record "PO Payments")
    var
        NewPOpaymentRec: Record "PO Payments";
        POPSubformPage: Page "PO Payments Subform";
        POPaymentsLines: Record "PO Payments";
        TempPOPaymentRec: Record "PO Payments";
        TempPOPaymentRec2: Record "PO Payments";
        TempPOPaymentRec3: Record "PO Payments";
        Remaining: Decimal;
        UsedMaxAvAmount: Decimal;
    begin
        clear(TempPOPaymentRec);
        TempPOPaymentRec.SetFilter("Document No.", '=%1', POPaymentsRec."Document No.");
        TempPOPaymentRec.SetFilter("Payment Type", '=%1', POPaymentsRec."Payment Type");
        TempPOPaymentRec2.CopyFilters(TempPOPaymentRec);
        TempPOPaymentRec2.SetFilter(Reversed, '=%1', false);
        if Type = Type::Insert then begin
            // compute the remaining that should be added to the newly inserted line.
            if TempPOPaymentRec.FindLast() then
                Remaining := TempPOPaymentRec.Remaining;
            // compute the sum of the applied amount for this payment type
            TempPOPaymentRec2.CalcSums("Amount To Apply");
            UsedMaxAvAmount := TempPOPaymentRec2."Amount To Apply";
            if POPaymentsLines.Get(POPaymentsRec."Line No.", POPaymentsRec."Document Type", POPaymentsRec."Document No.") and (POPaymentsRec.Remaining <> 0) then begin
                Clear(NewPOpaymentRec);
                NewPOpaymentRec.Init();
                NewPOpaymentRec.TransferFields(POPaymentsRec);
                NewPOpaymentRec."Line No." := POPSubformPage.GetLastNo(POPaymentsRec);
                NewPOPaymentRec.Percentage := Round((POPaymentsRec.Remaining * POPaymentsRec.Percentage) / POPaymentsRec.Amount, 0.01);
                NewPOpaymentRec."Payment No." := '';
                NewPOpaymentRec.Remaining := Remaining;
                NewPOpaymentRec."Posted Payment Doc No." := '';
                NewPOpaymentRec."Amount To Apply" := 0;
                NewPOpaymentRec."Original Payment" := false;
                NewPOpaymentRec.Paid := false;
                NewPOpaymentRec."Partially Paid" := false;
                NewPOpaymentRec."Payment Posting Date" := 0D;
                NewPOpaymentRec.Reversed := false;
                // If payment term is of delivery type, recalculate the max available amount , which is equal to the current max available amount - the total applied amount
                if CheckIFDLV(POPaymentsRec) then begin
                    Clear(TempPOPaymentRec3);
                    TempPOPaymentRec3.SetFilter("Document Type", '=%1', POPaymentsRec."Document Type");
                    TempPOPaymentRec3.SetFilter("Document No.", '=%1', POPaymentsRec."Document No.");
                    TempPOPaymentRec3.SetFilter("Payment Type", '=%1', POPaymentsRec."Payment Type");
                    if TempPOPaymentRec3.FindLast() then
                        NewPOpaymentRec."Max Available Amount" := TempPOPaymentRec3."Max Available Amount";
                end;
                NewPOPaymentRec.Insert(true);
            end;
        end
        else begin
            if TempPOPaymentRec.FindLast() then
                Remaining := TempPOPaymentRec.Remaining;
            ToUpdatePOPRec.Validate("Amount To Apply", 0);
            ToUpdatePOPRec.Validate(Remaining, Remaining);
            ToUpdatePOPRec.Validate("Payment No.", '');
            ToUpdatePOPRec.Validate("Payment Posting Date", 0D);
            ToUpdatePOPRec.Modify(true);
        end;
    end;


    // A procedure to compute the amount to apply field in all payment terms older than the reversed payment term
    local procedure CalculateOlderAppliedAmount(var POPaymentsRec: Record "PO Payments"): Decimal
    var
        POPaymentsRecByPO: Record "PO Payments";
    begin
        Clear(POPaymentsRecByPO);
        POPaymentsRecByPO.SetFilter("Document No.", '=%1', POPaymentsRec."Document No.");
        POPaymentsRecByPO.SetFilter("Line No.", '<%1', POPaymentsRec."Line No.");
        POPaymentsRecByPO.SetFilter("Payment Type", POPaymentsRec."Payment Type");
        POPaymentsRecByPO.SetFilter(Reversed, '=%1', false);
        POPaymentsRecByPO.CalcSums("Amount To Apply");
        exit(POPaymentsRecByPO."Amount To Apply");
    end;


    // A procedure to update reversed field in  payment Request header
    local procedure ReverseAdvPayHeader(var AdvPayHeader: Record "Payment Request Header"; GLEntryNo: Code[35])
    begin
        clear(AdvPayHeader);
        if AdvPayHeader.Get(GLEntryNo) then begin
            AdvPayHeader.Validate(Status, AdvPayHeader.Status::Open);
            AdvPayHeader.Modify(true);
            AdvPayHeader.Validate(Reversed, true);
            AdvPayHeader.Validate(Status, AdvPayHeader.Status::Posted);
            AdvPayHeader.Modify();
        end
        else
            Error('No Payment Request Header is found for this G/L entry');
    end;

    procedure GetLastNo(Rec: record "PO Payments"): Integer
    var
        POPaymentRec: Record "PO Payments";
    begin
        clear(POPaymentRec);
        POPaymentRec.setFilter("Document Type", '=%1', Rec."Document Type");
        POPaymentRec.SetFilter("Document No.", '=%1', Rec."Document No.");
        if POPaymentRec.FindLast() then
            exit(POPaymentRec."Line No." + 10000)
        else
            exit(10000);
    end;

    local procedure InsertNewPOPLine(var POPaymentsRec: Record "PO Payments")
    var
        NewPOpaymentRec: Record "PO Payments";
        POPSubformPage: Page "PO Payments Subform";
        POPaymentsLines: Record "PO Payments";
        TempPOPaymentRec: Record "PO Payments";
        Remaining: Decimal;
    begin
        repeat
            clear(TempPOPaymentRec);
            TempPOPaymentRec.SetFilter("Document No.", '=%1', POPaymentsRec."Document No.");
            TempPOPaymentRec.SetFilter("Payment Type", '=%1', POPaymentsRec."Payment Type");
            if TempPOPaymentRec.FindLast() then
                Remaining := TempPOPaymentRec.Remaining;
            if POPaymentsLines.Get(POPaymentsRec."Line No.", POPaymentsRec."Document Type", POPaymentsRec."Document No.") and (POPaymentsRec.Remaining <> 0) then begin
                Clear(NewPOpaymentRec);
                NewPOpaymentRec.Init();
                NewPOpaymentRec.TransferFields(POPaymentsRec);
                NewPOpaymentRec."Line No." := POPSubformPage.GetLastNo(POPaymentsRec);
                NewPOPaymentRec.Percentage := Round((POPaymentsRec.Remaining * POPaymentsRec.Percentage) / POPaymentsRec.Amount, 0.01);
                NewPOpaymentRec."Payment No." := '';
                NewPOpaymentRec.Remaining := Remaining;
                NewPOpaymentRec."Posted Payment Doc No." := '';
                NewPOpaymentRec."Amount To Apply" := 0;
                NewPOpaymentRec."Original Payment" := false;
                NewPOpaymentRec.Paid := false;
                NewPOpaymentRec."Partially Paid" := false;
                NewPOpaymentRec."Payment Posting Date" := 0D;
                NewPOPaymentRec.Insert(true);
            end;
        until POPaymentsRec.Next() = 0;
    end;


    // A procedure to update PO payments lines paid and Posted payment No. fields on posting
    local procedure UpdatePaidAndNos(var POPaymentsRec: Record "PO Payments")
    begin
        if POPaymentsRec.FindSet() then begin
            repeat
                if POPaymentsRec."Amount To Apply" <> 0 then begin
                    POPaymentsRec.Validate("Posted Payment Doc No.", POPaymentsRec."Payment No.");
                    if POPaymentsRec.Remaining <> 0 then
                        POPaymentsRec.Validate("Partially Paid", true)
                    else
                        POPaymentsRec.Validate(Paid, true);
                    POPaymentsRec.Modify(false);
                end;
            until POPaymentsRec.Next() = 0;
        end;
    end;

    procedure UpdatePOPLinesAmount(var Rec: Record "Purchase Line")
    var
        TotalAmInclVAT: Decimal;
        PurLinesRec: Record "Purchase Line";
        PurchOrder: Record "Purchase Header";
        POPaymentsRec: Record "PO Payments";
    begin
        PurchOrder.Get(Rec."Document Type", Rec."Document No.");
        if CheckIfPaymentsArePartiallyOrCompletelyPaid(PurchOrder) then begin
            HandlePartiallyPaidPayments(PurchOrder);
            exit;
        end;
        Clear(POPaymentsRec);
        POPaymentsRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPaymentsRec.SetFilter("Document No.", '=%1', Rec."Document No.");
        if POPaymentsRec.FindSet() then begin
            Clear(PurLinesRec);
            PurLinesRec.SetFilter("Document Type", '=%1', Rec."Document Type");
            PurLinesRec.SetFilter("Document No.", Rec."Document No.");
            PurLinesRec.SetFilter("Line No.", '<>%1', Rec."Line No.");
            if PurLinesRec.FindSet() then begin
                PurLinesRec.CalcSums("Amount Including VAT");
                TotalAmInclVAT := PurLinesRec."Amount Including VAT" + Rec."Amount Including VAT";
            end
            else
                TotalAmInclVAT := Rec."Amount Including VAT";
            repeat
                POPaymentsRec.Validate(Amount, Round((TotalAmInclVAT * POPaymentsRec.Percentage) / 100, 0.01));
                POPaymentsRec.Modify(true);
            until POPaymentsRec.Next() = 0;
        end;
    end;

    local procedure HandlePartiallyPaidPayments(var Rec: Record "Purchase Header")
    var
        PartiallyPaidTotal: Decimal;
        CompletelyPaidTotal: Decimal;
        PaidTotal: Decimal;
        OldTotal: Decimal;
        TotalAmInclVAT: Decimal;
        ScalingFactor: Decimal;
    begin

        if CheckIfAllPaymentsAreEitherPartiallyOrCompletelypaid(Rec) then
            exit;


        TotalAmInclVAT := GetPOAmoountExcludingPurchLine(Rec);

        PartiallyPaidTotal := GetPartiallyPaidPaymentTermsTotalAmountAndUpdateTheirPerc(Rec, TotalAmInclVAT);


        CompletelyPaidTotal := GetPaidPaymentTermsTotalAmountAndUpdateTheirPerc(Rec, TotalAmInclVAT);

        OldTotal := GetOldPOAmountFromPaymentTerms(Rec);

        PaidTotal := PartiallyPaidTotal + CompletelyPaidTotal;

        if OldTotal - PaidTotal <> 0 then
            ScalingFactor := (TotalAmInclVAT - PaidTotal) / (OldTotal - PaidTotal);

        ScaleUnpaidPaymentTerms(Rec, ScalingFactor, TotalAmInclVAT);

        // InsertNewPOPPaymentIfRemainingExists(Rec);
        CheckRemainingAmountInPOP(Rec, TotalAmInclVAT);
    end;


    local procedure CheckRemainingAmountInPOP(var Rec: Record "Purchase Header"; TotalAmInclVAT: Decimal)
    var
        POPaymentsRec: Record "PO Payments";
        Remaining: Decimal;
    begin
        clear(POPaymentsRec);
        POPaymentsRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPaymentsRec.SetFilter("Document No.", Rec."No.");
        POPaymentsRec.SetFilter("Original Payment", '=%1', true);
        POPaymentsRec.CalcSums(Amount);
        Remaining := TotalAmInclVAT - POPaymentsRec.Amount;
        if (Remaining <> 0) and (TotalAmInclVAT * POPaymentsRec.Amount <> 0) then begin
            POPaymentsRec.SetFilter(Paid, '=%1', false);
            POPaymentsRec.SetFilter("Partially Paid", '=%1', false);
            if POPaymentsRec.FindLast() then begin
                POPaymentsRec.Validate(POPaymentsRec.Amount, POPaymentsRec.Amount + Remaining);
                POPaymentsRec.Modify();
            end;
        end;
    end;


    local procedure ScaleUnpaidPaymentTerms(var Rec: Record "Purchase Header"; ScalingFactor: Decimal; TotalAmInclVAT: Decimal)
    var
        POPaymentsRec: Record "PO Payments";
        OldUnpaidPerc: Decimal;
        UnpaidAmountSum: Decimal;
        NewUnpaidPerc: Decimal;
    begin
        if TotalAmInclVAT = 0 then
            exit;

        clear(POPaymentsRec);
        POPaymentsRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPaymentsRec.SetFilter("Document No.", Rec."No.");
        POPaymentsRec.SetFilter("Partially Paid", '=%1', false);
        POPaymentsRec.SetFilter(paid, '=%1', false);
        POPaymentsRec.SetFilter("Original Payment", '=%1', true);

        POPaymentsRec.CalcSums(Percentage);
        OldUnpaidPerc := POPaymentsRec.Percentage;

        POPaymentsRec.CalcSums(Amount);
        UnpaidAmountSum := POPaymentsRec.Amount;

        NewUnpaidPerc := GetUnapdiRemainingPercAfterPercUpdate(Rec);

        if POPaymentsRec.FindSet() then
            repeat
                POPaymentsRec.Validate(Percentage, Round(POPaymentsRec.Percentage * (NewUnpaidPerc / OldUnpaidPerc), 0.01));
                POPaymentsRec.Validate(Amount, Round(TotalAmInclVAT * POPaymentsRec.Percentage / 100, 0.01));
                POPaymentsRec.Modify();
            until POPaymentsRec.Next() = 0;
    end;


    local procedure GetUnapdiRemainingPercAfterPercUpdate(var Rec: Record "Purchase Header"): Decimal
    var
        POPaymentsRec: Record "PO Payments";
        UnpaidRemPerc: Decimal;
    begin
        UnpaidRemPerc := 0;

        clear(POPaymentsRec);
        POPaymentsRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPaymentsRec.SetFilter("Document No.", Rec."No.");
        POPaymentsRec.SetFilter("Partially Paid", '=%1', true);
        POPaymentsRec.SetFilter(Paid, '=%1', false);

        POPaymentsRec.CalcSums(Percentage);
        UnpaidRemPerc += POPaymentsRec.Percentage;

        POPaymentsRec.SetRange("Partially Paid");
        POPaymentsRec.SetFilter(Paid, '=%1', true);
        POPaymentsRec.CalcSums(Percentage);
        UnpaidRemPerc += POPaymentsRec.Percentage;

        exit(100 - UnpaidRemPerc);
    end;


    local procedure GetOldPOAmountFromPaymentTerms(var Rec: Record "Purchase Header"): Decimal
    var
        POPaymentsRec: Record "PO Payments";
    begin
        clear(POPaymentsRec);
        POPaymentsRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPaymentsRec.SetFilter("Document No.", Rec."No.");
        POPaymentsRec.CalcSums(Amount);
        exit(POPaymentsRec.Amount);
    end;

    local procedure GetPaidPaymentTermsTotalAmountAndUpdateTheirPerc(var Rec: Record "Purchase Header"; TotalAmInclVAT: Decimal): Decimal
    var
        POPaymentsRec: Record "PO Payments";
        PaidAmount: Decimal;
    begin
        if TotalAmInclVAT = 0 then
            exit;
        clear(POPaymentsRec);
        POPaymentsRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPaymentsRec.SetFilter("Document No.", Rec."No.");
        POPaymentsRec.SetFilter(Paid, '=%1', true);
        POPaymentsRec.SetFilter("Partially Paid", '=%1', false);
        POPaymentsRec.CalcSums(Amount);
        PaidAmount := POPaymentsRec.Amount;
        if POPaymentsRec.FindSet() then
            repeat
                if TotalAmInclVAT <> 0 then begin
                    POPaymentsRec.Validate(Percentage, Round(POPaymentsRec.Amount / TotalAmInclVAT * 100, 0.01));
                    POPaymentsRec.Modify();
                end;
            until POPaymentsRec.Next() = 0;

        exit(PaidAmount);
    end;

    local procedure GetPartiallyPaidPaymentTermsTotalAmountAndUpdateTheirPerc(var Rec: Record "Purchase Header"; TotalAmInclVAT: Decimal): Decimal
    var
        POPaymentsRec: Record "PO Payments";
        PartiallyPaidAmount: Decimal;
    begin
        clear(POPaymentsRec);
        POPaymentsRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPaymentsRec.SetFilter("Document No.", Rec."No.");
        POPaymentsRec.SetFilter("Partially Paid", '=%1', true);
        POPaymentsRec.SetFilter(Paid, '=%1', false);
        POPaymentsRec.CalcSums(Amount);
        PartiallyPaidAmount := POPaymentsRec.Amount;
        if POPaymentsRec.FindSet() then
            repeat
                if TotalAmInclVAT <> 0 then begin
                    POPaymentsRec.Validate(Percentage, Round((POPaymentsRec.Amount / TotalAmInclVAT) * 100, 0.01));
                    POPaymentsRec.Modify();
                end;
            until POPaymentsRec.Next() = 0;

        exit(PartiallyPaidAmount);
    end;

    local procedure GetPOAmoountExcludingPurchLine(var Rec: Record "Purchase Header"): Decimal
    var
        PurLinesRec: Record "Purchase Line";
    begin
        Clear(PurLinesRec);
        PurLinesRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        PurLinesRec.SetFilter("Document No.", Rec."No.");
        PurLinesRec.CalcSums("Amount Including VAT");
        exit(PurLinesRec."Amount Including VAT");
    end;

    local procedure CheckIfAllPaymentsAreEitherPartiallyOrCompletelypaid(var Rec: Record "Purchase Header"): Boolean
    var
        POPaymentsRec: Record "PO Payments";
    begin
        clear(POPaymentsRec);
        POPaymentsRec.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPaymentsRec.SetFilter("Document No.", Rec."No.");
        POPaymentsRec.SetFilter("Partially Paid", '=%1', false);
        POPaymentsRec.SetFilter(paid, '=%1', false);

        if not POPaymentsRec.FindFirst() then
            exit(true);

        exit(false);
    end;

    procedure CheckIfPaymentsArePartiallyOrCompletelyPaid(var Rec: Record "Purchase Header"): Boolean
    var
        POPayments: Record "PO Payments";
    begin
        clear(POPayments);
        POPayments.SetFilter("Document Type", '=%1', Rec."Document Type");
        POPayments.SetFilter("Document No.", '=%1', Rec."No.");
        POPayments.SetFilter("Partially Paid", '=%1', true);
        if not POPayments.FindFirst() then begin
            POPayments.SetRange("Partially Paid");
            POPayments.SetFilter(Paid, '=%1', true);
            if POPayments.FindFirst() then
                exit(true);
        end else
            exit(true);
        exit(false);
    end;

    local procedure FillPostedDocNo(var PurHeader: Record "Purchase Header")
    var
        POPayments: Record "PO Payments";
    begin
        Clear(POPayments);
        POPayments.SetFilter("Document Type", '=%1', POPayments."Document Type"::Order);
        POPayments.SetFilter("Document No.", '=%1', PurHeader."No.");
        if POPayments.FindSet() then
            repeat
                POPayments.Validate("Posted Doc No.", PurHeader."No.");
                POPayments.Modify();
            until POPayments.Next() = 0;
    end;

    procedure CheckIFDLV(var POPaymentsRec: Record "PO Payments"): Boolean
    var
        PaymentTypeData: Record "Lookup Data";
    begin
        Clear(PaymentTypeData);
        PaymentTypeData.SetFilter(Type, '=%1', PaymentTypeData.Type::"PO Payment Type");
        PaymentTypeData.SetFilter(Code, POPaymentsRec."Payment Type");
        PaymentTypeData.SetFilter("Is Delivery Payment", '=%1', true);
        if PaymentTypeData.FindFirst() then
            exit(true);
        exit(false);
    end;


    local procedure UpdateMaxAvlAmount(PurchHeader: Record "Purchase Header")
    var
        TotalRcvAmount: Decimal;
        POPaymentsRec: Record "PO Payments";
        GenLedSetup: Record "General Ledger Setup";
        TempPOPRec: Record "PO Payments";
        TotalAppliedAmount: Decimal;
        LeftMaxAvAmount: Decimal;
        OriginalPerc: Decimal;
    begin
        TotalRcvAmount := GetTotalRCVAmount(PurchHeader);
        Clear(POPaymentsRec);
        POPaymentsRec.SetFilter("Document Type", '=%1', PurchHeader."Document Type");
        POPaymentsRec.SetFilter("Document No.", '=%1', PurchHeader."No.");
        POPaymentsRec.SetFilter("Posted Payment Doc No.", '=%1', '');
        if POPaymentsRec.FindSet() then begin
            repeat
                TotalAppliedAmount := 0;
                // check if this PO payment is of delivery type, if yes , fill max available amount with rounding to the amount precision in general ledger setup
                if CheckIFDLV(POPaymentsRec) then begin
                    Clear(TempPOPRec);
                    TempPOPRec.SetFilter("Document Type", '=%1', PurchHeader."Document Type");
                    TempPOPRec.SetFilter("Document No.", '=%1', PurchHeader."No.");
                    TempPOPRec.SetFilter("Payment Type", '=%1', POPaymentsRec."Payment Type");
                    TempPOPRec.SetFilter("Original Payment", '=%1', true);
                    if TempPOPRec.FindFirst() then
                        OriginalPerc := TempPOPRec.Percentage;
                    TempPOPRec.SetFilter("Original Payment", '%1|%2', true, false);
                    TempPOPRec.SetFilter("Posted Payment Doc No.", '<>%1', '');
                    TempPOPRec.SetFilter(Reversed, '=%1', false);
                    if TempPOPRec.FindSet() then begin
                        TempPOPRec.CalcSums("Amount To Apply");
                        TotalAppliedAmount := TempPOPRec."Amount To Apply";
                    end;
                    GenLedSetup.Get();
                    LeftMaxAvAmount := Round((OriginalPerc / 100) * TotalRcvAmount - TotalAppliedAmount, GenLedSetup."Amount Rounding Precision");
                    // the already paid delivery type payment terms have a total applied amount larger than the new max available amount.
                    if LeftMaxAvAmount < 0 then
                        Error('You cannot undo this receipt line because posted payment terms with larger applied amount already exist. In order to undo this receipt line, reverse one or more payment requests.');
                    POPaymentsRec.Validate("Max Available Amount", LeftMaxAvAmount);
                    // Reset the amount to apply field without triggering the onvalidate trigger.
                    POPaymentsRec."Amount To Apply" := 0;
                    POPaymentsRec.Modify();
                end;
            until POPaymentsRec.Next() = 0;
        end;
    end;


    // Alaa 23/3/2025
    // A procedure to get the total received amount for a PO
    local procedure GetTotalRCVAmount(var PurHeaderRec: Record "Purchase Header"): Decimal
    var
        PurLineRec: Record "Purchase Line";
        RvcQty: Decimal;
        TotalQty: Integer;
        TotalAmount: Decimal;
    begin
        Clear(PurLineRec);
        PurLineRec.SetFilter("Document Type", '=%1', PurHeaderRec."Document Type");
        PurLineRec.SetFilter("Document No.", PurHeaderRec."No.");
        if PurLineRec.FindSet() then begin
            PurLineRec.CalcSums("Quantity Received");
            RvcQty := PurLineRec."Quantity Received";
            PurLineRec.CalcSums(Quantity);
            TotalQty := PurLineRec.Quantity;
            PurLineRec.CalcSums("Amount Including VAT");
            TotalAmount := PurLineRec."Amount Including VAT";
            exit((RvcQty / TotalQty) * TotalAmount);
        end;
    end;


    var
        Type: Option Insert,Update;

}
