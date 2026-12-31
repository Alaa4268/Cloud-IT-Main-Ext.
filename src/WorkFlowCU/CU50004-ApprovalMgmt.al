namespace Alumco.Alumco;
using Microsoft.Foundation.Attachment;
using Microsoft.Projects.Project.Setup;
using Microsoft.Purchases.Document;
using Microsoft.Warehouse.Document;
using Microsoft.Projects.Project.Job;
using System.Automation;

codeunit 50004 "Approval Mgmt"
{
   
    [IntegrationEvent(false, false)]
    procedure OnSendRequestForApproval(Var Project: Record "Job")
    begin
    end;

    [IntegrationEvent(false, false)]
    procedure OnCancelRequestForApproval(Var Project: Record "Job")
    begin
    end;


    //Pay Req ++

    [IntegrationEvent(false, false)]
    procedure OnSendPayReqForApproval(Var PayReq: Record "Payment Request Header")
    begin
    end;

    [IntegrationEvent(false, false)]
    procedure OnCancelPayReqForApproval(Var PayReq: Record "Payment Request Header")
    begin
    end;

    //Pay Req --


    // Alaa.M
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Approvals Mgmt.", 'OnPopulateApprovalEntryArgument', '', false, false)]
    local procedure OnPopulateApprovalEntryArgument(var RecRef: RecordRef; var ApprovalEntryArgument: Record "Approval Entry"; WorkflowStepInstance: Record "Workflow Step Instance")
    var
        AdvPay: Record "Payment Request Header";
    begin
        // Payment Request
        if RecRef.RecordId.TableNo = DATABASE::"Payment Request Header" then begin
            case RecRef.Number of
                DATABASE::"Payment Request Header":
                    begin
                        RecRef.SetTable(AdvPay);
                        ApprovalEntryArgument."Document Type" := ApprovalEntryArgument."Document Type"::" ";
                        ApprovalEntryArgument."Document No." := AdvPay."No.";
                    end;
            end;
        end;
    end;
}