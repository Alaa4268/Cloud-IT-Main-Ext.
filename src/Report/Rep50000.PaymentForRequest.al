namespace Alumco.Alumco;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Purchases.Vendor;
using System.Automation;
using System.Security.User;
using System.Security.AccessControl;
using Microsoft.Purchases.Document;
using Microsoft.Projects.Project.Job;
using Microsoft.Foundation.Company;

report 50000 "Request For Payment"
{
    DefaultLayout = RDLC;
    RDLCLayout = './Layouts/AlumcoPaymentRequest.rdl';
    Caption = 'Request For Payment';
    dataset
    {
        dataitem(PaymentReqHdr; "Payment Request Header")
        {
            RequestFilterFields = "No.";
            column(CompInfo_Name; CompInfo.Name) { }
            column(CompInfo_Picture; CompInfo.Picture) { }
            column(No_PayReq; "No.")
            {
            }
            column(PaymentDate_PayReq; "Payment Date")
            {
            }
            column(VendorNo_PayReq; "Vendor No.")
            {
            }
            column(VendorName_PayReq; "Vendor Name")
            {
            }
            column(CurrencyCode_PayReq; "Currency Code")
            {
            }
            column(Posted_PayReq; Posted)
            {
            }
            column(Reversed_PayReq; Reversed)
            {
            }
            column(ShortcutDimension1Code_PayReq; "Shortcut Dimension 1 Code")
            {
            }
            column(ShortcutDimension2Code_PayReq; "Shortcut Dimension 2 Code")
            {
            }
            column(ProjectNo_PayReq; "Project No.")
            {
            }
            column(PurchOrderNo_PayReq; "Purch. Order No.")
            {
            }
            column(UnpostedAppliedAmount_PayReq; "Unposted Applied Amount")
            {
            }
            column(Status_PayReq; Status)
            {
            }
            column(TotalAmountLCY_PayReq; "Total Amount (LCY)")
            {
            }
            column(Payment_Reason; "Payment Reason") { }
            column(ProjectName; ProjectName) { }
            column(VendPhoneNo; VendPhoneNo) { }
            column(VendMobileNo; VendMobileNo) { }
            column(VendAddress; VendAddress) { }
            column(CurrencyCode; CurrencyCode) { }
            column(PrepareBy; PrepareBy) { }
            column(OrigPOAmt; OrigPOAmt) { }
            column(VatPer; VatPer) { }
            column(AmtPrevPaidIncVat; AmtPrevPaidIncVat) { }
            column(AmtTxtWord; Amttxt[1]) { }
            column(AmtTxtCurr; Amttxt[2]) { }
            column(AmttoApply; AmttoApply) { }
            column(Cnt; Cnt) { }
            dataitem("Payment Request Line"; "Payment Request Line")
            {
                DataItemLink = "Document No." = field("No.");

                column(Payment_Type; "Payment Type") { }
                column(Account_Type; "Account Type") { }
                column(Account_No_; "Account No.") { }
                column(Account_Description; "Account Description") { }
                column(Currency_Code; "Currency Code") { }
                column(Amount; Amount) { }
                column(Amount_LCY_; "Amount (LCY)") { }
                column(Shortcut_Dimension_1_Code; "Shortcut Dimension 1 Code") { }
                column(Shortcut_Dimension_2_Code; "Shortcut Dimension 2 Code") { }
            }
            dataitem("PO Payments"; "PO Payments")
            {
                DataItemLink = "Document No." = field("Purch. Order No.");//, "Payment No." = field("No.");
                DataItemTableView = where("Original Payment" = filter(true));

                column(LineNo_POPay; "Line No.") { }
                column(Payment_No_; "Payment No.") { }
                column(PaymentType_POPay; "Payment Type") { }
                column(PaymentPostingDate_POPay; "Payment Posting Date") { }
                column(Percentage_POPay; Percentage) { }
                column(PaymentTerm_POPay; "Payment Term") { }
                column(CurrCode_POPay; "Curr. Code") { }
                column(Amount_POPay; Amount) { }
                column(AmountLCY_POPay; "Amount (LCY)") { }
                column(AmountToApply_POPay; "Amount To Apply") { }
                column(Remaining_POPay; Remaining) { }
                column(Paid_POPay; Paid) { }
                column(PartiallyPaid_POPay; "Partially Paid") { }
                column(Reversed_POPay; Reversed) { }
                column(Original_Payment; "Original Payment") { }

                trigger OnAfterGetRecord()
                var
                    POPayments: Record "PO Payments";
                begin
                    Clear(POPayments);
                    POPayments.SetFilter("Payment No.", PaymentReqHdr."No.");
                    IF POPayments.FindSet() then
                        AmttoApply := POPayments."Amount To Apply";

                    if PaymentReqHdr."Currency Code" = '' then
                        AmounttoText.FormatNoText(Amttxt, Abs(AmttoApply), GLSetup."LCY Code")
                    else
                        AmounttoText.FormatNoText(Amttxt, Abs(AmttoApply), PaymentReqHdr."Currency Code");

                end;
            }
            trigger OnAfterGetRecord()
            var
                VendorRec: Record Vendor;
                JobRec: Record Job;
                PurchaseHeader: Record "Purchase Header";
                PayReqHdrCnt: Record "Payment Request Header";
            begin
                clear(PayReqHdrCnt);
                PayReqHdrCnt.SetFilter("Purch. Order No.", PaymentReqHdr."Purch. Order No.");
                PayReqHdrCnt.SetFilter("No.", '<=%1', PaymentReqHdr."No.");
                Cnt := PayReqHdrCnt.Count();

                Clear(PurchaseHeader);
                PurchaseHeader.SetRange("Document Type", PurchaseHeader."Document Type"::Order);
                PurchaseHeader.SetFilter("No.", '=%1', PaymentReqHdr."Purch. Order No.");
                if PurchaseHeader.FindSet() then begin
                    PurchaseHeader.CalcFields(Amount, "Amount Including VAT");
                    OrigPOAmt := PurchaseHeader.Amount;
                    if PurchaseHeader.Amount <> PurchaseHeader."Amount Including VAT" then
                        VatPer := Round(PurchaseHeader."Amount Including VAT" / PurchaseHeader.Amount, 0.01)
                    else
                        VatPer := 0;
                end;

                Clear(VendorRec);
                if VendorRec.Get(PaymentReqHdr."Vendor No.") then begin
                    VendPhoneNo := VendorRec."Phone No.";
                    VendMobileNo := VendorRec."Mobile Phone No.";
                    VendAddress := VendorRec.Address;
                end;

                CurrencyCode := '';
                if PaymentReqHdr."Currency Code" = '' then
                    CurrencyCode := GLSetup."LCY Code"
                else
                    CurrencyCode := PaymentReqHdr."Currency Code";

                ProjectName := '';
                Clear(JobRec);
                if JobRec.Get(PaymentReqHdr."Project No.") then
                    ProjectName := JobRec.Description;

                if PaymentReqHdr.Status <> PaymentReqHdr.Status::Open then begin
                    PrepareBy := GetCreatedByUserName(PaymentReqHdr.SystemCreatedBy);
                    UserSetupPreparedBy.Get(PrepareBy);
                    //PrepareBy := UserSetupPreparedBy."User ID";
                    GetApprovedSignature(PaymentReqHdr, 1, Approval1UserID, UserSetup1);
                    GetApprovedSignature(PaymentReqHdr, 2, Approval2UserID, UserSetup2);
                    GetApprovedSignature(PaymentReqHdr, 3, Approval3UserID, UserSetup3);
                    GetApprovedSignature(PaymentReqHdr, 4, Approval4UserID, UserSetup4);
                end;

            end;


            trigger OnPreDataItem()
            var
                POPayments: Record "PO Payments";
                PayReqHdrFilter: Text;
                paymentReqHeader: Record "Payment Request Header";
            begin
                paymentReqHeader.CopyFilters(PaymentReqHdr);
                if paymentReqHeader.FindFirst() then begin
                    clear(POPayments);
                    POPayments.SetFilter("Document No.", '=%1', paymentReqHeader."Purch. Order No.");
                    POPayments.SetFilter("Payment No.", '<%1', paymentReqHeader."No.");
                    POPayments.SetFilter(Paid, '=%1', true);

                    POPayments.CalcSums("Amount To Apply");
                    AmtPrevPaidIncVat := POPayments."Amount To Apply";

                    POPayments.SetRange(Paid);
                    POPayments.SetFilter("Partially Paid", '=%1', true);
                    POPayments.CalcSums("Amount To Apply");
                    AmtPrevPaidIncVat += POPayments."Amount To Apply";
                end;
            end;
        }
    }
    requestpage
    {
        layout
        {
            area(Content)
            {
                group(GroupName)
                {
                }
            }
        }
        actions
        {
            area(Processing)
            {
            }
        }
    }

    trigger OnInitReport()
    var
        myInt: Integer;
    begin
        GLSetup.Get();
        CompInfo.Get();
        CompInfo.CalcFields(Picture);
    end;

    trigger OnPreReport()
    begin
        if PaymentReqHdr.GetFilter("No.") = '' then
            Error('You must specify a Payment Request Header No. Filter!');
    end;



    var
        GLSetup: Record "General Ledger Setup";
        CompInfo: Record "Company Information";
        ProjectName: Text[200];
        AmounttoText: Codeunit AmounttoText;
        Amttxt: array[2] of Text[100];
        CurrencyCode: Code[10];
        VendPhoneNo: Text[100];
        VendMobileNo: Text[100];
        VendAddress: Text[100];
        UserSetupPreparedBy: Record "User Setup";
        UserSetup1: Record "User Setup";
        UserSetup2: Record "User Setup";
        UserSetup3: Record "User Setup";
        UserSetup4: Record "User Setup";
        PrepareBy: Code[50];
        Approval1UserID: Code[50];
        Approval2UserID: Code[50];
        Approval3UserID: Code[50];
        Approval4UserID: Code[50];
        OrigPOAmt: Decimal;
        VatPer: Decimal;
        AmtPrevPaidIncVat: Decimal;
        TotalCumtoDate: Decimal;
        AmttoApply: Decimal;
        Cnt: Integer;

    local procedure GetApprovedSignature(PmtRqstHdr: Record "Payment Request Header";
        SequenceNo: Integer; var ApproverID: Code[50]; var UserSetup: Record "User Setup")
    var
        ApprovalEntry: Record "Approval Entry";
    begin
        Clear(ApproverID);
        Clear(UserSetup);

        ApprovalEntry.SetRange("Table ID", Database::"Payment Request Header");
        ApprovalEntry.SetRange("Record ID to Approve", PmtRqstHdr.RecordId);
        ApprovalEntry.SetRange("Sequence No.", SequenceNo);
        // ApprovalEntry.SetRange(Status, ApprovalEntry.Status::Approved);
        if ApprovalEntry.FindLast() and (ApprovalEntry.Status = ApprovalEntry.Status::Approved) then begin
            ApproverID := ApprovalEntry."Approver ID";
            UserSetup.Get(ApproverID);
        end;
    end;

    local procedure GetCreatedByUserName(SystemCreatedBy: Guid): Code[50]
    var
        User: Record User;
    begin
        if User.Get(SystemCreatedBy) then
            exit(User."User Name");

        exit('');
    end;
}
