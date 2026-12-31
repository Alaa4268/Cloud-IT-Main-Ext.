namespace Alumco.Alumco;

using Microsoft.Purchases.Document;
using Microsoft.Projects.Project.Job;
using Microsoft.Foundation.NoSeries;

tableextension 50000 "Purchase Header Ext" extends "Purchase Header"
{
    fields
    {
        field(50000; "Project No."; Code[20])
        {
            Caption = 'Project No.';
            DataClassification = ToBeClassified;
            TableRelation = Job."No.";

            trigger OnValidate()
            var
                PurchLine: Record "Purchase Line";
            begin
                clear(PurchLine);
                PurchLine.SetFilter("Document Type", '=%1', "Document Type");
                PurchLine.SetFilter("Document No.", "No.");
                PurchLine.ModifyAll("Project No.", "Project No.");
            end;
        }
    }
}
