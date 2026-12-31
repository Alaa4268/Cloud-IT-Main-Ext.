permissionset 50000 GeneratedPermission
{
    Assignable = true;
    Permissions = tabledata "Lookup Data"=RIMD,
        tabledata "Payment Request Header"=RIMD,
        tabledata "Payment Request Line"=RIMD,
        tabledata "PO Payments"=RIMD,
        table "Lookup Data"=X,
        table "Payment Request Header"=X,
        table "Payment Request Line"=X,
        table "PO Payments"=X,
        report "Request For Payment"=X,
        codeunit AmounttoText=X,
        codeunit "Approval Mgmt"=X,
        codeunit "Approval Publish Page"=X,
        codeunit "Approval workflow Setup"=X,
        codeunit "PO Payments Codeunit"=X,
        codeunit "Workflow Evt Handling"=X,
        codeunit "Workflow Response"=X,
        page "Data Lookup"=X,
        page "Payment Request Card"=X,
        page "Payment Request List"=X,
        page "Payment Request Subform"=X,
        page "PO Payments Application Card"=X,
        page "PO Payments List"=X,
        page "PO Payments Subform"=X,
        query "PO Payments Sum By Amount "=X;
}