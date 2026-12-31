codeunit 50006 "Approval workflow Setup"
{
    trigger OnRun()
    begin

    end;


    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Workflow Setup", 'OnAddWorkflowCategoriesToLibrary', '', true, true)]
    local procedure OnAddWorkflowCategoriesToLibrary()
    begin
        // Payment Request
        workflowsetup.InsertWorkflowCategory(workflowAPaymentRequestCategoryCode, workflowPaymentRequestCategoryDesc);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Workflow Setup", 'OnAfterInsertApprovalsTableRelations', '', false, false)]
    local procedure OnAfterInsertApprovalsTableRelations()
    begin
        // Pay. Req.
        workflowsetup.InsertTableRelation(Database::"Payment Request Header", 0, DATABASE::"Approval Entry", approvalEntry.FieldNo("Record ID to Approve"));
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Workflow Setup", 'OnInsertWorkflowTemplates', '', true, true)]
    local procedure OnInsertWorkflowTemplates()
    begin
        InsertAlumcoCustomWorkflowTemplates();
    end;



    // Payment Request ++
    procedure InsertPaymenReqTemplate()
    var
        workflow: record Workflow;
    begin
        workflowsetup.InsertWorkflowTemplate(workflow, WorkflowPayReqTemplateCode, WorkflowPayReqTemplateDesc, workflowAPaymentRequestCategoryCode);
        InsertAdvPayApprovalWorkFlowDetails(workflow);
        workflowsetup.MarkWorkflowAsTemplate(workflow);
    end;

    procedure InsertAdvPayApprovalWorkFlowDetails(var workflow: record Workflow)
    var
        WorkflowStepArgument: Record "Workflow Step Argument";
        BlankDateFormula: DateFormula;
        workflowEventHandling: Codeunit "Workflow Evt Handling";
        AdvPay: record "Payment Request Header";

    begin
        workflowsetup.InitWorkflowStepArgument(WorkflowStepArgument, WorkflowStepArgument."Approver Type"::Approver, WorkflowStepArgument."Approver Limit Type"::"Direct Approver", 0, '', BlankDateFormula, true);
        workflowsetup.InsertDocApprovalWorkflowSteps(workflow, BuildAdvPayTypeConditions(AdvPay."Status"::"Open"), workflowEventHandling.RunWorkflowOnSendPaymentRequestForApprovalCode(),
        BuildAdvPayTypeConditions(AdvPay."Status"::"Pending Approval"), workflowEventHandling.RunWorkflowOnCancelPaymentRequestForApprovalCode(), WorkflowStepArgument, true);
    end;

    local procedure BuildAdvPayTypeConditions(Status: Integer): Text
    var
        AdvPay: Record "Payment Request Header";
    begin
        AdvPay.SetRange(AdvPay."Status", Status);
        exit(StrSubstNo(WorkFlowPayReqCond, workflowsetup.Encode((AdvPay.GetView(false)))));
    end;
    // Payment Request ---



    // IMPORTANT
    // Add new workflows to insert them by action without having to reset all templates.
    procedure InsertAlumcoCustomWorkflowTemplates()
    begin
        // Payment Request
        if not CheckIfWorkflowExist(WorkflowPayReqTemplateCode) then begin
            workflowsetup.InsertWorkflowCategory(workflowAPaymentRequestCategoryCode, workflowPaymentRequestCategoryDesc);
            workflowsetup.InsertTableRelation(Database::"Payment Request Header", 0, DATABASE::"Approval Entry", approvalEntry.FieldNo("Record ID to Approve"));
            InsertPaymenReqTemplate();
        end;
    end;


    local procedure CheckIfWorkflowExist(WorkflowCode: Code[20]): Boolean
    var
        WorkflowRec: Record Workflow;
    begin
        exit(WorkflowRec.Get(workflowsetup.GetWorkflowTemplateCode(WorkflowCode)));
    end;


    var
        workflowsetup: Codeunit "Workflow Setup";
        approvalEntry: Record "Approval Entry";

        workflowPaymentRequestCategoryDesc: TextConst ENU = 'Pay. Request Workflow';
        workflowAPaymentRequestCategoryCode: TextConst ENU = 'Pay. Request Header';
        WorkflowPayReqTemplateCode: TextConst ENU = 'Pay. Request TMP';
        WorkflowPayReqTemplateDesc: TextConst ENU = 'Pay. request Workflow Template';

        WorkFlowPayReqCond: label '<?xml version="1.0" encoding="utf-8" standalone="yes"?><ReportParameters><DataItems><DataItem name="PaymentReqHeader">%1</DataItem></DataItems></ReportParameters>', Locked = true;
}