namespace Alumco.Alumco;
using Microsoft.Foundation.Attachment;
using Microsoft.Projects.Project.Setup;
using Microsoft.Purchases.Document;
using Microsoft.Warehouse.Document;
using Microsoft.Projects.Project.Job;
using System.Automation;
/// <summary>
/// Codeunit Youtube Workflow Response (ID 53534).
/// </summary>
codeunit 50003 "Workflow Response"
{

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Workflow Response Handling", 'OnOpenDocument', '', false, false)]
    local procedure OnOpenDocument(var Handled: Boolean; RecRef: RecordRef)
    Var
        Project: Record "Job";
        PO: Record "Purchase Header";
        AdvPay: Record "Payment Request Header";
    begin
        case
             RecRef.Number of
            DATABASE::"Job":
                BEGIN
                    RecRef.SetTable(Project);
                    Project.Modify();
                    Handled := true;
                END;
            Database::"Purchase Header":
                begin
                    RecRef.SetTable(PO);
                    Handled := true;
                end;
            Database::"Payment Request Header":
                begin
                    RecRef.SetTable(AdvPay);
                    AdvPay.Status := AdvPay.Status::Open;
                    AdvPay.Modify();
                    Handled := true;
                end;
        end;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Workflow Response Handling", OnReleaseDocument, '', false, false)]
    local procedure OnReleaseDocument(var Handled: Boolean; RecRef: RecordRef)
    Var
        Project: Record "Job";
        PO: Record "Purchase Header";
        AdvPay: Record "Payment Request Header";
    begin
        case
            RecRef.Number of
            DATABASE::"Job":
                BEGIN
                    RecRef.SetTable(Project);
                    Project.Modify();
                    Handled := true;
                END;
            Database::"Purchase Header":
                begin
                    RecRef.SetTable(PO);
                    Handled := true;
                end;
            Database::"Payment Request Header":
                begin
                    RecRef.SetTable(AdvPay);
                    AdvPay.Status := AdvPay.Status::Released;
                    AdvPay.Modify();
                    Handled := true;
                end;
        end;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Approvals Mgmt.", OnSetStatusToPendingApproval, '', false, false)]
    local procedure OnSetStatusToPendingApproval(var IsHandled: Boolean; var Variant: Variant; RecRef: RecordRef)
    var
        Project: Record "Job";
        PO: Record "Purchase Header";
        AdvPay: Record "Payment Request Header";
    begin
        case
            RecRef.Number of
            DATABASE::"Job":
                BEGIN
                    RecRef.SetTable(Project);
                    Project.Modify();
                    IsHandled := true;
                END;
            Database::"Purchase Header":
                begin
                    RecRef.SetTable(PO);
                    IsHandled := true;
                end;
            Database::"Payment Request Header":
                begin
                    RecRef.SetTable(AdvPay);
                    AdvPay.Status := AdvPay.Status::"Pending Approval";
                    AdvPay.Modify();
                    IsHandled := true;
                end;
        end;
    end;


    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Workflow Response Handling", 'OnAddWorkflowResponsePredecessorsToLibrary', '', false, false)]
    local procedure OnAddWorkflowResponsePredecessorsToLibrary(ResponseFunctionName: Code[128])
    begin
        case ResponseFunctionName of
            workflowResponseHandling.SetStatusToPendingApprovalCode():
                begin
                    workflowResponseHandling.AddResponsePredecessor(workflowResponseHandling.SetStatusToPendingApprovalCode(), workflowHandling.RunWorkflowOnSendProjectForApprovalCode());
                    workflowResponseHandling.AddResponsePredecessor(workflowResponseHandling.SetStatusToPendingApprovalCode(), workflowHandling.RunWorkflowOnSendPaymentRequestForApprovalCode());
                end;
            workflowResponseHandling.CancelAllApprovalRequestsCode():
                begin
                    workflowResponseHandling.AddResponsePredecessor(workflowResponseHandling.CancelAllApprovalRequestsCode(), workflowHandling.RunWorkflowOnCancelProjectForApprovalCode());
                    workflowResponseHandling.AddResponsePredecessor(workflowResponseHandling.SetStatusToPendingApprovalCode(), workflowHandling.RunWorkflowOnCancelPaymentRequestForApprovalCode());
                end;
            workflowResponseHandling.OpenDocumentCode():
                begin
                    workflowResponseHandling.AddResponsePredecessor(workflowResponseHandling.OpenDocumentCode(), workflowHandling.RunWorkflowOnSendProjectForApprovalCode());
                    workflowResponseHandling.AddResponsePredecessor(workflowResponseHandling.OpenDocumentCode(), workflowHandling.RunWorkflowOnSendPaymentRequestForApprovalCode());
                end;
        end
    end;


    var
        workflowResponseHandling: Codeunit "Workflow Response Handling";
        workflowHandling: Codeunit "Workflow Evt Handling";

}