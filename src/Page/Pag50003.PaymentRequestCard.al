namespace Alumco.Alumco;
using System.Automation;
using Microsoft.Finance.ReceivablesPayables;
using Microsoft.Finance.GeneralLedger.Posting;
using Microsoft.Finance.GeneralLedger.Ledger;
using System.Security.AccessControl;
using Microsoft.Purchases.Setup;
using Microsoft.Finance.GeneralLedger.Journal;

page 50003 "Payment Request Card"
{
    PageType = Document;
    Caption = 'Payment Request Card';
    SourceTable = "Payment Request Header";
    ApplicationArea = All;


    layout
    {
        area(Content)
        {
            group(General)
            {
                field("No."; Rec."No.") { ApplicationArea = All; }
                field("Document Date"; Rec."Document Date") { ApplicationArea = All; }
                field("Vendor No."; Rec."Vendor No.") { ApplicationArea = all; }
                field("Vendor Name"; Rec."Vendor Name") { ApplicationArea = all; }
                field("Currency Code"; Rec."Currency Code") { ApplicationArea = All; }
                field("Payment Date"; Rec."Payment Date") { ApplicationArea = All; }
                field(Status; Rec.Status) { ApplicationArea = all; }
                field("Shortcut Dimension 1 Code"; Rec."Shortcut Dimension 1 Code") { ApplicationArea = All; }
                field("Shortcut Dimension 2 Code"; Rec."Shortcut Dimension 2 Code") { ApplicationArea = All; }
                field("Applied Amount"; Rec."Applied Amount") { ApplicationArea = All; }


                field("Unposted Applied Amount"; Rec."Unposted Applied Amount")
                {
                    ApplicationArea = All;
                    Editable = false;
                }

                field(Reversed; Rec.Reversed)
                {
                    ApplicationArea = All;
                    Editable = false;
                }
                field("Project No."; Rec."Project No.") { ApplicationArea = All; ShowMandatory = true; }
                field("Project Manager"; Rec."Project Manager") { ApplicationArea = All; }

                field("Purch. Order No."; Rec."Purch. Order No.")
                {
                    ApplicationArea = All;
                    trigger OnValidate()
                    var
                        MyAdvPayLine: Record "Payment Request Line";
                        PoPayments: Record "PO Payments";
                    begin
                        // Handle update of lines in case Purchase Order No. is to be changed
                        if Rec."Purch. Order No." <> xRec."Purch. Order No." then begin
                            clear(MyAdvPayLine);
                            MyAdvPayLine.SetFilter("Document No.", '=%1', Rec."No.");
                            if MyAdvPayLine.Count() <> 0 then
                                if not Confirm('In order to change the Purchase Order No., all lines will be deleted. Are you sure you want to continue?', false) then
                                    Error('')
                                else begin
                                    MyAdvPayLine.DeleteAll();
                                    clear(PoPayments);
                                    PoPayments.SetFilter("Payment No.", '=%1', Rec."No.");
                                    PoPayments.ModifyAll("Amount To Apply", 0);
                                end;
                        end;
                    end;

                }

                field(SystemCreatedBy; Rec.SystemCreatedBy) { ApplicationArea = All; Visible = false; }
                field("Created By"; "Created By") { ApplicationArea = All; Editable = false; }
                field(SystemCreatedAt; Rec.SystemCreatedAt) { ApplicationArea = All; }
                field(SystemModifiedBy; Rec.SystemModifiedBy)
                {
                    ApplicationArea = All;
                    Visible = false;
                }
                field("Modified By"; "Modified By") { ApplicationArea = All; Editable = false; }
                field(SystemModifiedAt; Rec.SystemModifiedAt) { ApplicationArea = All; }

                field(Posted; Rec.Posted) { ApplicationArea = All; }

                field("Payment Reason"; Rec."Payment Reason")
                {
                    ApplicationArea = All;
                    MultiLine = true;
                }
            }
            part("Payment Request Subform"; "Payment Request Subform")
            {
                ApplicationArea = Basic, Suite;
                SubPageLink = "Document No." = field("No.");
            }

        }

    }

    actions
    {
        area(Processing)
        {
            // action(Attach)
            // {

            // }
            // action(Reject)
            // {

            // }
            group(Status21)
            {
                Caption = 'Status';
                action(Release)
                {
                    ApplicationArea = Suite;
                    Caption = 'Re&lease';
                    Enabled = Rec.Status <> Rec.Status::Released;
                    Image = ReleaseDoc;
                    ShortCutKey = 'Ctrl+F9';
                    ToolTip = 'Release the document to the next stage of processing. You must reopen the document before you can make changes to it.';

                    trigger OnAction()
                    var
                        EventsCodeunit: Codeunit "PO Payments Codeunit";
                    begin
                        Rec.Validate(Status, Rec.Status::Released);
                        Rec.Modify();
                    end;
                }
                action(Reopen)
                {
                    ApplicationArea = Basic, Suite;
                    Caption = 'Re&open';
                    Enabled = Rec.Status <> Rec.Status::Open;
                    Image = ReOpen;
                    ToolTip = 'Reopen the document to change it after it has been approved. Approved documents have the Released status and must be opened before they can be changed.';

                    trigger OnAction()
                    begin
                        Rec.Validate(Status, Rec.Status::Open);
                        Rec.Modify();
                    end;
                }
            }
            group(Approvals)
            {
                action(ApprovalsList)
                {
                    AccessByPermission = TableData "Approval Entry" = R;
                    ApplicationArea = Suite;
                    Caption = 'Approvals';
                    Image = Approvals;
                    ToolTip = 'View a list of the records that are waiting to be approved. For example, you can see who requested the record to be approved, when it was sent, and when it is due to be approved.';

                    trigger OnAction()
                    var
                        ApprovalsMgmt: Codeunit "Approvals Mgmt.";
                        ApprovalDocType: Enum "Approval Document Type";
                    begin
                        ApprovalsMgmt.RunWorkflowEntriesPage(Rec.RecordId(), DATABASE::"Payment Request Header", ApprovalDocType::" ", Rec."No.");
                    end;
                }
            }
            action(ApplyEntries)
            {
                ApplicationArea = all;
                Caption = 'Apply Entries';
                Image = ApplyEntries;
                Enabled = Applied <> Applied::Payments;
                trigger OnAction()
                var
                    CUGenJnlApply: Codeunit "Gen. Jnl.-Apply";
                begin
                    PurchSetup.Get();
                    PaymentJrnlLines.Reset();
                    PaymentJrnlLines.SetFilter("Journal Template Name", 'PAYMENT');
                    PaymentJrnlLines.SetFilter("Journal Batch Name", PurchSetup."Adv. Payment Batch Name");
                    PaymentJrnlLines.SetFilter("Document No.", Rec."No.");
                    PaymentJrnlLines.SetRange("Account Type", PaymentJrnlLines."Account Type"::Vendor);
                    PaymentJrnlLines.SetRange("Account No.", Rec."Vendor No.");
                    if PaymentJrnlLines.FindSet() then
                        repeat
                            CUGenJnlApply.Run(PaymentJrnlLines);
                        until PaymentJrnlLines.Next() = 0;
                end;
            }
            action("Preview Post")
            {
                ApplicationArea = all;
                Caption = 'Preview P&ost';
                Image = PostOrder;
                Enabled = Rec.Status = Rec.Status::Released;
                ShortCutKey = 'F9';
                ToolTip = 'Preview posting the amounts and quantities to the related accounts in your company books.';

                trigger OnAction()
                var
                    POPaymentsRec: Record "PO Payments";
                    TempPOPaymentsRec: Record "PO Payments";
                    GLEntry: Record "G/L Entry";
                    PaymentNoInGLEntry: Code[20];
                    PaymentJrnlLines2: Record "Gen. Journal Line";
                begin
                    Rec.HandlePaymentReqInJournal(GlobalGenType::Insert);
                    Commit();

                    if not PreviewPostJournal() then
                        Rec.HandlePaymentReqInJournal(GlobalGenType::Delete);
                end;
            }
            action(Post)
            {
                ApplicationArea = all;
                Caption = 'P&ost';
                Image = PostOrder;
                Enabled = Rec.Status = Rec.Status::Released;
                ShortCutKey = 'F9';
                ToolTip = 'Finalize the document or journal by posting the amounts and quantities to the related accounts in your company books.';

                trigger OnAction()
                var
                    POPaymentsRec: Record "PO Payments";
                    TempPOPaymentsRec: Record "PO Payments";
                    GLEntry: Record "G/L Entry";
                    PaymentNoInGLEntry: Code[20];
                    PaymentJrnlLines2: Record "Gen. Journal Line";
                begin
                    Rec.HandlePaymentReqInJournal(GlobalGenType::Insert);

                    PostJournal();

                    //If posted successfully then update document
                    if not Rec.HandlePaymentReqInJournal(GlobalGenType::Delete) then
                        UpdateDocumentAfterSuccessfulPost();
                end;
            }
            action(Dimensions)
            {
                ApplicationArea = All;
                Image = Dimensions;
                trigger OnAction()
                begin
                    Rec.ShowDocDim;
                    CurrPage.SAVERECORD;
                end;
            }
        }
        area(Reporting)
        {
            action("Request Payment")
            {
                ApplicationArea = All;
                Image = Payment;

                trigger OnAction()
                var
                    PmtRqstHdr: Record "Payment Request Header";
                begin
                    Clear(PmtRqstHdr);
                    if PmtRqstHdr.Get(Rec."No.") then begin
                        CurrPage.SetSelectionFilter(PmtRqstHdr);
                        Report.Run(Report::"Request For Payment", true, false, PmtRqstHdr);
                    end;
                end;
            }
        }
    }

    trigger OnAfterGetRecord()
    var
        ApplyPOPaymentsCard: Page "PO Payments Application Card";
        AdvPaymentHeadRec: Record "Payment Request Header";
    begin
        Rec.CalcFields("Total Amount (LCY)");
        if Rec."Applied Amount" <> 0 then
            Applied := Applied::Entries
        else if Rec."Unposted Applied Amount" <> 0 then
            Applied := Applied::Payments
        else
            Applied := Applied::None;
    end;


    trigger OnOpenPage()
    var
        UserRec: Record User;
        EventsCodeUnit: Codeunit "PO Payments Codeunit";
    begin
        Applied := Applied::None;
        if Rec.Posted then
            CurrPage.Editable := false;
        // Fill modified by name field using modified by GUID
        if UserRec.Get(Rec.SystemCreatedBy) then
            "Created By" := UserRec."User Name";
        EventsCodeUnit.SetModifiedByUser("Modified By", Rec.SystemModifiedBy);

    end;

    [TryFunction]
    local procedure PostJournal()
    var
        PaymentJrnlLines2: Record "Gen. Journal Line";
    begin
        // post to general journal
        if Applied = Applied::None then
            Error('You Should apply a payment or entry before posting');

        PurchSetup.Get();
        PaymentJrnlLines.Reset();
        PaymentJrnlLines.SetFilter("Journal Template Name", 'PAYMENT');
        PaymentJrnlLines.SetFilter("Journal Batch Name", PurchSetup."Adv. Payment Batch Name");
        PaymentJrnlLines.SetFilter("Document No.", Rec."No.");
        Clear(PaymentJrnlLines2);
        PaymentJrnlLines2.CopyFilters(PaymentJrnlLines);
        if PaymentJrnlLines.FindSet() then
            PaymentJrnlLines.SendToPosting(Codeunit::"Gen. Jnl.-Post")
        else
            Error('This Doc is Already Posted!');
    end;


    [TryFunction]
    local procedure PreviewPostJournal()
    var
        PaymentJrnlLines2: Record "Gen. Journal Line";
    begin
        // preview post to general journal
        if Applied = Applied::None then
            Error('You Should apply a payment or entry before posting');
        PurchSetup.Get();
        PaymentJrnlLines.Reset();
        PaymentJrnlLines.SetFilter("Journal Template Name", 'PAYMENT');
        PaymentJrnlLines.SetFilter("Journal Batch Name", PurchSetup."Adv. Payment Batch Name");
        PaymentJrnlLines.SetFilter("Document No.", Rec."No.");
        Clear(PaymentJrnlLines2);
        PaymentJrnlLines2.CopyFilters(PaymentJrnlLines);
        if PaymentJrnlLines.FindSet() then begin
            GenJnlPostCodeunit.Preview(PaymentJrnlLines);
        end
        else
            Error('This Doc is Already Posted!');
    end;


    trigger OnModifyRecord(): Boolean
    begin
        Rec.Modify(true);
    end;

    // A proc to check if the current payment request is posted
    procedure CheckIfPosted(var AdvPayheader: Record "Payment Request Header"): Boolean
    var
        PaymentJrnlLines: Record "Gen. Journal Line";
    begin
        Clear(PaymentJrnlLines);
        PaymentJrnlLines.SetFilter("Journal Template Name", 'PAYMENT');
        PaymentJrnlLines.SetFilter("Journal Batch Name", PurchSetup."Adv. Payment Batch Name");
        PaymentJrnlLines.SetFilter("Document No.", AdvPayheader."No.");
        if PaymentJrnlLines.FindSet() then
            exit(false);
        exit(true);
    end;

    local procedure UpdateDocumentAfterSuccessfulPost()
    var
        GLEntry: Record "G/L Entry";
    begin
        // fill posted entry no in posted payment request as the entry no of the resulted gl entry if its found
        clear(GLEntry);
        GLEntry.SetFilter("Document No.", '=%1', Rec."No.");
        GLEntry.SetFilter("Source Type", '=%1', GLEntry."Source Type"::Vendor);
        if GLEntry.FindFirst() then
            Rec.Validate("Posted Entry No.", GLEntry."Entry No.");
        Rec.Validate(Status, Rec.Status::Posted);
        Rec.Validate(Posted, true);
        Rec.Modify();
    end;



    var
        PaymentJrnlLines: Record "Gen. Journal Line";
        PurchSetup: Record "Purchases & Payables Setup";
        // variable for specifiying the type of application on the payment request
        Applied: Option None,Entries,Payments;
        "Created By": Text[100];
        "Modified By": Text[100];
        GenJnlPostCodeunit: Codeunit "Gen. Jnl.-Post";
        GlobalGenType: Option Insert,Delete;


}
