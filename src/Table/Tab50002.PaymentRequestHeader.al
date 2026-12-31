table 50002 "Payment Request Header"
{
    Caption = 'Payment Request Header';
    DataClassification = ToBeClassified;


    fields
    {
        field(1; "No."; Code[20])
        {
            trigger OnValidate();
            begin
                TestStatus;
            end;
        }
        field(2; "Payment Date"; Date)
        {
            trigger OnValidate()
            begin
                TestStatus();
            end;
        }
        field(3; "Vendor No."; Code[20])
        {
            TableRelation = Vendor."No.";
            trigger OnValidate();
            var
                VendorRec: Record Vendor;
            begin
                TestStatus();
                if VendorRec.get("Vendor No.") then begin
                    "Vendor Name" := VendorRec.Name;
                    "Currency Code" := VendorRec."Currency Code";
                end;
                // Alaa 27/3/2025
                // if the changed header have adv pay lines, Display a message that the user should go unapply the related payment terms before changing the vendor
                if (xRec."Vendor No." <> '') and ("Unposted Applied Amount" <> 0) then
                    Error('Please unapply all payment terms related to this payment to be able to change the vendor No.');
            end;
        }
        field(4; "Vendor Name"; text[100])
        {
            // Alaa 10/4/25
            Editable = false;
            DataClassification = ToBeClassified;
        }
        field(5; "Currency Code"; Code[10])
        {
            TableRelation = Currency."Code";
            Editable = false;
            trigger OnValidate()
            begin
                TestStatus();
            end;
        }


        field(6; "Shortcut Dimension 1 Code"; Code[20])
        {
            CaptionClass = '1,2,1';

            TableRelation = "Dimension Value".Code WHERE("Global Dimension No." = CONST(1),
                                                          Blocked = CONST(false));
            trigger OnValidate();
            begin
                TestStatus;
                ValidateShortcutDimCode(1, "Shortcut Dimension 1 Code");
            end;
        }
        field(7; "Shortcut Dimension 2 Code"; Code[20])
        {
            CaptionClass = '1,2,2';
            TableRelation = "Dimension Value".Code WHERE("Global Dimension No." = CONST(2),
                                                          Blocked = CONST(false));

            trigger OnValidate();
            begin
                ValidateShortcutDimCode(2, "Shortcut Dimension 2 Code");
            end;
        }
        field(9; "PPI No."; Code[20])
        {
            TableRelation = "Purch. Inv. Header"."No.";
            Caption = 'Posted Purchase Invoice No.';
        }
        field(10; Status; option)
        {
            OptionMembers = Open,"Pending Approval",Released,Posted;
        }
        field(11; "Total Amount (LCY)"; Decimal)
        {
            FieldClass = FlowField;
            CalcFormula = sum("Payment Request Line"."Amount (LCY)" where("Document No." = field("No.")));
        }
        field(12; "Payment Jrnl Line No."; Integer)
        {
        }
        field(13; "Applied Amount"; Decimal)
        {
            editable = false;
        }
        field(480; "Dimension Set ID"; Integer)
        {
            CaptionML = ENU = 'Dimension Set ID',
                        FRC = 'Code ensemble de dimensions';
            Editable = false;
            TableRelation = "Dimension Set Entry";

            trigger OnLookup();
            begin
                ShowDocDim;
            end;

            trigger OnValidate();
            begin
                DimMgt.UpdateGlobalDimFromDimSetID("Dimension Set ID", "Shortcut Dimension 1 Code", "Shortcut Dimension 2 Code");
            end;
        }
        // Alaa 27/3/2025
        field(15; "Unposted Applied Amount"; Decimal)
        {
            Editable = false;
            Caption = 'Applied Amount (Unposted)';
        }

        field(16; Reversed; Boolean)
        {

        }

        field(17; "Posted Entry No."; Integer)
        {

        }
        field(18; Posted; Boolean)
        {
            Editable = false;
        }
        field(19; "Project No."; Code[20])
        {
            TableRelation = Job;
            DataClassification = ToBeClassified;

            trigger OnValidate()
            var
                DimensionVal: Record "Dimension Value";
            begin
                GenLedSetup.Get();
                if DimensionVal.Get(GenLedSetup."Global Dimension 1 Code", "Project No.") then
                    Validate("Shortcut Dimension 1 Code", DimensionVal.Code);
            end;
        }
        field(20; "Project Manager"; Code[50])
        {
            FieldClass = FlowField;
            CalcFormula = lookup(job."Project Manager" where("No." = field("Project No.")));
        }
        field(21; "Purch. Order No."; Code[20])
        {
            DataClassification = ToBeClassified;
            TableRelation = "Purchase Header"."No." where("Document Type" = filter("Purchase Document Type"::Order), "Buy-from Vendor No." = field("Vendor No."));

            trigger OnValidate()
            var
                PurchHeaderRec: Record "Purchase Header";
            begin
                if PurchHeaderRec.Get(PurchHeaderRec."Document Type"::Order, "Purch. Order No.") then
                    Rec.Validate("Project No.", PurchHeaderRec."Project No.");
            end;
        }
        field(22; "Document Date"; Date)
        {
            DataClassification = ToBeClassified;
        }
        field(23; "Payment Reason"; Text[512])
        {
            DataClassification = ToBeClassified;
        }
    }

    keys
    {
        key(Key1; "No.")
        {
        }
    }

    trigger OnDelete();
    begin
        TestStatus;
        HandlePaymentReqInJournal(GlobalGenType::Delete);
        // Delete applied PO payment terms
        DeleteLinkedPOP();
        DeleteLinkedAdvPayLines();
    end;

    trigger OnInsert()
    begin
        PurchaseSetup.GET();
        UserSetup.GET(USERID);
        TestStatus;
        if "No." = '' then begin
            PurchaseSetup.TESTFIELD(PurchaseSetup."Payment Request Nos.");
            "No." := NoSeriesCodeUnit.GetNextNo(PurchaseSetup."Payment Request Nos.", WORKDATE, true);
        end;
        "Payment Date" := TODAY;
    end;

    procedure GetLastPaymentJournalLineNo(PaymentJrnl: Record "Gen. Journal Line"; BatchName: Code[10])
    begin
        PaymentJrnl.SETFILTER("Journal Batch Name", BatchName);
        PaymentJrnl.SETFILTER("Journal Template Name", 'PAYMENT');
        IF PaymentJrnl.FINDLAST THEN
            PaymentJrnlLineNo := PaymentJrnl."Line No."
        ELSE
            PaymentJrnlLineNo := 0
    end;

    procedure HandlePaymentReqInJournal(GenType: Option Insert,Delete): Boolean
    var
        PaymentJrnlLine: Record "Gen. Journal Line";
        Type: Option Insert,Modify;
        GenJrnlBatch: Record "Gen. Journal Batch";
        Succeded: Boolean;
    begin
        //Create Payment Journal Line For Vendor +
        PurchaseSetup.get();
        GenJrnlBatch.GET('PAYMENT', PurchaseSetup."Adv. Payment Batch Name");

        if GenType = GenType::Delete then begin
            if PaymentJrnlLine.get(GenJrnlBatch."Journal Template Name", GenJrnlBatch."Name", "Payment Jrnl Line No.") and (PaymentJrnlLine."Account Type" = PaymentJrnlLine."Account Type"::Vendor) then begin
                PaymentJrnlLine.Delete();
                Succeded := true;
            end;
            exit(Succeded or HandlePayReqLinesInJournal(GenType));
        end;

        if Type = Type::Insert then begin
            PaymentJrnlLine.Reset();
            PaymentJrnlLine.Init();
            GetLastPaymentJournalLineNo(PaymentJrnlLine, PurchaseSetup."Adv. Payment Batch Name");
            PaymentJrnlLine."Line No." := PaymentJrnlLineNo + 10000;
            PaymentJrnlLine.Validate("Document Type", PaymentJrnlLine."Document Type"::Payment);
            PaymentJrnlLine.Validate("Line No.", PaymentJrnlLineNo + 10000);
            PaymentJrnlLine.Validate("Journal Template Name", 'PAYMENT');
            PaymentJrnlLine.Validate("Journal Batch Name", PurchaseSetup."Adv. Payment Batch Name");
            PaymentJrnlLine.Validate("Document No.", "No.");
            PaymentJrnlLine.Validate("Account Type", PaymentJrnlLine."Account Type"::Vendor);
            PaymentJrnlLine.Validate("Account No.", "Vendor No.");
            PaymentJrnlLine.Validate("Currency Code", "Currency Code");
            if PaymentJrnlLine."Document Date" <> "Document Date" then
                UpdateDocumentDateInPayJournalLine(Rec, "Document Date");
            PaymentJrnlLine.Validate("Posting Date", "Payment Date");
            PaymentJrnlLine.Validate("Shortcut Dimension 1 Code", "Shortcut Dimension 1 Code");
            PaymentJrnlLine.Validate("Shortcut Dimension 2 Code", "Shortcut Dimension 2 Code");

            if ("Applied Amount" <> 0) then
                PaymentJrnlLine.validate("Debit Amount", "Applied Amount")
            else
                // Payments are applied
                PaymentJrnlLine.validate("Debit Amount", "Unposted Applied Amount");


            // Add external doc no as a link between payment journal line and resulted gl entry after post
            PaymentJrnlLine.Validate("External Document No.", Rec."No.");
            PaymentJrnlLine.Insert();

            "Payment Jrnl Line No." := PaymentJrnlLine."Line No.";

            HandlePayReqLinesInJournal(GenType);
            exit(true);
        end;
    end;

    // Update document date in payment journal line after update on Payment Request Header
    procedure UpdateDocumentDateInPayJournalLine(var AdvPaymentHeader: Record "Payment Request Header"; DocumentDate: Date)
    var
        PaymentJrnlLine: Record "Gen. Journal Line";
        AdvPayLine: Record "Payment Request Line";
    begin
        PurchaseSetup.Get();
        Clear(PaymentJrnlLine);
        PaymentJrnlLine.SetFilter("Document Type", '=%1', PaymentJrnlLine."Document Type"::Payment);
        PaymentJrnlLine.SetFilter("Journal Template Name", 'PAYMENT');
        PaymentJrnlLine.SetFilter("Journal Batch Name", PurchaseSetup."Adv. Payment Batch Name");
        // Exclude the payment journal line related to the Payment Request Header and only modify those related to the advanceed payment line
        PaymentJrnlLine.SetFilter("Account Type", '<>%1', PaymentJrnlLine."Account Type"::Vendor);
        Clear(AdvPayLine);
        AdvPayLine.SetFilter("Document No.", '=%1', AdvPaymentHeader."No.");
        if AdvPayLine.FindSet() then
            repeat
                PaymentJrnlLine.SetFilter("Line No.", '=%1', AdvPayLine."Payment Jrnl Line No.");
                if PaymentJrnlLine.FindFirst() then begin
                    PaymentJrnlLine.Validate("Document Date", DocumentDate);
                    PaymentJrnlLine.Modify();
                end;
            until AdvPayLine.Next() = 0;
    end;

    local procedure ValidateShortcutDimCode(FieldNumber: Integer; var ShortcutDimCode: Code[20]);
    var
        OldDimSetID: Integer;
    begin
        OldDimSetID := "Dimension Set ID";
        DimMgt.ValidateShortcutDimValues(FieldNumber, ShortcutDimCode, "Dimension Set ID");
        if "No." <> '' then
            MODIFY;

        if OldDimSetID <> "Dimension Set ID" then begin
            MODIFY;
            if AdvPaymentLinesExists() then
                UpdateAllLineDim("Dimension Set ID", OldDimSetID);
        end;
    end;

    local procedure UpdateAllLineDim(NewParentDimSetID: Integer; OldParentDimSetID: Integer);
    var
        NewDimSetID: Integer;
        i: Integer;
        ShortcutDimCodeArray: array[8] of Code[100];
        GLSetup: Record "General Ledger Setup";
        GLSetupShortcutDimCode: array[8] of Code[50];
        DimSetEntry: Record "Dimension Set Entry";
    begin
        // Update all lines with changed dimensions.
        GLSetup.GET;
        GLSetupShortcutDimCode[1] := GLSetup."Shortcut Dimension 1 Code";
        GLSetupShortcutDimCode[2] := GLSetup."Shortcut Dimension 2 Code";

        if NewParentDimSetID = OldParentDimSetID then
            exit;
        if not CONFIRM(Text051) then
            exit;

        AdvPaymentLines.RESET;
        AdvPaymentLines.SETRANGE("Document No.", "No.");
        AdvPaymentLines.LOCKTABLE;
        if AdvPaymentLines.FIND('-') then
            repeat
                NewDimSetID := DimMgt.GetDeltaDimSetID(AdvPaymentLines."Dimension Set ID", NewParentDimSetID, OldParentDimSetID);
                if AdvPaymentLines."Dimension Set ID" <> NewDimSetID then begin
                    AdvPaymentLines."Dimension Set ID" := NewDimSetID;
                    DimMgt.UpdateGlobalDimFromDimSetID(
                      AdvPaymentLines."Dimension Set ID", AdvPaymentLines."Shortcut Dimension 1 Code", AdvPaymentLines."Shortcut Dimension 2 Code");
                    //IPT + Update Shortcut Dimension
                    for i := 3 to 8 do begin
                        ShortcutDimCodeArray[i] := '';
                        if GLSetupShortcutDimCode[i] <> '' then
                            if DimSetEntry.GET("Dimension Set ID", GLSetupShortcutDimCode[i]) then
                                ShortcutDimCodeArray[i] := DimSetEntry."Dimension Value Code";
                    end;
                    AdvPaymentLines.MODIFY(true);
                end;
            until AdvPaymentLines.NEXT = 0;
    end;


    procedure ShowDocDim();
    var
        OldDimSetID: Integer;
    begin
        OldDimSetID := "Dimension Set ID";
        "Dimension Set ID" :=
          DimMgt.EditDimensionSet(
            "Dimension Set ID", STRSUBSTNO('%1', "No."),
            "Shortcut Dimension 1 Code", "Shortcut Dimension 2 Code");


        if AdvPaymentLinesExists then
            UpdateAllLineDim("Dimension Set ID", OldDimSetID);
    end;

    procedure AdvPaymentLinesExists(): Boolean;
    begin
        AdvPaymentLines.RESET;
        AdvPaymentLines.SETRANGE("Document No.", "No.");
        exit(AdvPaymentLines.FINDFIRST);
    end;


    local procedure TestStatus();
    begin
        TESTFIELD(Status, Status::Open)
    end;


    // A procedure to delete all related payment terms on the delete of Payment Request 
    local procedure DeleteLinkedPOP()
    var
        POPayments: Record "PO Payments";
    begin
        if Status <> Rec.Status::Open then
            Error('This payment request is posted and can''t be deleted, in order to cancel it please reverse the related GL entry.');
        Clear(POPayments);
        POPayments.SetFilter("Payment No.", '=%1', Rec."No.");
        if POPayments.FindSet() then begin
            repeat
                POPayments.Validate("Amount To Apply", 0);
                POPayments.Validate("Payment Posting Date", 0D);
                POPayments.Validate("Payment No.", '');
                POPayments.Modify();
            until POPayments.Next() = 0;
        end;
    end;


    local Procedure DeleteLinkedAdvPayLines()
    var
        AdvPayLineRec: Record "Payment Request Line";
    begin
        Clear(AdvPayLineRec);
        AdvPayLineRec.SetFilter("Document No.", "No.");
        AdvPayLineRec.DeleteAll();
    end;


    local procedure HandlePayReqLinesInJournal(GenType: Option Insert,Delete) Succeded: Boolean
    var
        PayReqLine: Record "Payment Request Line";
    begin
        Succeded := false;
        Clear(PayReqLine);
        PayReqLine.SetFilter("Document No.", "No.");
        if PayReqLine.FindSet() then
            repeat
                Succeded := Succeded or PayReqLine.HandlePayReqLineInJournal(GenType);
            until PayReqLine.Next() = 0;
    end;

    trigger OnModify()
    begin        
    end;


    var
        PaymentJrnlLineNo: Integer;
        PurchaseSetup: Record "Purchases & Payables Setup";
        NoSeriesCodeUnit: Codeunit "No. Series";
        UserSetup: Record "User Setup";
        DimMgt: Codeunit Microsoft.Finance.Dimension.DimensionManagement;
        GlobalGenType: Option Insert,Delete;
        AdvPaymentLines: Record "Payment Request Line";
        Text051: TextConst ENU = 'You may have changed a dimension.\\Do you want to update the lines?';
        GenLedSetup: Record "General Ledger Setup";

}
