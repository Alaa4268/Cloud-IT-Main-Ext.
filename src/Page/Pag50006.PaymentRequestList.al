namespace Alumco.Alumco;
using System.Automation;
using Microsoft.Purchases.Document;

page 50006 "Payment Request List"
{
    Caption = 'Payment Request List';
    PageType = List;
    ApplicationArea = All;
    UsageCategory = Lists;
    SourceTable = "Payment Request Header";
    CardPageId = "Payment Request Card";
    InsertAllowed = true;
    DeleteAllowed = true;

    layout
    {
        area(Content)
        {
            repeater(GroupName)
            {
                field("No."; Rec."No.")
                {
                    ApplicationArea = All;
                }
                field("Vendor No."; Rec."Vendor No.") { ApplicationArea = all; }
                field("Vendor Name"; Rec."Vendor Name") { ApplicationArea = all; }
                field("Currency Code"; Rec."Currency Code") { ApplicationArea = All; }
                field("Payment Date"; Rec."Payment Date") { ApplicationArea = All; }
                field("PPI No."; Rec."PPI No.") { ApplicationArea = All; }
                field(Status; Rec.Status) { ApplicationArea = all; }
                field("Purch. Order No."; Rec."Purch. Order No.")
                {
                    ApplicationArea = All;
                    Editable = false;

                    trigger OnDrillDown()
                    var
                        PurchHeader: Record "Purchase Header";
                        PurchOrderCard: Page "Purchase Order";
                    begin
                        if PurchHeader.Get(PurchHeader."Document Type"::Order, Rec."Purch. Order No.") then begin
                            PurchOrderCard.SetRecord(PurchHeader);
                            PurchOrderCard.Run();
                        end;
                    end;
                }
                field("Applied Amount"; Rec."Applied Amount") { ApplicationArea = All; }
                field("Unposted Applied Amount"; Rec."Unposted Applied Amount") { ApplicationArea = All; }
                field("Shortcut Dimension 1 Code"; Rec."Shortcut Dimension 1 Code") { ApplicationArea = All; }
                field("Shortcut Dimension 2 Code"; Rec."Shortcut Dimension 2 Code") { ApplicationArea = All; }
            }
        }
    }

    actions
    {
        area(Processing)
        {

            group(Approvals)
            {
                // action("Send Approval Request")
                // {

                // }
                // action("Cancel Approval Request")
                // {

                // }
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
}
