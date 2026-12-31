namespace Alumco.Alumco;

using Microsoft.Purchases.Document;
using Microsoft.Purchases.History;
using Microsoft.Projects.Project.Planning;
using Microsoft.Projects.Project.Job;

pageextension 50001 "Purchase Order Ext" extends "Purchase Order"
{

    layout
    {
        addbefore(Status)
        {
            field("Project No."; Rec."Project No.") { ApplicationArea = All; }
        }

        addafter(PurchLines)
        {
            part("PO"; "PO Payments Subform")
            {
                ApplicationArea = All;
                UpdatePropagation = Both;
                SubPageLink = "Document Type" = field("Document Type"), "Document No." = field("No.");
            }
        }
    }

}
