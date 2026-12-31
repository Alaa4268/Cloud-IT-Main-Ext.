namespace Alumco.Alumco;

using Microsoft.Purchases.Document;
using Microsoft.Projects.Project.Setup;
using System.Environment.Configuration;
using Microsoft.Inventory.Ledger;
using Microsoft.Purchases.History;
using Microsoft.Projects.Project.Job;
using Microsoft.Finance.Currency;
using Microsoft.Finance.GeneralLedger.Setup;

tableextension 50002 "Purchase Line Ext" extends "Purchase Line"
{
    fields
    {
        field(50000; "Project No."; Code[20])
        {
            Caption = 'Project No.';
            TableRelation = Job;
            Editable = false;
        }
    }
}
