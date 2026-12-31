table 50003 "Payment Request Line"
{
    Caption = 'Payment Request Line';
    DataClassification = ToBeClassified;

    fields
    {
        field(1; "Document No."; Code[20])
        {
            TableRelation = "Payment Request Header"."No.";
            Caption = 'Document No.';
        }
        field(2; "Line No."; Integer)
        {
            Caption = 'Line No.';

        }
        field(3; "Account Type"; Option)
        {
            OptionMembers = " ","G/L Account","Bank Account";
            Caption = 'Account Type';
            trigger OnValidate()
            begin
                "Account No." := '';
                "Account Description" := '';
            end;
        }
        field(4; "Account No."; code[20])
        {
            TableRelation = if ("Account Type" = const("G/L Account")) "G/L Account" where("Account Type" = const(Posting), "Direct Posting" = const(true),
                                                                                          Blocked = const(false))
            else if ("Account Type" = const("Bank Account")) "Bank Account";
            Caption = 'Account No.';
            trigger OnValidate()
            var
                GLAccountRec: Record "G/L Account";
                BankAccountRec: Record "Bank Account";
                CurrExchRate: Record "Currency Exchange Rate";
            begin
                if "Account No." = '' then
                    "Account Description" := '' else
                    IF "Account Type" = "Account Type"::"G/L Account" THEN BEGIN
                        if GLAccountRec.Get("Account No.") THEN
                            "Account Description" := GLAccountRec.Name;
                    END ELSE IF "Account Type" = "Account Type"::"Bank Account" THEN BEGIN
                        if BankAccountRec.Get("Account No.") THEN begin
                            "Account Description" := BankAccountRec.Name;
                            "Currency Code" := BankAccountRec."Currency Code";
                        end;
                    END;
                // Note:
                // Always taking in account the system currency, ignoring both the PO and the vendor currencies.
                if "Currency Code" <> '' then
                    Amount := Round(CurrExchRate.ExchangeAmtLCYToFCY(AdvPaymentHeader."Payment Date", "Currency Code", "Amount", CurrExchRate.ExchangeRate(AdvPaymentHeader."Payment Date", "Currency Code")))
                else
                    Amount := "Amount (LCY)";
            end;
        }
        field(5; "Account Description"; Text[100])
        {
            Caption = 'Account Description';
        }
        field(6; "Currency Code"; code[20])
        {
            TableRelation = Currency."Code";
            Caption = 'Currency Code';
            Editable = false;
            trigger OnValidate()
            var
                BankAccount: Record "Bank Account";
            begin
                TestStatusOpen();
                if "Currency Code" <> xRec."Currency Code" then begin
                    Amount := 0;
                    "Amount (LCY)" := 0;
                end;
                if "Account Type" = "Account Type"::"Bank Account" then begin
                    BankAccount.Get("Account No.");
                    if "Currency Code" <> BankAccount."Currency Code" then
                        ERROR('Currency Code of Bank Account is different from the Currency Code of the Payment Line');
                end;
            end;
        }
        field(7; Amount; Decimal)
        {
            DataClassification = ToBeClassified;
            Caption = 'Amount';
            trigger OnValidate()
            begin
                TestStatusOpen();
            end;
        }
        field(8; "Amount (LCY)"; Decimal)
        {
            Editable = false;
            Caption = 'Amount (LCY)';

            trigger OnValidate()
            var
                GLSetup: Record "General Ledger Setup";
                CurrExchRate: Record "Currency Exchange Rate";
            begin
                GLSetup.Get();
                if "Currency Code" <> '' then
                    "Amount" := Round(CurrExchRate.ExchangeAmtLCYToFCY(AdvPaymentHeader."Payment Date", "Currency Code", "Amount (LCY)", CurrExchRate.ExchangeRate(AdvPaymentHeader."Payment Date", "Currency Code")))
                else
                    "Amount" := "Amount (LCY)";
            end;
        }
        field(9; "Total Amount (LCY)"; Decimal)
        {
            Editable = false;
            Caption = 'Total Amount (LCY)';
        }
        field(11; "Shortcut Dimension 1 Code"; Code[20])
        {
            CaptionClass = '1,1,1';
            TableRelation = "Dimension Value".Code WHERE("Global Dimension No." = CONST(1));
            Caption = 'Shortcut Dimension 1 Code';

            trigger OnValidate();
            begin
                TestStatusOpen;
                ValidateShortcutDimCode(1, "Shortcut Dimension 1 Code");
            end;
        }
        field(12; "Shortcut Dimension 2 Code"; Code[20])
        {
            CaptionClass = '1,1,2';
            TableRelation = "Dimension Value".Code WHERE("Global Dimension No." = CONST(2));
            Caption = 'Shortcut Dimension 2 Code';

            trigger OnValidate();
            begin
                TestStatusOpen;
                ValidateShortcutDimCode(2, "Shortcut Dimension 2 Code");
            end;
        }

        field(13; "Payment Jrnl Line No."; Integer)
        {
            DataClassification = ToBeClassified;
            Caption = 'Payment Jrnl Line No.';
        }


        field(480; "Dimension Set ID"; Integer)
        {

            TableRelation = "Dimension Set Entry";
            Caption = 'Dimension Set ID';

            trigger OnLookup();
            begin
                ShowDimensions;
            end;
        }

        field(14; "Payment Type"; Code[20])
        {
            TableRelation = "Lookup Data".Code where(Type = const("PO Payment Type"));
            NotBlank = true;
            Caption = 'Payment Type';
        }

    }

    keys
    {
        key(Key1; "Document No.", "Line No.")
        {
            SumIndexFields = "Amount (LCY)";
        }

    }

    fieldgroups
    {
        fieldgroup(DropDown; "Document No.")
        {
        }
    }

    trigger OnModify()
    BEGIN
        GetPaymentHeader();
    END;

    trigger OnDelete();
    begin
        TestStatusOpen();
        HandlePayReqLineInJournal(GlobalGenType::Delete);
    end;

    trigger OnInsert()
    begin
        TestStatusOpen;
    end;

    procedure FillDimensionsandPaymentJrnLineNo(var CurrRec: Record "Payment Request Line")
    begin
        GetPaymentHeader();
        //Insert Dimension From Header +
        CurrRec.Validate("Shortcut Dimension 1 Code", AdvPaymentHeader."Shortcut Dimension 1 Code");
        CurrRec.Validate("Shortcut Dimension 2 Code", AdvPaymentHeader."Shortcut Dimension 2 Code");
        CurrRec.Validate("Dimension Set ID", AdvPaymentHeader."Dimension Set ID");
        //Insert Dimension From Header -
        CurrRec.Modify();
    end;

    procedure HandlePayReqLineInJournal(GenType: Option Insert,Delete): Boolean
    var
        PaymentJrnlLine: Record "Gen. Journal Line";
        GenJrnlBatch: Record "Gen. Journal Batch";
        PurchaseSetup: Record "Purchases & Payables Setup";
        VendorAmountLCY: Decimal;
        Type: Option Insert,Modify;
    begin
        AdvPaymentHeader.Get("Document No.");
        //Create Payment Journal Line For Vendor +
        PurchaseSetup.Get();
        GenJrnlBatch.GET('PAYMENT', PurchaseSetup."Adv. Payment Batch Name");

        if GenType = GenType::Delete then begin
            if PaymentJrnlLine.get(GenJrnlBatch."Journal Template Name", GenJrnlBatch."Name", "Payment Jrnl Line No.") and (PaymentJrnlLine."Account Type" <> PaymentJrnlLine."Account Type"::Vendor) then begin
                PaymentJrnlLine.Delete();
                exit(true);
            end;
            exit;
        end;

        if Type = Type::Insert then begin
            PaymentJrnlLine.Reset();
            PaymentJrnlLine.Init();
            GetLastPaymentJournalLineNo(PaymentJrnlLine, PurchaseSetup."Adv. Payment Batch Name");
            PaymentJrnlLine."Line No." := PaymentJrnlLineNo + 10000;
            PaymentJrnlLine.Validate("Document Type", PaymentJrnlLine."Document Type"::Payment);
            PaymentJrnlLine.Validate("Journal Template Name", 'PAYMENT');
            PaymentJrnlLine.Validate("Journal Batch Name", PurchaseSetup."Adv. Payment Batch Name");
            // Modified by Alaa 21/3/2025
            if not AdvPaymentHeader.IsEmpty then begin
                PaymentJrnlLine.Validate("Document No.", AdvPaymentHeader."No.");
                PaymentJrnlLine.Validate("Posting Date", AdvPaymentHeader."Payment Date");
                PaymentJrnlLine.Validate("Document Date", AdvPaymentHeader."Document Date");
            end;
            // Alaa 19/3/2025
            // Add external doc no as a link between payment journal line and resulted gl entry after post
            PaymentJrnlLine.Validate("External Document No.", AdvPaymentHeader."No.");

            if "Account Type" = "Account Type"::"G/L Account" then
                PaymentJrnlLine.Validate("Account Type", PaymentJrnlLine."Account Type"::"G/L Account")
            else if "Account Type" = "Account Type"::"Bank Account" then
                PaymentJrnlLine.Validate("Account Type", PaymentJrnlLine."Account Type"::"Bank Account");

            PaymentJrnlLine.Validate("Account No.", "Account No.");
            PaymentJrnlLine.Validate("Amount", (Amount) * -1);
            PaymentJrnlLine.Validate("Amount (LCY)", "Amount (LCY)" * -1);
            PaymentJrnlLine.Validate("Shortcut Dimension 1 Code", "Shortcut Dimension 1 Code");
            PaymentJrnlLine.Validate("Shortcut Dimension 2 Code", "Shortcut Dimension 2 Code");
            PaymentJrnlLine.Insert();

            "Payment Jrnl Line No." := PaymentJrnlLine."Line No.";
            Modify();

        end;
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

    procedure TestStatusOpen();
    begin
        GetPaymentHeader;
        AdvPaymentHeader.TESTFIELD(Status, AdvPaymentHeader.Status::Open)
    end;

    local procedure GetPaymentHeader();
    begin
        TESTFIELD("Document No.");
        AdvPaymentHeader.GET("Document No.");
    end;

    procedure ShowDimensions();
    var
        DimMgt: Codeunit Microsoft.Finance.Dimension.DimensionManagement;
    begin
        DimMgt.ShowDimensionSet("Dimension Set ID", STRSUBSTNO('%1 %2', TABLECAPTION, "Document No."));
    end;

    local procedure ValidateShortcutDimCode(FieldNumber: Integer; VAR ShortcutDimCode: Code[20])
    begin
        DimMgt.ValidateShortcutDimValues(FieldNumber, ShortcutDimCode, "Dimension Set ID");
    end;



    var
        PaymentJrnlLineNo: Integer;

        DimMgt: Codeunit Microsoft.Finance.Dimension.DimensionManagement;

        AdvPaymentHeader: Record "Payment Request Header";

        GlobalGenType: Option Insert,Delete;

}
