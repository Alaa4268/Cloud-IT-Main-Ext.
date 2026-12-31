namespace Alumco.Alumco;

using Microsoft.Purchases.Setup;

pageextension 50000 "Purch. And Pay. Setup Ext" extends "Purchases & Payables Setup"
{
    layout
    {
        addlast("Number Series")
        {
            field("Adv. Payment Batch Name"; Rec."Adv. Payment Batch Name") { ApplicationArea = All; }
            field("Payment Request Nos."; Rec."Payment Request Nos.") { ApplicationArea = All; }
        }
    }
}
