namespace Alumco.Alumco;

using Microsoft.Purchases.Setup;
using Microsoft.Foundation.NoSeries;
using Microsoft.Finance.GeneralLedger.Journal;

tableextension 50001 "Purchase Setup Ext" extends "Purchases & Payables Setup"
{
    fields
    {
        field(50000; "Adv. Payment Batch Name"; Code[10])
        {
            TableRelation = "Gen. Journal Batch".Name where("Journal Template Name" = const('PAYMENT'));
        }
        field(50001; "Payment Request Nos."; Code[20])
        {
            DataClassification = ToBeClassified;
            TableRelation = "No. Series";
        }
    }
}
