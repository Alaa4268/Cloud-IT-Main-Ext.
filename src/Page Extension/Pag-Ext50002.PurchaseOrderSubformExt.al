namespace Alumco.Alumco;

using Microsoft.Purchases.Document;
using Microsoft.Inventory.Ledger;
using System.Security.User;

pageextension 50002 "Purchase Order Subform Ext" extends "Purchase Order Subform"
{
    layout
    {
        addafter("Description 2")
        {
            field("Project No."; Rec."Project No.")
            {
                ApplicationArea = All;
            }
        }

    }
}
